"""Publish a tafsir timing JSON to the server, so the app picks it up at its
next launch — no new build, no new SchemaMigration.

The server side is the quran-image FastAPI service (quran_image/tafsir_timings.py
in that repo): it holds the files in a folder no web server exposes, and hands
a timing set only to a request the app has signed. Two keys, kept apart:

  master.key  seals the files at rest. Lives on the server and in
              tool/tafsir_secrets/ on this PC — never in the app, so taking
              the APK apart does not reveal it.
  app.key     what the app signs requests with and opens responses with.
              Compiled into the app, split and masked in
              lib/features/audio/data/tafsir_timing_key.dart.

Both files under tool/tafsir_secrets/ and the Dart key file are gitignored.

Usage:
    python tool/publish_tafsir_timings.py init
        Once: create both keys (refuses to replace them — every installed
        app would stop syncing).

    python tool/publish_tafsir_timings.py server-setup
        Once: print the commands that put the keys on the server.

    python tool/publish_tafsir_timings.py build path/to/Quran_timing.json
        [--reciter-id 1] [--reciter-name "Sheekh Abdiqani Cayni"] [--upload]
        Every time timings change: seal each audio file's timings into its own
        .bin in tool/tafsir_timing_publish/ and update manifest.json. Only files
        whose timings changed get a new .bin, and phones download only those.
        Without --upload it only checks; with it, it publishes.

The JSON is the same list of records the seed generator reads:
    [{"file_name": ..., "surah_number": .., "ayah_number": ..,
      "start_ms": .., "end_ms": ..}, ...]

Gapless recitation timings (the app's GaplessReciters) go through the same
service and keys, under /v1/recitation-timings:

    python tool/publish_tafsir_timings.py build path/to/timings.json
        --kind recitation --reciter-id 101 [--upload]

Records need no file_name there: every ayah is in its surah's own file
(001.mp3 ...), and start_ms/end_ms count from the start of that file. All of
one reciter's ayahs are sealed as a single set, so a phone fetches it in one
request. Reciter ids are fixed by the app — see RECITATION_RECITERS.
"""

import argparse
import base64
import gzip
import hashlib
import hmac
import json
import os
import secrets
import subprocess
import sys
import tarfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..')
SECRETS_DIR = os.path.join(HERE, 'tafsir_secrets')
MASTER_KEY = os.path.join(SECRETS_DIR, 'master.key')
APP_KEY = os.path.join(SECRETS_DIR, 'app.key')
DART_KEY_FILE = os.path.join(ROOT, 'lib', 'features', 'audio', 'data',
                             'tafsir_timing_key.dart')
OUT_DIR = os.path.join(HERE, 'tafsir_timing_publish')

# the user quran-image.service runs as — files it uploads are already theirs
SERVER = 'ahmed@212.47.78.160'
SERVER_DIR = '/var/lib/timing'

MAGIC = b'QTT1'
NONCE_LEN = 16
TAG_LEN = 32

FIELDS = ('file_name', 'surah_number', 'ayah_number', 'start_ms', 'end_ms')
DEFAULT_RECITER_ID = 1  # TafsirReciterTable.abdiqaniCayniId
DEFAULT_RECITER_NAME = 'Sheekh Abdiqani Cayni'

# The app's GaplessReciters: id -> name. The id is what the app looks the
# timings up by, so it must match lib/features/audio/data/gapless_reciters.dart.
RECITATION_RECITERS = {
    101: 'Abdullah Awad Al-Juhany',
    102: 'Abdulaziz Az-Zahrani',
    103: 'Abdur-Rashid Sufi',
    41: 'Minshawi Murattal',
    42: 'Badr Al-Turki',
    43: "Tawfeeq As-Sawa'igh",
    44: 'Alijon Qari',
    45: 'Ahmad Tahoun',
    46: 'Raad Al-Kurdi',
    47: 'Abdulrahman Al-Shahat',
    48: 'Bandar Baleela',
    49: 'Farman Shawani',
    50: 'Peshawa Al-Kurdi',
}
# The one file name every recitation reciter's timings are published under —
# RecitationTimingDatabaseDataSource.fileName in the app.
RECITATION_FILE = 'ayah_timings'

