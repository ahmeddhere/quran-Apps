"""Publish the audio catalog (tool/audio_catalog/audio_catalog.json): every
Qur'an reciter, Tafsiir Sheikh and hadith book the app offers, so one added on
the server reaches phones without an app update.

It is published by tool/publish_timings.py as /data/timings/catalog.json,
beside the timings; its version is the SHA-256 of the text. The app side is
lib/features/audio/data/audio_catalog.dart (reading) and audio_catalog_sync.dart
(fetching). A phone uses a new catalog from its next launch.

Rules this checks before anything is uploaded:

  * Every section counts its own ids from 1, with no gaps: quran 1, 2, 3 ...,
    tafsir 1, 2, 3 ..., hadith 1, 2, 3 ..., and so on.
  * An id, once published, always means the same reciter / Sheikh / book: its
    server folder and the choice saved on phones hang on it. Add at the end;
    to take one away, set "hidden": true, never delete or renumber.
  * Server folders are the id, e.g. Tafsiir 9 is /Tafsiir/9/, a new hadith
    book 9 is /Hadith_audio/9/ (the first eight keep their slug folders).
  * quran 51-53 keep "legacy_id" 101-103 (their ids on phones); no other
    entry has one.
  * A set's timings carry the same id, in its kind's folder: Qur'an reciter
    48 is /data/timings/quran/48/, tafsir 8 is tafsir/8/ (publish_timings.py).

Adding a Sheikh:
  1. upload his audio to the server, in a folder named by his new id;
  2. for a gapless reciter or a lesson-timed Tafsiir Sheikh, publish his
     timings first (publish_recitation_timings.py / publish_tafsir_set_timings.py)
     -- without them the app keeps him hidden;
  3. add his entry at the end of his section here, run this with
     --check-audio, then publish_timings.py --upload.

Usage:
    python tool/publish_audio_catalog.py                check only
    python tool/publish_audio_catalog.py --check-audio  also ask the server for
                                        one file of every new entry
    python tool/publish_timings.py --upload             publish it
"""

import argparse
import hashlib
import json
import os
import re
import sys
import urllib.error
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
CATALOG = os.path.join(HERE, 'audio_catalog', 'audio_catalog.json')
FORMAT = 1
TIMINGS_URL = 'https://212.47.78.160/data/timings/'

AUDIO_HOST = 'https://212.47.78.160/'

# What this app build already ships with (the app's bundled lists). Entries up
# to these ids must keep their identity; new ones come after them.
BUNDLED = {'quran': 53, 'tafsir': 8, 'hadith': 8}
LEGACY_QURAN = {51: 101, 52: 102, 53: 103}
FILE_MAPS = {None, 'muslim', 'malik'}
EXTENSIONS = {'mp3', 'ogg', 'opus', 'm4a'}
SECTIONS = ('quran', 'tafsir', 'hadith', 'hadith_tafsir', 'adkar', 'adhan',
            'fiqh_books', 'fiqh_audio')


def is_folder_url(value):
    return (isinstance(value, str) and value.startswith('https://')
            and value.endswith('/') and len(value) > len('https://x/'))


