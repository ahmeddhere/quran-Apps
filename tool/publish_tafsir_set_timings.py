"""Publish the ayah timings of a Tafsiir Sheikh whose lessons are numbered audio
files (Tafsiir/8/1.opus ...), protected like every other timing set.

The audio is public under Apache. The timings are not put beside it: they go
sealed with tool/tafsir_secrets/master.key into /var/lib/timing, outside the
web root, and the quran-image service hands them only to requests the app signs
(see publish_tafsir_timings.py).

They are one set of the recitation-timings service, id 2000 + the Sheikh's id,
not a reciter of tafsir-timings: an app installed before this Sheikh takes every
reciter listed there and would offer him, then look for his audio in
/Tafsiir/1/. Ids it does not know under recitation-timings it skips. One file
for all lessons, because a file each would be 115 requests on a first sync.
Opened and gunzipped, it is:

    {"reciter_id": 2008, "file_name": "tafsir_timings",
     "timings": [[lesson, surah, ayah, start_ms, end_ms], ...]}

`lesson` is the audio file's name without .opus. The app side is
lib/features/audio/data/tafsir_set_sync.dart.

The input is a folder of <lesson>.json, each a list of
    {"file": ..., "surah": 1, "ayah": 1, "start": 246.57, "end": 258.93}
in seconds. Every correction made to it is printed:

  * an ayah in two lessons is kept where it is explained longest;
  * ayahs missing at the end of a lesson were explained together with its last
    one, whose span runs to the end of the audio, so they get that span (as the
    JSON itself does for 43:67-70).

Usage:
    python tool/publish_tafsir_set_timings.py D:/json             check only
    python tool/publish_tafsir_set_timings.py D:/json --upload    publish
    python tool/publish_tafsir_set_timings.py D:/json --verify    compare the
                                        server's copy with these files
"""

import argparse
import gzip
import hashlib
import io
import json
import os
import re
import subprocess
import sys
import tarfile
import time
import urllib.request

from publish_hadith_tafsir_timings import MANIFEST, get, live_manifest, versions
from publish_tafsir_timings import (
    APP_KEY, AUDIO_BASE, AYAH_COUNTS, MASTER_KEY, OUT_DIR, SERVER, SERVER_DIR,
    _hmac, master_keys, read_key, seal, unseal)

RECITER_ID = 8  # TimedTafsirReciters in the app
SET_ID = 2000 + RECITER_ID
SET_NAME = 'Tafsiir - Sh. Dr. Ali Mohamed Salah'
SET_FILE = 'tafsir_timings'
AUDIO_FOLDER = f'Tafsiir/{RECITER_ID}'
BLOB_FOLDER = f'Tafsiir/{RECITER_ID}'

# A lesson's last ayah must be at least this long before the ayahs missing
# after it are taken to be explained inside it.
MIN_SHARED_MS = 120_000
MAX_SHARED_AYAHS = 4


def ayah_name(row):
    return f'{row[1]}:{row[2]}'


def next_ayah(surah, ayah):
    if ayah < AYAH_COUNTS[surah - 1]:
        return surah, ayah + 1
    return surah + 1, 1


def lesson_rows(lesson, data):
    """[lesson, surah, ayah, start_ms, end_ms] rows of one JSON."""
    return [[lesson, r['surah'], r['ayah'],
             round(r['start'] * 1000), round(r['end'] * 1000)] for r in data]


def drop_repeats(rows):
    best = {}
    for row in rows:
        kept = best.get((row[1], row[2]))
        if kept is None:
            best[row[1], row[2]] = row
            continue
        longer, shorter = sorted((kept, row), key=lambda r: r[3] - r[4])
        best[row[1], row[2]] = longer
        print(f'fixed: {ayah_name(row)} is in two lessons: kept {longer[0]} '
              f'({(longer[4] - longer[3]) // 1000}s), not {shorter[0]} '
              f'({(shorter[4] - shorter[3]) // 1000}s)')
    return best


