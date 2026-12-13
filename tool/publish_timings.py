"""Publish the timings: one JSON file per Sheikh / reciter, all kept in one
place -- tool/timings/ -- and served as plain files from
https://212.47.78.160/data/timings/ (the app side is
lib/features/audio/data/timing_files.dart).

    tool/timings/quran/<id>.json            Qur'an reciters (catalog id)
    tool/timings/tafsir/<id>.json           Qur'an tafsir Sheikhs
    tool/timings/hadith_tafsir/<id>.json    hadith explanations

The id is the audio catalog's (tool/audio_catalog/audio_catalog.json): Bandar
Baleela is quran/48, Sheikh 8 is tafsir/8 (his audio is /Tafsiir/8/), Bukhari
is hadith_tafsir/1. Each file is

    {"kind": "tafsir", "id": 8, "name": "...", "timings": [
      ["1.opus", 1, 1, 246570, 258930],
      ...
    ]}

with one row per line, times in milliseconds:

    quran           [surah, ayah, start, end]            -- one surah file each
    tafsir          [audio file, surah, ayah, start, end]
    hadith_tafsir   [lesson, hadith, start, end]         (+ "book", "audio_folder")

Edit a file there and run this: it checks every file, builds tool/timing_files/
(the same files, compact, plus manifest.json with each file's version -- a hash
of its timings that the app recomputes, so a phone downloads only a file that
changed -- and catalog.json), and with --upload puts that on the server.

The old signed service (/v1/..., still used by installed older apps) is not
touched. tool/timings/ was first filled from what it had published, opened with
master.key: --import-old does that again for any file not there yet.

Usage:
    py tool/publish_timings.py               check tool/timings/ and build
    py tool/publish_timings.py --upload      build, upload, then --verify
    py tool/publish_timings.py --verify      compare the server with the build
    py tool/publish_timings.py --import-old  fill tool/timings/ from the old
                                             service's published sets
"""

import argparse
import gzip
import hashlib
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tarfile
import time
import urllib.error
import urllib.request

import publish_audio_catalog as catalog_tool
import publish_hadith_tafsir_timings as hadith_tool
import publish_tafsir_set_timings as set_tool
from publish_tafsir_timings import (
    MASTER_KEY, OUT_DIR, SERVER, file_version, master_keys, read_key, unseal)

HERE = os.path.dirname(os.path.abspath(__file__))
SOURCE_DIR = os.path.join(HERE, 'timings')
BUILD_DIR = os.path.join(HERE, 'timing_files')
PUBLIC_URL = 'https://212.47.78.160/data/timings/'
SERVER_DIR = '/var/www/html/data/timings'
FORMAT = 1

QURAN, TAFSIR, HADITH_TAFSIR = 'quran', 'tafsir', 'hadith_tafsir'
KINDS = (QURAN, TAFSIR, HADITH_TAFSIR)
AUDIO_FILE = re.compile(r'[A-Za-z0-9_][A-Za-z0-9_.-]*\.(mp3|opus|ogg|m4a)')


# --- versions: the app computes exactly the same ---------------------------

def quran_version(rows):
    """RecitationTimingDatabaseDataSource.fileVersion."""
    return file_version('ayah_timings', rows)


def tafsir_version(rows):
    """TafsirSetSync.versionOf: rows in Mushaf order, each ayah once."""
    text = 'tafsir_timings\n' + ''.join(
        f'{f},{s},{a},{start},{end}\n'
        for f, s, a, start, end in sorted(rows, key=lambda r: (r[1], r[2], r[0])))
    return hashlib.sha256(text.encode('utf-8')).hexdigest()


def hadith_version(rows):
    """HadithTafsirTimings.versionOf: rows in the order given."""
    return hadith_tool.version_of(rows)


VERSION = {QURAN: quran_version, TAFSIR: tafsir_version, HADITH_TAFSIR: hadith_version}


# --- reading and checking tool/timings/ ------------------------------------

def is_ms(value):
    return isinstance(value, int) and not isinstance(value, bool) and value >= 0


