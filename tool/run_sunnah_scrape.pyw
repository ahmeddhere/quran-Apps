"""Windowless runner for `tool/scrape_sunnah_meta.py`'s remaining phases, for
Task Scheduler (`QuranApps-SunnahScrape`): `pythonw` opens no console window
to be closed by accident. Logs to tool/sunnah_raw_clusters.log and ends with
a FINISHED line. Resumable — rerun it any time."""

import datetime
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
os.chdir(os.path.dirname(HERE))
sys.path.insert(0, HERE)
log = open(os.path.join(HERE, "sunnah_raw_clusters.log"), "a", encoding="utf-8", buffering=1)
sys.stdout = sys.stderr = log

import scrape_sunnah_meta as meta  # noqa: E402

# The task re-fires every 30 minutes as a safety net; once everything is
# fetched there is nothing left to do.
DONE = os.path.join(meta.RAW, "_complete")
if os.path.exists(DONE):
    sys.exit(0)

print(f"STARTED {datetime.datetime.now():%Y-%m-%d %H:%M:%S}")
failed = meta._load_failed()
meta.phase_narrators(failed)
meta.phase_clusters(failed)
meta.phase_permalinks(failed)
# Teacher/student profiles (meta.phase_relations) are not wanted.
meta.status()
# Only network failures are worth another run; a 404 page does not exist.
if all(v.startswith("HTTP 404") for v in meta._load_failed().values()):
    open(DONE, "w").close()
    print(f"FINISHED {datetime.datetime.now():%Y-%m-%d %H:%M:%S}")
else:
    print("ended with network failures; the next run retries them")
    for url in [u for u, v in meta._load_failed().items() if not v.startswith("HTTP 404")]:
        failed.pop(url, None)
    meta._save_failed(failed)