def fill_shared(best):
    """Gives ayahs missing after a lesson's last ayah that ayah's span."""
    last = {}
    for row in sorted(best.values(), key=lambda r: (r[1], r[2])):
        last[row[0]] = row
    for row in last.values():
        missing, at = [], next_ayah(row[1], row[2])
        while at[0] <= 114 and at not in best:
            missing.append(at)
            at = next_ayah(*at)
        if not missing:
            continue
        if row[4] - row[3] < MIN_SHARED_MS or len(missing) > MAX_SHARED_AYAHS:
            continue  # reported as missing by load()
        for surah, ayah in missing:
            best[surah, ayah] = [row[0], surah, ayah, row[3], row[4]]
        print(f'fixed: {", ".join(f"{s}:{a}" for s, a in missing)} play with '
              f'{ayah_name(row)} (lesson {row[0]}, {(row[4] - row[3]) // 1000}s)')


def load(folder):
    with urllib.request.urlopen(f'{AUDIO_BASE}{AUDIO_FOLDER}/', timeout=60) as r:
        html = r.read().decode('utf-8', 'replace')
    audio = set(re.findall(r'href="(\d+)\.opus"', html))
    names = [n for n in os.listdir(folder) if n.lower().endswith('.json')]
    odd = [n for n in names if not re.fullmatch(r'\d+\.json', n)]
    if odd or not names:
        sys.exit(f'expected only <lesson>.json files, found: {odd or "none"}')

    rows = []
    for lesson in sorted((n[:-5] for n in names), key=int):
        with open(os.path.join(folder, f'{lesson}.json'), encoding='utf-8-sig') as f:
            rows += lesson_rows(lesson, json.load(f))
    errors = []
    for row in rows:
        _, surah, ayah, start, end = row
        if not (1 <= surah <= 114 and 1 <= ayah <= AYAH_COUNTS[surah - 1]):
            errors.append(f'{row[0]}.json: {ayah_name(row)} is not an ayah')
        elif not 0 <= start < end:
            errors.append(f'{row[0]}.json: {ayah_name(row)} ends before it '
                          f'starts ({start} -> {end})')
    lessons = {r[0] for r in rows}
    errors += [f'no {n}.opus on the server' for n in sorted(lessons - audio, key=int)]
    if errors:
        sys.exit('nothing was built or uploaded:\n  ' + '\n  '.join(errors))

    best = drop_repeats(rows)
    fill_shared(best)
    missing = [f'{s}:{a}' for s, count in enumerate(AYAH_COUNTS, 1)
               for a in range(1, count + 1) if (s, a) not in best]
    if missing:
        # The app would end the session, or skip to the next surah, there.
        sys.exit('nothing was built or uploaded, ayahs with no timing: '
                 + ', '.join(missing))
    print('audio with no timings:',
          ', '.join(sorted(audio - lessons, key=int)) or 'none')
    timings = [best[key] for key in sorted(best)]
    print(f'{len(timings)} ayahs in {len(lessons)} lessons')
    return timings


def version_of(timings):
    """TafsirSetSync.versionOf in the app computes the same."""
    text = SET_FILE + '\n' + ''.join(
        f'{n},{s},{a},{start},{end}\n' for n, s, a, start, end in timings)
    return hashlib.sha256(text.encode('utf-8')).hexdigest()


def verify(timings):
    app_key, version = read_key(APP_KEY), version_of(timings)
    endpoint = f'reciters/{SET_ID}/files/{version}'
    ok = True

    def check(passed, what):
        nonlocal ok
        ok = ok and passed
        print(('  OK    ' if passed else '  FAIL  ') + what)

    check((SET_ID, SET_FILE, version) in versions(live_manifest(app_key)),
          'the manifest lists these timings')
    check(get(endpoint)[0] == 404, 'an unsigned request is refused')
    check(get(endpoint, os.urandom(32))[0] == 404, 'a wrong key is refused')
    status, body, nonce = get(endpoint, app_key)
    check(status == 200, f'a signed request is answered (got {status})')
    if status == 200:
        key = _hmac(app_key, b'tafsir-timing/resp/' + nonce.encode())
        payload = json.loads(gzip.decompress(
            unseal(_hmac(key, b'enc'), _hmac(key, b'mac'), body)))
        check(payload['timings'] == timings,
              f'it opens and matches ({len(body) // 1024} KB)')
    sys.exit(0 if ok else 1)