def check_rows(kind, rows):
    """The first problem with `rows`, or None."""
    if not isinstance(rows, list) or not rows:
        return '"timings" must be a list with rows in it'
    ayahs = set()
    for i, row in enumerate(rows, 1):
        where = f'row {i} {row!r}'
        if not isinstance(row, list):
            return f'{where}: not a list'
        if kind == QURAN:
            if len(row) != 4 or not all(is_ms(v) for v in row):
                return f'{where}: must be [surah, ayah, start, end]'
            surah, ayah, start, end = row
        elif kind == TAFSIR:
            if (len(row) != 5 or not isinstance(row[0], str)
                    or not AUDIO_FILE.fullmatch(row[0])
                    or not all(is_ms(v) for v in row[1:])):
                return f'{where}: must be [audio file, surah, ayah, start, end]'
            _, surah, ayah, start, end = row
        else:
            if (len(row) != 4 or not all(isinstance(v, str) for v in row[:2])
                    or not all(is_ms(v) for v in row[2:])):
                return f'{where}: must be ["lesson", "hadith", start, end]'
            start, end = row[2:]
            surah = ayah = None
        if end <= start:
            return f'{where}: ends before it starts'
        if kind != HADITH_TAFSIR:
            # Ayah 0 is a reciter's opening (isti'adha / Bismillah).
            if not (1 <= surah <= 114 and ayah >= (0 if kind == QURAN else 1)):
                return f'{where}: no such ayah'
            if (surah, ayah) in ayahs:
                return f'{where}: {surah}:{ayah} is in the file twice'
            ayahs.add((surah, ayah))
    return None


def read_sources():
    """[(kind, id, data)] of every file in tool/timings/, checked; exits on
    the first bad one."""
    sets = []
    errors = []
    for kind in KINDS:
        folder = os.path.join(SOURCE_DIR, kind)
        if not os.path.isdir(folder):
            continue
        for name in sorted(os.listdir(folder)):
            path = f'timings/{kind}/{name}'
            match = re.fullmatch(r'([1-9][0-9]*)\.json', name)
            if not match:
                errors.append(f'{path}: name it <catalog id>.json')
                continue
            set_id = int(match.group(1))
            try:
                with open(os.path.join(folder, name), encoding='utf-8') as f:
                    data = json.load(f)
            except ValueError as error:
                errors.append(f'{path}: not JSON ({error})')
                continue
            if not isinstance(data, dict):
                errors.append(f'{path}: must be an object')
                continue
            if data.get('kind') != kind or data.get('id') != set_id:
                errors.append(f'{path}: must say "kind": "{kind}", "id": {set_id}')
            if not isinstance(data.get('name'), str) or not data['name'].strip():
                errors.append(f'{path}: no "name"')
            problem = check_rows(kind, data.get('timings'))
            if problem:
                errors.append(f'{path}: {problem}')
            sets.append((kind, set_id, data))
    if errors:
        sys.exit('nothing was built:\n  ' + '\n  '.join(errors))
    return sets


def check_against_catalog(sets, catalog):
    """Errors for files whose id is not in the catalog, or of the wrong kind
    of entry there."""
    errors = []
    quran = {r['id']: r for r in catalog['quran']}
    tafsir = {s['id']: s for s in catalog['tafsir']}
    hadith = {b['id']: b for b in catalog['hadith_tafsir']}
    for kind, set_id, _data in sets:
        path = f'timings/{kind}/{set_id}.json'
        if kind == QURAN and quran.get(set_id, {}).get('kind') != 'gapless':
            errors.append(f'{path}: quran {set_id} is not a gapless reciter in the catalog')
        if kind == TAFSIR and tafsir.get(set_id, {}).get('kind') not in ('files', 'timed'):
            errors.append(f'{path}: tafsir {set_id} is not a timed Sheikh in the catalog')
        if kind == HADITH_TAFSIR and set_id not in hadith:
            errors.append(f'{path}: hadith_tafsir {set_id} is not in the catalog')
    return errors


# --- writing ---------------------------------------------------------------

def source_text(data):
    """`data` as JSON with one timing row per line, easy to read and edit."""
    head = {k: v for k, v in data.items() if k != 'timings'}
    lines = ['{']
    for key, value in head.items():
        lines.append(f'  {json.dumps(key)}: {json.dumps(value, ensure_ascii=False)},')
    lines.append('  "timings": [')
    rows = [json.dumps(row, ensure_ascii=False, separators=(',', ':'))
            for row in data['timings']]
    lines.append(',\n'.join('    ' + r for r in rows))
    lines.append('  ]')
    lines.append('}')
    return '\n'.join(lines) + '\n'