# Where each reciter's timing files sit under SERVER_DIR (and OUT_DIR). These
# keep the old named folder: the manifest already points at the blobs there,
# and /var/lib/timing is not the web root the audio moved in.
RECITER_FOLDERS = {
    1: 'Tafsiir/Sh_Abdiqani_Cayni',
}
# Where each reciter's audio is under Apache's /Tafsiir/: his id, the same
# folder the app requests (TafsirAudioConfig, PerAyahTafsirReciters).
AUDIO_FOLDERS = {
    1: 'Tafsiir/1',
}


# --- crypto (same construction as quran_image/tafsir_timings.py) -------------

def _hmac(key, data):
    return hmac.new(key, data, hashlib.sha256).digest()


def keystream_xor(enc_key, nonce, data):
    out = bytearray(len(data))
    for block in range(0, (len(data) + 31) // 32):
        pad = _hmac(enc_key, nonce + block.to_bytes(8, 'big'))
        start = block * 32
        for i, b in enumerate(data[start:start + 32]):
            out[start + i] = b ^ pad[i]
    return bytes(out)


def master_keys(master):
    return _hmac(master, b'tafsir-timing/enc'), _hmac(master, b'tafsir-timing/mac')


def seal(enc_key, mac_key, plaintext):
    nonce = secrets.token_bytes(NONCE_LEN)
    body = MAGIC + nonce + keystream_xor(enc_key, nonce, plaintext)
    return body + _hmac(mac_key, body)


def unseal(enc_key, mac_key, sealed):
    body, tag = sealed[:-TAG_LEN], sealed[-TAG_LEN:]
    if not body.startswith(MAGIC) or not hmac.compare_digest(_hmac(mac_key, body), tag):
        raise ValueError('not sealed with this key')
    nonce = body[len(MAGIC):len(MAGIC) + NONCE_LEN]
    return keystream_xor(enc_key, nonce, body[len(MAGIC) + NONCE_LEN:])


AUDIO_BASE = 'http://212.47.78.160/'
PUBLISHED_ROWS = os.path.join(OUT_DIR, 'published_timings.json')

# Ayahs per surah, 1..114 — what tells a mistyped surah or ayah number.
AYAH_COUNTS = (
    7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128,
    111, 110, 98, 135, 112, 78, 118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73,
    54, 45, 83, 182, 88, 75, 85, 54, 53, 89, 59, 37, 35, 38, 29, 18, 45, 60,
    49, 62, 55, 78, 96, 29, 22, 24, 13, 14, 11, 11, 18, 12, 12, 30, 52, 52,
    44, 28, 28, 20, 56, 40, 31, 50, 40, 46, 42, 29, 19, 36, 25, 22, 17, 19,
    26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11, 11, 8, 3, 9, 5, 4, 7, 3,
    6, 3, 5, 4, 5, 6,
)
assert len(AYAH_COUNTS) == 114 and sum(AYAH_COUNTS) == 6236


def load_records(path):
    """(where, record) pairs from a folder of per-audio-file JSONs —
    {"file_name": ..., "clips": [{"surah_number", "ayah_number", "start_ms",
    "end_ms"}, ...]} — or from one JSON list of records that carry their own
    file_name."""
    if os.path.isdir(path):
        sources = sorted(os.path.join(path, n) for n in os.listdir(path)
                         if n.lower().endswith('.json'))
        if not sources:
            sys.exit(f'no .json files in {path}')
    else:
        sources = [path]
    records = []
    for source in sources:
        where = os.path.basename(source)
        try:
            with open(source, encoding='utf-8') as f:
                data = json.load(f)
        except (OSError, ValueError) as error:
            sys.exit(f'{where}: cannot read it ({error})')
        if isinstance(data, dict) and isinstance(data.get('clips'), list):
            for i, clip in enumerate(data['clips']):
                records.append((f'{where} clip {i + 1}',
                                {'file_name': data.get('file_name', ''), **clip}))
        elif isinstance(data, list):
            records += [(f'{where} record {i + 1}', r) for i, r in enumerate(data)]
        else:
            sys.exit(f'{where}: expected {{"file_name", "clips"}} or a list of records')
    if not records:
        sys.exit('no timings found')
    return records


def audio_files(folder):
    """The audio file names in the server's /<folder>/ (Apache's listing)."""
    import re
    import urllib.request
    url = f'{AUDIO_BASE}{folder}/'
    try:
        with urllib.request.urlopen(url, timeout=30) as response:
            html = response.read().decode('utf-8', 'replace')
    except OSError as error:
        sys.exit(f'cannot list the audio at {url} ({error}).\n'
                 'Run again with --skip-audio-check to build without it.')
    from urllib.parse import unquote
    return {unquote(m) for m in re.findall(r'href="([^"/?]+\.mp3)"', html, re.I)}


def removed_ayahs(rows, published=PUBLISHED_ROWS):
    """[(file, ["s:a", ...])] that the last published timings had and [rows]
    lacks."""
    try:
        with open(published, encoding='utf-8') as f:
            before = json.load(f)
    except (OSError, ValueError):
        return []
    now = {(r[0].lower(), r[1], r[2]) for r in rows}
    lost = {}
    for name, surah, ayah, *_ in sorted(before, key=lambda r: (r[1], r[2])):
        if (name.lower(), surah, ayah) not in now:
            lost.setdefault(name, []).append(f'{surah}:{ayah}')
    return sorted(lost.items())


def save_published(rows, published=PUBLISHED_ROWS):
    with open(published, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(rows, f, ensure_ascii=False, separators=(',', ':'))


def file_version(file_name, rows):
    """The version of one audio file's timings — rows of [surah, ayah,
    start_ms, end_ms]. The server's quran_image/tafsir_timings.py and the app's
    TafsirTimingDatabaseDataSource.fileVersion compute exactly the same, which
    is how a phone knows which files it already has."""
    text = file_name + '\n' + ''.join(
        f'{s},{a},{start},{end}\n'
        for s, a, start, end in sorted(rows, key=lambda r: (r[0], r[1])))
    return hashlib.sha256(text.encode('utf-8')).hexdigest()


def read_key(path):
    if not os.path.exists(path):
        sys.exit(f'no key yet — run: python tool/{os.path.basename(__file__)} init')
    with open(path, encoding='ascii') as f:
        return base64.b64decode(f.read().strip())


# --- commands ---------------------------------------------------------------

def write_dart_key(app_key):
    """The app key as two masked halves, so it is not one string in the APK.

    That stops `strings libapp.so` and a search for base64, nothing more: a
    determined reverse engineer can still rebuild it, which is why the server
    rate-limits every device and never gives this key anything but timings.
    """
    mask = secrets.token_bytes(len(app_key))
    masked = bytes(a ^ m for a, m in zip(app_key, mask))
    half = len(app_key) // 2

    def ints(b):
        return ', '.join(str(x) for x in b)

    with open(DART_KEY_FILE, 'w', encoding='utf-8', newline='\n') as f:
        f.write('// GENERATED by tool/publish_tafsir_timings.py init — do not edit.\n')
        f.write('// Gitignored: holds the key the app signs tafsir timing\n')
        f.write('// requests with. Changing it stops installed apps from syncing.\n\n')
        f.write('// Split and masked so the key is never one literal in the build.\n')
        f.write(f'const List<int> _a = [{ints(masked[:half])}];\n')
        f.write(f'const List<int> _b = [{ints(mask[half:])}];\n')
        f.write(f'const List<int> _c = [{ints(mask[:half])}];\n')
        f.write(f'const List<int> _d = [{ints(masked[half:])}];\n\n')
        f.write('/// The 32-byte app key — see [TafsirTimingCipher].\n')
        f.write('List<int> tafsirTimingAppKey() => [\n')
        f.write('  for (var i = 0; i < _a.length; i++) _a[i] ^ _c[i],\n')
        f.write('  for (var i = 0; i < _d.length; i++) _d[i] ^ _b[i],\n')
        f.write('];\n')


def cmd_init(_args):
    if os.path.exists(MASTER_KEY) or os.path.exists(APP_KEY):
        sys.exit(f'keys already exist in {SECRETS_DIR}. Replacing them would stop '
                 'every installed app from syncing; delete them by hand only if '
                 'you mean that.')
    os.makedirs(SECRETS_DIR, exist_ok=True)
    app_key = secrets.token_bytes(32)
    for path, key in ((MASTER_KEY, secrets.token_bytes(32)), (APP_KEY, app_key)):
        with open(path, 'w', encoding='ascii', newline='\n') as f:
            f.write(base64.b64encode(key).decode() + '\n')
    write_dart_key(app_key)
    print(f'wrote {MASTER_KEY}\nwrote {APP_KEY}\nwrote {DART_KEY_FILE}')
    print('\nKeep tool/tafsir_secrets/ backed up somewhere private: without '
          'master.key you cannot publish again.')


def cmd_server_setup(_args):
    read_key(MASTER_KEY), read_key(APP_KEY)
    print('Once, on this PC (the folder must belong to the user uvicorn runs as;')
    print('replace ahmed if it runs as someone else):\n')
    print(f'  ssh {SERVER} "mkdir -p {SERVER_DIR} && chmod 700 {SERVER_DIR}"')
    print(f'  scp "{MASTER_KEY}" "{APP_KEY}" {SERVER}:{SERVER_DIR}/')
    print(f'  ssh {SERVER} "chown -R ahmed: {SERVER_DIR} && chmod 600 {SERVER_DIR}/*.key"')
    print('\nThen deploy the updated quran-image code and restart it. If it does '
          f'not run with the default folder, set TAFSIR_TIMING_DIR={SERVER_DIR}.')


def cmd_build(args):
    master = read_key(MASTER_KEY)
    recitation = args.kind == 'recitation'
    if recitation:
        name = RECITATION_RECITERS.get(args.reciter_id)
        if name is None:
            sys.exit(f"reciter {args.reciter_id} is not one of the app's gapless "
                     f'reciters: {sorted(RECITATION_RECITERS)}')
        args.reciter_name = name
        # The audio is on other hosts, so there is no listing to check against.
        args.skip_audio_check = True
        # Named like the tafsir folders (Tafsiir/Sh_Abdiqani_Cayni), not numbered.
        # Only [A-Za-z0-9_-] survive: the folder goes into a shell command on
        # the server, where an apostrophe (Sawa'igh) would break it.
        import re
        folder = 'Recitation/' + re.sub(r'[^A-Za-z0-9_-]', '', name.replace(' ', '_'))
        manifest_name = 'recitation_manifest.json'
        published = os.path.join(OUT_DIR, f'published_recitation_{args.reciter_id}.json')
    else:
        folder = RECITER_FOLDERS.get(args.reciter_id)
        if folder is None:
            sys.exit(f'no folder for reciter {args.reciter_id}: add one to RECITER_FOLDERS')
        manifest_name = 'manifest.json'
        published = PUBLISHED_ROWS
    records = load_records(args.json)
    if recitation:
        # One set per reciter: every record lands in the same file.
        records = [(where, {**r, 'file_name': RECITATION_FILE}) for where, r in records]

    errors, rows, seen = [], [], set()
    for where, r in records:
        missing = [k for k in FIELDS if k not in r]
        if missing:
            errors.append(f'{where}: missing {missing}')
            continue
        if any(not isinstance(r[k], int) or isinstance(r[k], bool) for k in FIELDS[1:]):
            errors.append(f'{where}: a number is not a whole number: {r}')
            continue
        surah, ayah = r['surah_number'], r['ayah_number']
        # Recitation sets may carry ayah 0: the Basmala/lead-in before ayah 1.
        # The app stores it and never seeks to it, so it is kept as given.
        first_ayah = 0 if recitation else 1
        if not 1 <= surah <= 114 or not first_ayah <= ayah <= AYAH_COUNTS[surah - 1]:
            errors.append(f'{where}: {surah}:{ayah} is not an ayah'
                          + (f' (surah {surah} has {AYAH_COUNTS[surah - 1]})'
                             if 1 <= surah <= 114 else ''))
            continue
        if not 0 <= r['start_ms'] < r['end_ms']:
            errors.append(f'{where}: {surah}:{ayah} ends before it starts '
                          f'({r["start_ms"]} -> {r["end_ms"]})')
            continue
        # Same as the seed: the server's audio files use underscores, not spaces.
        name = r['file_name'].replace(' ', '_')
        key = (name.lower(), surah, ayah)
        if key in seen:
            # The table's unique key; the seed's INSERT OR IGNORE keeps the
            # first, so the app does too — say so rather than hide it.
            print(f'warning: {where}: {surah}:{ayah} appears twice; the first one is kept')
            continue
        seen.add(key)
        rows.append([name, surah, ayah, r['start_ms'], r['end_ms']])

    # Every file name must be an audio file the server really has — a wrong
    # name (even just its case: Apache's are case-sensitive) would leave that
    # whole file silent on every phone. A name that differs only in case is
    # corrected to the server's.
    if not args.skip_audio_check:
        audio_folder = AUDIO_FOLDERS.get(args.reciter_id, folder)
        audio = audio_files(audio_folder)
        by_lower = {n.lower(): n for n in audio}
        fixed = {}
        for row in rows:
            real = by_lower.get(row[0].lower())
            if real is None:
                errors.append(f'{row[0]}: no such audio file on the server '
                              f'({AUDIO_BASE}{audio_folder}/)')
                by_lower[row[0].lower()] = row[0]  # report it once
            elif real != row[0]:
                fixed[row[0]] = real
                row[0] = real
        if fixed:
            wrong, real = sorted(fixed.items())[0]
            print(f'note: {len(fixed)} file name(s) corrected to the server\'s '
                  f'spelling, e.g. {wrong} -> {real}')

    if errors:
        print(f'\n{len(errors)} problem(s) — nothing was built or uploaded:')
        for line in errors:
            print(f'  {line}')
        sys.exit(1)

    # What phones would lose: ayahs the last published timings had that these
    # do not. Usually a mistake (a wrong surah number, a file cut short), so it
    # stops unless asked for.
    lost = removed_ayahs(rows, published)
    if lost:
        print('\nThese ayahs are in the timings phones have now but not in this one:')
        for name, ayahs in lost:
            print(f'  {name}: {len(ayahs)} ayah(s), {ayahs[0]} .. {ayahs[-1]}')
        if not args.allow_removals:
            print('\nNothing was built or uploaded. Fix the JSON, or run again with '
                  '--allow-removals if they really should go.')
            sys.exit(1)

    # One sealed file per audio file, so a correction to one costs a phone one
    # small download. Unchanged files keep their version and are not rebuilt.
    by_file = {}
    for name, surah, ayah, start, end in rows:
        by_file.setdefault(name, []).append([surah, ayah, start, end])

    manifest_path = os.path.join(OUT_DIR, manifest_name)
    old_files = {}
    legacy = []
    if os.path.exists(manifest_path):
        with open(manifest_path, encoding='utf-8') as f:
            manifest = json.load(f)
        if manifest.get('format') != 3 and not recitation:
            # the one-file-per-reciter layout before this: its files go
            legacy = [r['file'] for r in manifest.get('reciters', []) if 'file' in r]
            manifest = {'format': 3, 'reciters': []}
    else:
        manifest = {'format': 3, 'reciters': []}
    for r in manifest['reciters']:
        if r['id'] == args.reciter_id:
            old_files = {f['name']: f for f in r['files']}

    files, changed = [], []
    for name in sorted(by_file):
        file_rows = sorted(by_file[name], key=lambda r: (r[0], r[1]))
        version = file_version(name, file_rows)
        # the audio file's own name, plus its version so a replaced file never
        # overwrites one a phone may be downloading
        base = name[:-4] if name.lower().endswith('.mp3') else name
        blob = f'{folder}/{base}.{version[:16]}.bin'
        files.append({'name': name, 'version': version,
                      'records': len(file_rows), 'blob': blob})
        local = os.path.join(OUT_DIR, *blob.split('/'))
        old = old_files.get(name)
        if old and old['version'] == version and old['blob'] == blob \
                and os.path.exists(local):
            continue
        payload = json.dumps({
            'reciter_id': args.reciter_id,
            'file_name': name,
            'timings': file_rows,
        }, ensure_ascii=False, separators=(',', ':')).encode('utf-8')
        sealed = seal(*master_keys(master), gzip.compress(payload, mtime=0))
        assert gzip.decompress(unseal(*master_keys(master), sealed)) == payload
        os.makedirs(os.path.dirname(local), exist_ok=True)
        with open(local, 'wb') as f:
            f.write(sealed)
        changed.append(blob)

    kept = {f['blob'] for f in files}
    removed_names = sorted(set(old_files) - set(by_file))
    obsolete = sorted(({f['blob'] for f in old_files.values()} | set(legacy)) - kept)
    if not changed and not removed_names and not obsolete and old_files:
        print(f'reciter {args.reciter_id}: all {len(files)} files unchanged '
              '— nothing to upload.')
        return

    manifest['reciters'] = sorted(
        [r for r in manifest['reciters'] if r['id'] != args.reciter_id] + [{
            'id': args.reciter_id,
            'name': args.reciter_name,
            'files': files,
        }],
        key=lambda r: r['id'],
    )
    # kept so a failed upload can put it back: the local manifest must keep
    # saying what the server has, or the next run would find nothing to upload
    previous = None
    if os.path.exists(manifest_path):
        with open(manifest_path, 'rb') as f:
            previous = f.read()
    with open(manifest_path, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)
        f.write('\n')

    def restore_manifest():
        if previous is None:
            os.remove(manifest_path)
        else:
            with open(manifest_path, 'wb') as f:
                f.write(previous)

    def drop_obsolete():
        for blob in obsolete:
            try:
                os.remove(os.path.join(OUT_DIR, *blob.split('/')))
            except OSError:
                pass

    print(f'reciter {args.reciter_id}: {len(rows)} timings in {len(files)} files '
          f'({SERVER_DIR}/{folder}/); {len(changed)} changed, '
          f'{len(removed_names)} removed')
    real_ayahs = sum(1 for r in rows if r[2] >= 1)  # [name, surah, ayah, ...]; not ayah 0
    if recitation and real_ayahs < sum(AYAH_COUNTS):
        # Not an error — an ayah without a timing just will not play — but
        # worth seeing before it ships.
        print(f'note: {sum(AYAH_COUNTS) - real_ayahs} of {sum(AYAH_COUNTS)} '
              'ayahs have no timing and will not play for this reciter')
    for blob in changed:
        print(f'  changed  {blob.rsplit("/", 1)[1]}')
    for name in removed_names:
        print(f'  removed  {name}')

    # On the server, in this order: the changed .bin files and the manifest
    # (under another name) arrive, permissions close, the manifest is renamed
    # into place — so a phone never sees one naming a missing or half-written
    # file — and only then do old files go.
    finish = (f'chmod -R u=rwX,go= {SERVER_DIR} && '
              f'mv {SERVER_DIR}/{manifest_name}.new {SERVER_DIR}/{manifest_name}')
    if obsolete:
        finish += ' && rm -f ' + ' '.join(f'{SERVER_DIR}/{b}' for b in obsolete)

    if not args.upload:
        # A check, not a publish: put the manifest back, so the local state
        # keeps saying what the server has and --upload still sends all of it.
        restore_manifest()
        print('\nChecked only — nothing was uploaded or recorded. '
              'Run again with --upload to publish.')
        return

    # One connection, so one password: the files travel as a tar stream that
    # the server unpacks in place, then the same command finishes the job.
    print(f'\nUploading {len(changed)} file(s) and the manifest ...')
    proc = subprocess.Popen(
        ['ssh', SERVER, f'cd {SERVER_DIR} && tar xf - && {finish}'],
        stdin=subprocess.PIPE)
    try:
        with tarfile.open(fileobj=proc.stdin, mode='w|') as tar:
            def add(path, arcname):
                info = tar.gettarinfo(path, arcname)
                info.mode, info.uid, info.gid = 0o600, 0, 0
                info.uname = info.gname = ''
                with open(path, 'rb') as f:
                    tar.addfile(info, f)
            for blob in changed:
                add(os.path.join(OUT_DIR, *blob.split('/')), blob)
            add(manifest_path, f'{manifest_name}.new')
    except OSError:
        pass  # ssh quit early (wrong password, no connection): reported below
    finally:
        try:
            proc.stdin.close()
        except OSError:
            pass
    if proc.wait() != 0:
        restore_manifest()
        sys.exit('\nSTOPPED: the upload did not finish. The phones still get the '
                 'previous timings. Fix the problem and run this again.')
    drop_obsolete()
    save_published(rows, published)
    print('\nDone. Check with:  python tool/check_tafsir_timing_server.py')


def main():
    parser = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    sub = parser.add_subparsers(dest='command', required=True)
    sub.add_parser('init').set_defaults(run=cmd_init)
    sub.add_parser('server-setup').set_defaults(run=cmd_server_setup)
    build = sub.add_parser('build')
    build.add_argument('json', help='a folder of per-file JSONs '
                       '({"file_name", "clips"}), or one JSON list of records')
    build.add_argument('--allow-removals', action='store_true',
                       help='publish even if ayahs phones have now would go')
    build.add_argument('--skip-audio-check', action='store_true',
                       help='do not check file names against the server\'s audio')
    build.add_argument('--kind', choices=('tafsir', 'recitation'), default='tafsir',
                       help="tafsir timings (default), or a gapless reciter's "
                       'ayah timings inside its surah files')
    build.add_argument('--reciter-id', type=int, default=DEFAULT_RECITER_ID)
    build.add_argument('--reciter-name', default=DEFAULT_RECITER_NAME)
    build.add_argument('--upload', action='store_true',
                       help='upload the changed files to the server as well')
    build.set_defaults(run=cmd_build)
    args = parser.parse_args()
    args.run(args)


if __name__ == '__main__':
    main()
