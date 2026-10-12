"""Add the `somali_translation` table to assets/quran.db — the Somali
translation of the Quran's meaning by Mahmud Muhammad Abduh, as published by
Quran Uni (https://quran-uni.com/mos-haf/translations/so).

Quran Uni renders the translation one surah per HTML page; each verse sits in a
predictable block:

    <div id="ayah-N" class="surah-content">
      <p ... data-surah-id="S" data-ayah-id="N"> ...arabic... </p>
      <div class="translation-content translation-content-so">
        <p class="t-text-so translation-text">SOMALI</p>
      </div>
    </div>

A handful of verses (2:282 and 37:25-51 at the time of writing) are missing from
Quran Uni's pages. They are filled from api.alquran.cloud edition `so.abduh`,
which is the same translation — this script verifies the two agree on every
verse they share before writing anything.

Run after tool/build_quran_db.py, which must have already created assets/quran.db:
  python tool/build_somali_translation.py
"""

import html
import os
import re
import sqlite3
import sys
import time
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
DB = os.path.join(HERE, os.pardir, "assets", "quran.db")

SURAH_URL = "https://quran-uni.com/mos-haf/translations/so/{}"
ABDUH_URL = "https://api.alquran.cloud/v1/quran/so.abduh"

# Canonical ayah count per surah (Hafs).
AYAH_COUNTS = [7,286,200,176,120,165,206,75,129,109,123,111,43,52,99,128,111,110,98,135,112,78,118,64,77,227,93,88,69,60,34,30,73,54,45,83,182,88,75,85,54,53,89,59,37,35,38,29,18,45,60,49,62,55,78,96,29,22,24,13,14,11,11,18,12,12,30,52,52,44,28,28,20,56,40,31,50,40,46,42,29,19,36,25,22,17,19,26,30,20,15,21,11,8,8,19,5,8,8,11,11,8,3,9,5,4,7,3,6,3,5,4,5,6]

_BLOCK_RE = re.compile(
    r'data-surah-id="(?P<s>\d+)"\s+data-ayah-id="(?P<a>\d+)".*?'
    r'<div class="translation-content translation-content-so">\s*'
    r'<p class="t-text-so translation-text">(?P<t>.*?)</p>',
    re.S,
)
_TAG_RE = re.compile(r"<[^>]+>")


def _clean(raw):
    return re.sub(r"\s+", " ", html.unescape(_TAG_RE.sub("", raw))).strip()


def _norm(text):
    return re.sub(r"[^\w]", "", text.lower())


def _get(url):
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=45) as response:
                return response.read().decode("utf-8", "replace")
        except Exception as error:  # noqa: BLE001
            print(f"  retry {url} ({error})", file=sys.stderr)
            time.sleep(3 * (attempt + 1))
    raise SystemExit(f"could not fetch {url}")


def _load_abduh():
    data = json.loads(_get(ABDUH_URL))
    return {
        surah["number"]: {a["numberInSurah"]: a["text"].strip() for a in surah["ayahs"]}
        for surah in data["data"]["surahs"]
    }


def _scrape_surah(surah, page):
    found = {}
    for match in _BLOCK_RE.finditer(page):
        if int(match.group("s")) == surah:
            found[int(match.group("a"))] = _clean(match.group("t"))
    return found


def main():
    if not os.path.exists(DB):
        raise SystemExit(f"{DB} not found — run tool/build_quran_db.py first")

    abduh = _load_abduh()
    rows = []
    gaps = []
    compared = identical = 0

    for surah, count in enumerate(AYAH_COUNTS, start=1):
        scraped = _scrape_surah(surah, _get(SURAH_URL.format(surah)))
        for ayah in range(1, count + 1):
            text = scraped.get(ayah, "").strip()
            if not text:
                text = abduh[surah][ayah]
                gaps.append(f"{surah}:{ayah}")
            elif abduh.get(surah, {}).get(ayah):
                compared += 1
                identical += _norm(text) == _norm(abduh[surah][ayah])
            rows.append((surah, ayah, text))
        print(f"surah {surah:3d}: {count:3d} ayahs")
        time.sleep(0.35)

    if len(rows) != 6236:
        raise SystemExit(f"expected 6236 ayahs, got {len(rows)}")
    if identical != compared:
        raise SystemExit(
            f"Quran Uni and so.abduh disagree on {compared - identical} verses"
        )

    db = sqlite3.connect(DB)
    c = db.cursor()
    c.executescript(
        """
        DROP TABLE IF EXISTS somali_translation;
        CREATE TABLE somali_translation (
            id          INTEGER PRIMARY KEY,
            surah_id    INTEGER NOT NULL,
            ayah_number INTEGER NOT NULL,
            text        TEXT NOT NULL
        );
        CREATE INDEX idx_somali_surah_ayah
            ON somali_translation(surah_id, ayah_number);
        """
    )
    c.executemany(
        "INSERT INTO somali_translation (surah_id, ayah_number, text) "
        "VALUES (?,?,?)",
        rows,
    )
    db.commit()
    db.close()

    print(f"\nwrote {len(rows)} rows to somali_translation in {os.path.normpath(DB)}")
    print(f"verified {identical}/{compared} shared verses identical to so.abduh")
    print(f"filled {len(gaps)} verse(s) missing from Quran Uni: {gaps}")


if __name__ == "__main__":
    main()