def compact(value):
    return json.dumps(value, ensure_ascii=False, separators=(',', ':')).encode('utf-8')


def build():
    with open(catalog_tool.CATALOG, encoding='utf-8') as f:
        catalog = json.load(f)
    errors = catalog_tool.check(catalog)
    sets = read_sources()
    errors += check_against_catalog(sets, catalog)
    if errors:
        sys.exit('nothing was built:\n  ' + '\n  '.join(errors))

    staging = BUILD_DIR + '.new'
    shutil.rmtree(staging, ignore_errors=True)
    os.makedirs(staging)
    manifest = {'format': FORMAT, 'sets': []}
    for kind, set_id, data in sets:
        os.makedirs(os.path.join(staging, kind), exist_ok=True)
        with open(os.path.join(staging, kind, f'{set_id}.json'), 'wb') as f:
            f.write(compact(data))
        version = VERSION[kind](data['timings'])
        manifest['sets'].append({'kind': kind, 'id': set_id, 'name': data['name'],
                                 'version': version, 'records': len(data['timings'])})
        print(f'  {kind}/{set_id}.json  {data["name"]}: {len(data["timings"])} rows, '
              f'version {version[:12]}')
    with open(os.path.join(staging, 'catalog.json'), 'w', encoding='utf-8',
              newline='\n') as f:
        f.write(catalog_tool.catalog_text(catalog))
    with open(os.path.join(staging, 'manifest.json'), 'w', encoding='utf-8',
              newline='\n') as f:
        f.write(json.dumps(manifest, ensure_ascii=False, indent=1) + '\n')
    shutil.rmtree(BUILD_DIR, ignore_errors=True)
    os.rename(staging, BUILD_DIR)
    print(f'built {BUILD_DIR}: {len(sets)} files')


# --- the old service's sets, once ------------------------------------------

LEGACY_QURAN = {101: 51, 102: 52, 103: 53}  # phone ids of quran 51-53


def old_to_new(old_id):
    if old_id < 100:
        return QURAN, old_id
    if old_id in LEGACY_QURAN:
        return QURAN, LEGACY_QURAN[old_id]
    if 1000 < old_id < 2000:
        return HADITH_TAFSIR, old_id - 1000
    if 2000 < old_id < 3000:
        return TAFSIR, old_id - 2000
    return None  # 9000: the catalog as a set


def open_blob(keys, file):
    with open(os.path.join(OUT_DIR, *file['blob'].split('/')), 'rb') as f:
        payload = json.loads(gzip.decompress(unseal(*keys, f.read())))
    rows = payload['timings']
    name = file['name']
    got = (hadith_tool.version_of(rows) if name == hadith_tool.SET_FILE else
           set_tool.version_of(rows) if name == set_tool.SET_FILE else
           file_version(name, rows))
    if payload.get('file_name') != name or got != file['version']:
        sys.exit(f'{file["blob"]} is not {name} {file["version"][:16]}. Nothing was written.')
    return payload