def upload(timings):
    # The whole manifest is replaced, so the local one must be what is live.
    path = os.path.join(OUT_DIR, MANIFEST)
    with open(path, encoding='utf-8') as f:
        manifest = json.load(f)
    if versions(manifest) != versions(live_manifest(read_key(APP_KEY))):
        sys.exit(f'{path} is not what the server has now; publishing it would '
                 'change other reciters. Nothing was uploaded.')

    version = version_of(timings)
    old = [f for r in manifest['reciters'] if r['id'] == SET_ID for f in r['files']]
    if any(f['version'] == version for f in old):
        print('already published, nothing to upload.')
        return
    payload = json.dumps({
        'reciter_id': SET_ID, 'file_name': SET_FILE, 'timings': timings,
    }, separators=(',', ':')).encode('utf-8')
    keys = master_keys(read_key(MASTER_KEY))
    sealed = seal(*keys, gzip.compress(payload, mtime=0))
    assert gzip.decompress(unseal(*keys, sealed)) == payload
    blob = f'{BLOB_FOLDER}/{SET_FILE}.{version[:16]}.bin'
    manifest['reciters'] = sorted(
        [r for r in manifest['reciters'] if r['id'] != SET_ID] + [{
            'id': SET_ID, 'name': SET_NAME,
            'files': [{'name': SET_FILE, 'version': version,
                       'records': len(timings), 'blob': blob}],
        }], key=lambda r: r['id'])
    manifest_bytes = (json.dumps(manifest, ensure_ascii=False, indent=2) + '\n').encode('utf-8')

    # The .bin arrives first and the manifest is renamed into place last, so a
    # phone never sees one that names a missing file.
    stream = io.BytesIO()
    with tarfile.open(fileobj=stream, mode='w') as tar:
        for name, data in ((blob, sealed), (f'{MANIFEST}.new', manifest_bytes)):
            info = tarfile.TarInfo(name)
            info.size, info.mode, info.mtime = len(data), 0o600, int(time.time())
            tar.addfile(info, io.BytesIO(data))
    command = (f'cd {SERVER_DIR} && tar xf - && chmod -R u=rwX,go= {SERVER_DIR} && '
               f'mv {MANIFEST}.new {MANIFEST}')
    for f in old:
        command += f' && rm -f {SERVER_DIR}/{f["blob"]}'
    print(f'Uploading {len(sealed) // 1024} KB to {SERVER}:{SERVER_DIR}/{blob}', flush=True)
    if subprocess.run(['ssh', SERVER, command], input=stream.getvalue()).returncode != 0:
        sys.exit('STOPPED: the upload did not finish. Run this again.')

    # Recorded only now: these say what the server has.
    local = os.path.join(OUT_DIR, *blob.split('/'))
    os.makedirs(os.path.dirname(local), exist_ok=True)
    with open(local, 'wb') as f:
        f.write(sealed)
    with open(path, 'wb') as f:
        f.write(manifest_bytes)
    for f in old:
        stale = os.path.join(OUT_DIR, *f['blob'].split('/'))
        if os.path.exists(stale):
            os.remove(stale)
    print('Uploaded. Checking it from outside:')
    verify(timings)


def main():
    parser = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    parser.add_argument('folder', help='the folder of <lesson>.json files')
    action = parser.add_mutually_exclusive_group()
    action.add_argument('--upload', action='store_true')
    action.add_argument('--verify', action='store_true')
    args = parser.parse_args()
    timings = load(args.folder)
    if args.verify:
        verify(timings)
    elif args.upload:
        upload(timings)
    else:
        print('Checked only. Run again with --upload to publish.')


if __name__ == '__main__':
    main()