def check(catalog):
    """The catalog's errors, as text; empty when it can be published."""
    errors = []

    def need(passed, what):
        if not passed:
            errors.append(what)

    need(catalog.get('format') == FORMAT, f'"format" must be {FORMAT}')
    for name in SECTIONS:
        section = catalog.get(name)
        if not isinstance(section, list):
            errors.append(f'"{name}" must be a list')
            continue
        for i, entry in enumerate(section):
            if not isinstance(entry, dict) or entry.get('id') != i + 1:
                errors.append(f'{name}: entry {i + 1} must have "id": {i + 1} '
                              '(ids count from 1 with no gaps)')
        for entry in section:
            if isinstance(entry, dict) and 'set_id' in entry:
                errors.append(f'{name} {entry.get("id")}: no "set_id" -- '
                              'timings carry the entry\'s own id')
    if errors:
        return errors

    names = set()
    for r in catalog['quran']:
        where = f'quran {r["id"]}'
        need(r.get('kind') in ('gapped', 'gapless'), f'{where}: kind must be gapped or gapless')
        need(isinstance(r.get('name'), str) and r['name'].strip(), f'{where}: no name')
        need(r.get('name') not in names, f'{where}: name "{r.get("name")}" is used twice')
        names.add(r.get('name'))
        need(is_folder_url(r.get('mp3_url')), f'{where}: mp3_url must be https and end in /')
        need('opus_url' in r, f'{where}: give opus_url (null when the server has no Opus)')
        if r.get('kind') == 'gapless':
            need(r.get('opus_url') is None or is_folder_url(r['opus_url']),
                 f'{where}: opus_url must be null or https ending in /')
        else:
            # Gapped reciters play one MP3 per ayah (everyayah.com has no Opus).
            need(r.get('opus_url') is None, f'{where}: a gapped reciter has no opus_url')
        need(r.get('legacy_id') == LEGACY_QURAN.get(r['id']),
             f'{where}: legacy_id must be {LEGACY_QURAN.get(r["id"])}')

    for s in catalog['tafsir']:
        where = f'tafsir {s["id"]}'
        need(isinstance(s.get('name'), str) and s['name'].strip(), f'{where}: no name')
        if s['id'] == 1:
            need(s.get('kind') == 'files', f'{where}: Sheekh Abdiqani is kind "files"')
        elif s.get('kind') == 'timed':
            need(isinstance(s.get('lesson_bytes'), int) and s['lesson_bytes'] > 0,
                 f'{where}: lesson_bytes must be a positive number')
        else:
            need(s.get('kind') == 'per_ayah', f'{where}: kind must be per_ayah or timed')

    books = set()
    for b in catalog['hadith']:
        where = f'hadith {b["id"]}'
        need(isinstance(b.get('book'), str) and re.fullmatch(r'[a-z0-9-]+', b['book']),
             f'{where}: book must be the slug in the hadith database')
        need(b.get('book') not in books, f'{where}: book "{b.get("book")}" is listed twice')
        books.add(b.get('book'))
        need(isinstance(b.get('folder'), str) and re.fullmatch(r'[A-Za-z0-9_-]+', b['folder']),
             f'{where}: bad folder')
        if b['id'] > BUNDLED['hadith']:
            need(b.get('folder') == str(b['id']), f'{where}: its folder must be "{b["id"]}"')
        need(re.fullmatch(r'[A-Za-z0-9_-]*', str(b.get('prefix', ''))), f'{where}: bad prefix')
        need(isinstance(b.get('digits', 4), int) and 1 <= b.get('digits', 4) <= 8,
             f'{where}: digits must be 1-8')
        need(b.get('ext', 'mp3') in EXTENSIONS, f'{where}: ext must be one of {sorted(EXTENSIONS)}')
        need(b.get('file_map') in FILE_MAPS, f'{where}: file_map must be null, muslim or malik')

    fiqh_books = {b['id'] for b in catalog['fiqh_books']}
    for a in catalog['fiqh_audio']:
        need(a.get('book_id') in fiqh_books, f'fiqh_audio {a["id"]}: book_id is not a fiqh book')
    return errors


def check_frozen(catalog, published):
    """Errors for entries whose identity changed since the catalog last
    published (`published`, or None for the first time)."""
    if published is None:
        return []
    errors = []
    keys = {'quran': ('legacy_id', 'kind'), 'tafsir': ('kind',),
            'hadith': ('book',), 'hadith_tafsir': ('book',),
            'adhan': ('raw',), 'fiqh_books': ('key',), 'fiqh_audio': ('book_id',)}
    for name, fields in keys.items():
        new = catalog.get(name, [])
        old = published.get(name, [])
        if len(new) < len(old):
            errors.append(f'{name}: {len(old) - len(new)} entries were removed; '
                          'set "hidden": true instead')
        for before, now in zip(old, new):
            for field in fields:
                if before.get(field) != now.get(field):
                    errors.append(f'{name} {now["id"]}: {field} was '
                                  f'{before.get(field)!r}, now {now.get(field)!r}')
    return errors


def exists(url):
    request = urllib.request.Request(url, method='HEAD')
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            return response.status == 200
    except urllib.error.HTTPError as error:
        return False if error.code == 404 else None
    except OSError:
        return None


