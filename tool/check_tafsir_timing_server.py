"""Check the server's tafsir-timing endpoints from this PC, the way the app
uses them: an unsigned request must get 404, a signed one the manifest, and
the published set must download and open with app.key.

Usage:
    python tool/check_tafsir_timing_server.py [https://212.47.78.160]
"""

import base64
import gzip
import hashlib
import hmac
import json
import os
import secrets
import sys
import time
import urllib.error
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from publish_tafsir_timings import APP_KEY, file_version, read_key, unseal  # noqa: E402

BASE = (sys.argv[1] if len(sys.argv) > 1 else 'https://212.47.78.160').rstrip('/')
DEVICE = 'pc-check-' + secrets.token_hex(4)


def _hmac(key, data):
    return hmac.new(key, data, hashlib.sha256).digest()


def get(endpoint, app_key=None):
    """(status, body, nonce) for GET /v1/tafsir-timings/<endpoint>."""
    headers = {}
    nonce = secrets.token_hex(16)
    if app_key is not None:
        ts = str(int(time.time()))
        auth = _hmac(app_key, b'tafsir-timing/auth')
        sig = hmac.new(auth, f'{endpoint}\n{DEVICE}\n{ts}\n{nonce}'.encode(),
                       hashlib.sha256).hexdigest()
        headers = {'X-TT-Device': DEVICE, 'X-TT-Time': ts,
                   'X-TT-Nonce': nonce, 'X-TT-Sig': sig}
    request = urllib.request.Request(f'{BASE}/v1/tafsir-timings/{endpoint}', headers=headers)
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            return response.status, response.read(), nonce
    except urllib.error.HTTPError as error:
        return error.code, error.read(), nonce


def check(ok, what):
    print(('  OK    ' if ok else '  FAIL  ') + what)
    return ok


def main():
    app_key = read_key(APP_KEY)
    print(f'Checking {BASE}\n')
    passed = True

    status, _, _ = get('manifest')
    passed &= check(status == 404, f'unsigned request is refused (got {status})')

    status, _, _ = get('manifest', app_key=os.urandom(32))
    passed &= check(status == 404, f'request signed with a wrong key is refused (got {status})')

    status, body, _ = get('manifest', app_key=app_key)
    if not check(status == 200, f'signed manifest request is answered (got {status})'):
        print('\n  The endpoints are not live yet, or app.key on the server differs.')
        return 1
    manifest = json.loads(body)
    if not check(manifest.get('format') == 3, f"manifest is per-file (format {manifest.get('format')})"):
        return 1

    for reciter in manifest['reciters']:
        total = sum(f['records'] for f in reciter['files'])
        print(f"        reciter {reciter['id']}: {reciter['name']}, "
              f"{len(reciter['files'])} files, {total} timings")
        bad = []
        for entry in reciter['files']:
            status, body, nonce = get(
                f"reciters/{reciter['id']}/files/{entry['version']}", app_key=app_key)
            if status != 200:
                bad.append(f"{entry['name']}: got {status}")
                continue
            k = _hmac(app_key, b'tafsir-timing/resp/' + nonce.encode())
            try:
                payload = json.loads(gzip.decompress(
                    unseal(_hmac(k, b'enc'), _hmac(k, b'mac'), body)))
            except ValueError as error:
                bad.append(f"{entry['name']}: does not open ({error})")
                continue
            # what the app checks too: the timings are the version it asked for
            if file_version(payload['file_name'], payload['timings']) != entry['version'] \
                    or len(payload['timings']) != entry['records']:
                bad.append(f"{entry['name']}: content does not match its version")
        passed &= check(not bad, f"reciter {reciter['id']}: all "
                        f"{len(reciter['files'])} files download, open and match")
        for line in bad:
            print(f'          {line}')

    print('\nAll good.' if passed else '\nSomething is wrong — see FAIL above.')
    return 0 if passed else 1


if __name__ == '__main__':
    sys.exit(main())
