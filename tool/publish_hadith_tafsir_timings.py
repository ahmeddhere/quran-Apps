"""Publish the hadith tafsir timings (which hadith is explained where in each
lesson's audio) to the server, protected like every other timing set.

The audio is public under Apache: /Tafsiir_hadith/1/<lesson>.opus. The timings
are not put beside it. They go sealed with tool/tafsir_secrets/master.key into
/var/lib/timing, outside the web root, and the quran-image service hands them
only to requests the app signs (see publish_tafsir_timings.py).

They are served by the recitation-timings endpoints that already run, as one
more "reciter" with an id of its own, so the server needs no new code:

    GET /v1/recitation-timings/manifest                        id 1001
    GET /v1/recitation-timings/reciters/1001/files/<version>

Installed apps skip ids that are not in their GaplessReciters. All lessons are
one file: a file each would be 750 requests, past the daily limit per phone.
Opened and gunzipped, it is:

    {"reciter_id": 1001, "file_name": "hadith_timings", "book": "bukhari",
     "audio_folder": "Tafsiir_hadith/1",
     "timings": [[lesson, hadith, start_ms, end_ms], ...]}

`lesson` is the audio file's name without .opus. `hadith` is text: "7", "3/4"
(explained together), "99-1" (first of two hadith numbered 99).

Usage:
    python tool/publish_hadith_tafsir_timings.py D:/json             check only
    python tool/publish_hadith_tafsir_timings.py D:/json --upload    publish
    python tool/publish_hadith_tafsir_timings.py D:/json --verify    compare the
                                        server's copy with these files
"""

import argparse
import gzip
import hashlib
import hmac
import io
import json
import os
import re
import secrets
import subprocess
import sys
import tarfile
import time
import urllib.error
import urllib.request
from urllib.parse import unquote

from publish_tafsir_timings import (
    APP_KEY, AUDIO_BASE, MASTER_KEY, OUT_DIR, SERVER, SERVER_DIR, _hmac,
    master_keys, read_key, seal, unseal)

SET_ID = 1001
SET_NAME = 'Hadith Tafsir - Sahih al-Bukhari'
SET_FILE = 'hadith_timings'
BOOK = 'bukhari'
LAST_HADITH = 7563
AUDIO_FOLDER = 'Tafsiir_hadith/1'
BLOB_FOLDER = 'Hadith_tafsir/1'
MANIFEST = 'recitation_manifest.json'
API = 'https://212.47.78.160/v1/recitation-timings/'

# Older cuts of a lesson whose audio was replaced by a joined file.
REPLACED = {'501(1)': '501-502', '505': '505-506'}
# Timed over two lessons joined together, but the server has them apart:
# joined name -> [(lesson, its length in ms)].
SPLIT = {'301-302': [('301', 4761058), ('302', 4196918)]}

HADITH = re.compile(r'\d+(?:/\d+)*(?:-\d+)?')


def lesson_order(lesson):
    return [int(n) for n in re.findall(r'\d+', lesson)], lesson


def rows_of(lesson, data):
    """[hadith, start, end] of one JSON, whichever tool wrote it."""
    if 'hadiths' in data:
        rows = [[str(h['hadith']), h['start'], h['end']] for h in data['hadiths']]
    else:
        # Cut with the Quran tool: "ayah" is the hadith, 999... marks a pause.
        rows = [[str(c['ayah_number']), c['start_ms'], c['end_ms']]
                for c in data['clips'] if not re.fullmatch('999+', str(c['ayah_number']))]
    return rows


def load(folder):
    with urllib.request.urlopen(f'{AUDIO_BASE}{AUDIO_FOLDER}/', timeout=60) as r:
        html = r.read().decode('utf-8', 'replace')
    audio = {unquote(m) for m in re.findall(r'href="([^"/?]+)\.opus"', html)}

    timings, errors = [], []
    for name in sorted(n for n in os.listdir(folder) if n.lower().endswith('.json')):
        lesson = name[:-5]
        if REPLACED.get(lesson) in audio:
            print(f'note: {name} skipped: replaced by {REPLACED[lesson]}.json')
            continue
        with open(os.path.join(folder, name), encoding='utf-8-sig') as f:
            rows = rows_of(lesson, json.load(f))
        if not rows:
            errors.append(f'{name}: no hadith in it')
        parts = SPLIT.get(lesson) if lesson not in audio else None
        offset = 0
        for part, length in parts or [(lesson, None)]:
            if part not in audio:
                errors.append(f'{name}: no {part}.opus on the server')
            for hadith, start, end in rows:
                if length is not None:
                    start, end = max(start - offset, 0), min(end - offset, length)
                    if start >= end:
                        continue
                timings.append([part, hadith, start, end])
            offset += length or 0

    timings.sort(key=lambda t: (lesson_order(t[0]), t[2]))
    before = None
    for row in timings:
        lesson, hadith, start, end = row
        if not HADITH.fullmatch(hadith) or any(
                not 1 <= int(n) <= LAST_HADITH
                for n in hadith.split('-')[0].split('/')):
            errors.append(f'{lesson}: {hadith!r} is not a hadith of {BOOK}')
        if type(start) is not int or type(end) is not int or not 0 <= start < end:
            errors.append(f'{lesson}: hadith {hadith} has a bad time {start} -> {end}')
        elif before and before[0] == lesson and start < before[3]:
            errors.append(f'{lesson}: hadith {hadith} starts before {before[1]} ends')
        before = row
    if errors:
        sys.exit('nothing was built or uploaded:\n  ' + '\n  '.join(errors))

    timed = {t[0] for t in timings}
    print(f'{len(timings)} timings in {len(timed)} lessons')
    print('audio with no timings:',
          ', '.join(sorted(audio - timed, key=lesson_order)) or 'none')
    return timings


def version_of(timings):
    text = SET_FILE + '\n' + ''.join(f'{a},{h},{s},{e}\n' for a, h, s, e in timings)
    return hashlib.sha256(text.encode('utf-8')).hexdigest()


def get(endpoint, app_key=None):
    """(status, body, nonce) of one request, signed when given the key."""
    nonce, headers = secrets.token_hex(16), {}
    if app_key is not None:
        device, ts = 'pc-check-' + secrets.token_hex(4), str(int(time.time()))
        message = f'{endpoint}\n{device}\n{ts}\n{nonce}'.encode()
        signature = hmac.new(_hmac(app_key, b'tafsir-timing/auth'), message,
                             hashlib.sha256).hexdigest()
        headers = {'X-TT-Device': device, 'X-TT-Time': ts,
                   'X-TT-Nonce': nonce, 'X-TT-Sig': signature}
    try:
        with urllib.request.urlopen(
                urllib.request.Request(API + endpoint, headers=headers), timeout=60) as r:
            return r.status, r.read(), nonce
    except urllib.error.HTTPError as error:
        return error.code, error.read(), nonce


def live_manifest(app_key):
    status, body, _ = get('manifest', app_key)
    if status != 200:
        sys.exit(f'the server did not give its manifest (got {status})')
    return json.loads(body)


def versions(manifest):
    return {(r['id'], f['name'], f['version'])
            for r in manifest['reciters'] for f in r['files']}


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
        'reciter_id': SET_ID, 'file_name': SET_FILE, 'book': BOOK,
        'audio_folder': AUDIO_FOLDER, 'timings': timings,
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
