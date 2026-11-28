"""Publish the gapless reciters' ayah timings in assets/recitation_timings/ to
the server, sealed and signed like every other timing set.

Each reciter goes through `publish_tafsir_timings.py build --kind recitation`,
so the files are encrypted with tool/tafsir_secrets/master.key, kept outside
the web root (/var/lib/timing), and handed only to requests the app signs.
The raw JSONs are not listed in pubspec.yaml, so they never ship in the APK.

Usage:
    python tool/publish_recitation_timings.py            check every reciter
    python tool/publish_recitation_timings.py --upload   publish them
    python tool/publish_recitation_timings.py --only 41 44 [--upload]

A check builds and validates without touching the server. An upload is one
ssh connection per reciter (one password each, unless you use an ssh key);
a reciter that is already published and unchanged is skipped.
"""

import argparse
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, '..', 'assets', 'recitation_timings')
PUBLISH = os.path.join(HERE, 'publish_tafsir_timings.py')

# id (GaplessReciters in the app) -> its timing file in assets/recitation_timings.
TIMING_FILES = {
    41: 'minshawi_murattal.json',
    42: 'badr_al_turki.json',
    43: 'tawfeeq_as_sawaigh.json',
    44: 'alijon_qari.json',
    45: 'ahmad_tahoun.json',
    46: 'raad_al_kurdi.json',
    47: 'abdulrahman_alshahat.json',
    48: 'bandar_baleela.json',
    49: 'farman_shawani.json',
    50: 'peshawa_qadir_al-kurdi.json',
}


def main():
    parser = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    parser.add_argument('--upload', action='store_true',
                        help='publish to the server (default: check only)')
    parser.add_argument('--only', type=int, nargs='+', metavar='ID',
                        help='just these reciter ids')
    args = parser.parse_args()

    ids = args.only or sorted(TIMING_FILES)
    unknown = [i for i in ids if i not in TIMING_FILES]
    if unknown:
        sys.exit(f'no timing file for {unknown}; known: {sorted(TIMING_FILES)}')
    missing = [TIMING_FILES[i] for i in ids
               if not os.path.isfile(os.path.join(ASSETS, TIMING_FILES[i]))]
    if missing:
        sys.exit(f'missing in assets/recitation_timings: {missing}')

    failed = []
    for reciter_id in ids:
        print(f'\n=== reciter {reciter_id}: {TIMING_FILES[reciter_id]} ===', flush=True)
        command = [sys.executable, PUBLISH, 'build',
                   os.path.join(ASSETS, TIMING_FILES[reciter_id]),
                   '--kind', 'recitation', '--reciter-id', str(reciter_id)]
        if args.upload:
            command.append('--upload')
        if subprocess.run(command).returncode != 0:
            failed.append(reciter_id)
            if args.upload:
                # Stop: each upload builds on the manifest the last one left.
                break

    print()
    if failed:
        sys.exit(f'FAILED for {failed} — fix it and run again; the ones before '
                 'it are done.')
    print('All checked.' if not args.upload else
          'All published. Check with:  python tool/check_tafsir_timing_server.py')


if __name__ == '__main__':
    main()