def audio_samples(catalog, published):
    """(what, url) of one file of every entry new since the last publish."""
    old = {name: len(published.get(name, [])) if published else BUNDLED.get(name, 0)
           for name in SECTIONS}
    for r in catalog['quran'][old['quran']:]:
        if r.get('hidden'):
            continue
        name = '001.mp3' if r['kind'] == 'gapless' else '001001.mp3'
        yield f'quran {r["id"]}', r['mp3_url'] + name
        if r['kind'] == 'gapless':
            yield f'quran {r["id"]}', r['mp3_url'] + '114.mp3'
        if r.get('opus_url'):
            yield f'quran {r["id"]} opus', r['opus_url'] + '001.opus'
            yield f'quran {r["id"]} opus', r['opus_url'] + '114.opus'
    for s in catalog['tafsir'][old['tafsir']:]:
        if s.get('hidden') or s['kind'] == 'files':
            continue
        name = '1.opus' if s['kind'] == 'timed' else '001001.mp3'
        yield f'tafsir {s["id"]}', f'{AUDIO_HOST}Tafsiir/{s["id"]}/{name}'
    for b in catalog['hadith'][old['hadith']:]:
        if b.get('hidden'):
            continue
        number = str(1).zfill(b.get('digits', 4))
        yield (f'hadith {b["id"]}', f'{AUDIO_HOST}Hadith_audio/{b["folder"]}/'
               f'{b.get("prefix", "")}{number}.{b.get("ext", "mp3")}')


def check_audio(catalog, published, manifest):
    """Errors for new entries whose audio the server lacks; notes for those
    whose timings it lacks."""
    errors = []
    for what, url in audio_samples(catalog, published):
        found = exists(url)
        if found is None:
            errors.append(f'{what}: could not ask the server for {url}')
        elif not found:
            errors.append(f'{what}: the server has no {url}')
        else:
            print(f'  OK    {what}: {url}')
    sets = {(s['kind'], s['id']) for s in manifest['sets']} if manifest else set()
    old = len(published['quran']) if published else BUNDLED['quran']
    for r in catalog['quran'][old:]:
        if r['kind'] == 'gapless' and ('quran', r['id']) not in sets:
            print(f'  NOTE  quran {r["id"]}: no timings published yet; phones '
                  'keep him hidden until there are')
    old = len(published['tafsir']) if published else BUNDLED['tafsir']
    for s in catalog['tafsir'][old:]:
        if s['kind'] == 'timed' and ('tafsir', s['id']) not in sets:
            print(f'  NOTE  tafsir {s["id"]}: no timings published yet '
                  f'(tafsir/{s["id"]}); phones keep him hidden until there are')
    return errors


def catalog_text(catalog):
    return json.dumps(catalog, ensure_ascii=False, separators=(',', ':'))


def version_of(text):
    return hashlib.sha256(text.encode('utf-8')).hexdigest()


def fetch_json(name):
    """TIMINGS_URL + name, decoded; None when the server has none."""
    try:
        with urllib.request.urlopen(TIMINGS_URL + name, timeout=60) as response:
            return json.loads(response.read())
    except urllib.error.HTTPError as error:
        if error.code == 404:
            return None
        sys.exit(f'the server did not give {name} (got {error.code})')
    except OSError as error:
        sys.exit(f'could not ask the server for {name}: {error}')


def main():
    parser = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    parser.add_argument('--check-audio', action='store_true')
    args = parser.parse_args()

    with open(CATALOG, encoding='utf-8') as f:
        catalog = json.load(f)
    errors = check(catalog)
    if errors:
        sys.exit('the catalog has errors:\n  ' + '\n  '.join(errors))
    text = catalog_text(catalog)
    counts = ', '.join(f'{name} {len(catalog[name])}' for name in SECTIONS)
    print(f'{counts}\nversion {version_of(text)[:16]}')

    if args.check_audio:
        published = fetch_json('catalog.json')
        errors = (check_frozen(catalog, published)
                  + check_audio(catalog, published, fetch_json('manifest.json')))
        if errors:
            sys.exit('the catalog has errors:\n  ' + '\n  '.join(errors))
    print('Checked. Publish it with: py tool/publish_timings.py --upload')


if __name__ == '__main__':
    main()
