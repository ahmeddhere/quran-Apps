"""Generate lib/features/audio/data/tafsir_timing_seed_data.dart from a
Sheekh Ali Mohamed Salah timing file (JSON), so the timings live only in the
user database — no timing file is bundled in the app's assets.

Every record is written as the JSON has it — nothing is corrected, filtered or
re-ordered — except that spaces in `file_name` become underscores, because the
audio files on the server are named that way ("Tafsiirka_Xisbiga_1-aad.mp3").
A space in a URL travels as %20, which some mobile proxies rewrite, and the
server then answers 404. The rows go in with INSERT OR IGNORE, so a record that
repeats another's (reciter, file, surah, ayah) — the table's unique key — keeps
the first and skips the repeat instead of failing the migration.

Usage:
    python tool/generate_tafsir_timing_seed.py [path/to/Quran_timing.json]

The default path is the Desktop copy the timings are edited in. After
regenerating, add a new SchemaMigration step that runs the seed again (see
TafsirTimingTable.migrations) so phones already past the current version pick
the new timings up.
"""

import json
import os
import sys

RECITER_ID = 1  # TafsirReciterTable.aliMohamedSalahId
ROWS_PER_STATEMENT = 400  # under SQLite's 500-row limit for one VALUES list

here = os.path.dirname(os.path.abspath(__file__))
default_src = os.path.join(os.path.expanduser('~'), 'Desktop', 'Quran_timing.json')
src = sys.argv[1] if len(sys.argv) > 1 else default_src
out = os.path.join(here, '..', 'lib', 'features', 'audio', 'data',
                   'tafsir_timing_seed_data.dart')

with open(src, encoding='utf-8') as f:
    records = json.load(f)

fields = ('file_name', 'surah_number', 'ayah_number', 'start_ms', 'end_ms')
for i, r in enumerate(records):
    missing = [k for k in fields if k not in r]
    if missing:
        sys.exit(f'record {i} is missing {missing}: {r}')
    for k in fields[1:]:
        if not isinstance(r[k], int):
            sys.exit(f'record {i} has a non-integer {k}: {r}')


def server_file_name(name):
    """The name the file has on the server: spaces replaced by underscores."""
    return name.replace(' ', '_')


def sql_text(value):
    return "'" + value.replace("'", "''") + "'"


def dart_string(value):
    return '"' + value.replace('\\', '\\\\').replace('"', '\\"').replace('$', '\\$') + '"'


statements = []
for start in range(0, len(records), ROWS_PER_STATEMENT):
    chunk = records[start:start + ROWS_PER_STATEMENT]
    values = ', '.join(
        f"({RECITER_ID}, {sql_text(server_file_name(r['file_name']))}, "
        f"{r['surah_number']}, "
        f"{r['ayah_number']}, {r['start_ms']}, {r['end_ms']})"
        for r in chunk
    )
    statements.append(
        'INSERT OR IGNORE INTO tafsir_timings '
        '(reciter_id, file_name, surah_number, ayah_number, start_ms, end_ms) '
        f'VALUES {values}'
    )

files = len({server_file_name(r['file_name']) for r in records})
with open(out, 'w', encoding='utf-8', newline='\n') as f:
    f.write('// GENERATED FILE — do not edit by hand.\n')
    f.write('// Produced by tool/generate_tafsir_timing_seed.py from '
            f'{os.path.basename(src)}\n')
    f.write(f'// ({len(records)} records, {files} audio files).\n')
    f.write('// Regenerate with: python tool/generate_tafsir_timing_seed.py '
            '[path/to/Quran_timing.json]\n\n')
    f.write('/// Plain SQL INSERT statements that put every tafsir timing for\n')
    f.write('/// Sheekh Ali Mohamed Salah into `tafsir_timings` — see\n')
    f.write('/// `TafsirTimingTable.migrations`, which runs them, so the timings\n')
    f.write('/// live only in the user database with no timing file in assets.\n')
    f.write(f'const int tafsirTimingSeedRecordCount = {len(records)};\n\n')
    f.write('const List<String> tafsirTimingSeedStatements = [\n')
    for s in statements:
        f.write(f'  {dart_string(s)},\n')
    f.write('];\n')

print(f'wrote {out}: {len(records)} records from {src}, '
      f'{files} files, {len(statements)} statements')