def import_old():
    keys = master_keys(read_key(MASTER_KEY))
    with open(os.path.join(OUT_DIR, 'manifest.json'), encoding='utf-8') as f:
        tafsir = json.load(f)
    with open(os.path.join(OUT_DIR, hadith_tool.MANIFEST), encoding='utf-8') as f:
        recitation = json.load(f)
    found = []
    # tafsir-timings: Sheekh Abdiqani, one file per audio file.
    for r in tafsir['reciters']:
        rows = []
        for file in r['files']:
            rows += [[file['name'], *row] for row in open_blob(keys, file)['timings']]
        rows.sort(key=lambda row: (row[1], row[2], row[0]))
        found.append((TAFSIR, r['id'], {'kind': TAFSIR, 'id': r['id'],
                                         'name': r['name'], 'timings': rows}))
    for r in recitation['reciters']:
        new = old_to_new(r['id'])
        if new is None:
            continue
        kind, set_id = new
        payload = open_blob(keys, r['files'][0])
        data = {'kind': kind, 'id': set_id, 'name': r['name']}
        if kind == TAFSIR:  # lesson numbers -> the audio file they are
            data['timings'] = [[f'{lesson}.opus', *rest]
                               for lesson, *rest in payload['timings']]
        else:
            for key in ('book', 'audio_folder'):
                if key in payload:
                    data[key] = payload[key]
            data['timings'] = payload['timings']
        found.append((kind, set_id, data))
    for kind, set_id, data in found:
        path = os.path.join(SOURCE_DIR, kind, f'{set_id}.json')
        if os.path.exists(path):
            print(f'  kept     timings/{kind}/{set_id}.json (already there)')
            continue
        problem = check_rows(kind, data['timings'])
        if problem:
            sys.exit(f'timings/{kind}/{set_id}.json: {problem}. Not written.')
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, 'w', encoding='utf-8', newline='\n') as f:
            f.write(source_text(data))
        print(f'  written  timings/{kind}/{set_id}.json  {data["name"]}')


# --- the server ------------------------------------------------------------

def built_files():
    """Paths under BUILD_DIR, the set files first: catalog.json and
    manifest.json go last."""
    last = ('catalog.json', 'manifest.json')
    files = []
    for root, _dirs, names in os.walk(BUILD_DIR):
        for name in names:
            rel = os.path.relpath(os.path.join(root, name), BUILD_DIR)
            files.append(rel.replace(os.sep, '/'))
    return sorted(f for f in files if f not in last) + list(last)


def upload():
    """Puts the build in SERVER_DIR. Everything arrives in a folder beside it;
    the set files are copied in first and manifest.json last. A set file
    replaced before the manifest only fails its version check on a phone, and
    is fetched again at the next launch."""
    stream = io.BytesIO()
    with tarfile.open(fileobj=stream, mode='w') as tar:
        for rel in built_files():
            path = os.path.join(BUILD_DIR, *rel.split('/'))
            info = tarfile.TarInfo('.incoming/' + rel)
            info.size, info.mode, info.mtime = os.path.getsize(path), 0o644, int(time.time())
            with open(path, 'rb') as f:
                tar.addfile(info, f)
    command = (
        f'mkdir -p {SERVER_DIR} && cd {SERVER_DIR} && rm -rf .incoming && '
        'tar xf - && chmod -R u=rwX,go=rX .incoming && '
        'for d in ' + ' '.join(KINDS) + '; do '
        '[ -d .incoming/$d ] && mkdir -p $d && cp -R .incoming/$d/. $d/; done; '
        'mv .incoming/catalog.json catalog.json && '
        'mv .incoming/manifest.json manifest.json && rm -rf .incoming')
    print(f'Uploading {len(stream.getvalue())} bytes to {SERVER}:{SERVER_DIR}', flush=True)
    if subprocess.run(['ssh', SERVER, command], input=stream.getvalue()).returncode != 0:
        sys.exit('STOPPED: the upload did not finish. Run this again.')


def fetch(rel):
    request = urllib.request.Request(PUBLIC_URL + rel,
                                     headers={'Accept-Encoding': 'identity'})
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            return response.status, response.read()
    except urllib.error.HTTPError as error:
        return error.code, b''
    except OSError as error:
        return str(error), b''


def verify():
    ok = True
    for rel in built_files():
        with open(os.path.join(BUILD_DIR, *rel.split('/')), 'rb') as f:
            local = f.read()
        status, body = fetch(rel)
        passed = status == 200 and body == local
        ok = ok and passed
        print(('  OK    ' if passed else '  FAIL  ') + rel
              + ('' if status == 200 else f' (got {status})'))
    sys.exit(0 if ok else 1)


def main():
    parser = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    action = parser.add_mutually_exclusive_group()
    action.add_argument('--upload', action='store_true')
    action.add_argument('--verify', action='store_true')
    action.add_argument('--import-old', action='store_true')
    args = parser.parse_args()
    if args.verify:
        verify()
    if args.import_old:
        import_old()
        return
    build()
    if args.upload:
        upload()
        print('Uploaded. Checking it from outside:')
        verify()
    print('Built only. Run again with --upload to publish.')


if __name__ == '__main__':
    main()
