"""Builds `lib/features/hadith/data/hadith_audio_file_numbers.dart` — which
server recording belongs to each hadith of Sahih Muslim and Muwatta Malik.

Those two books' recordings (`Hadith_audio/muslim/`, `Hadith_audio/malik/`)
are numbered by al-Maktaba al-Shamela's count, not by the app's
`hadith_number`:

* Sahih Muslim — Shamela gives every chain its own number, 1–7563 (the
  introduction is 1–92 and has no recordings; Kitab al-Iman starts at 93).
  The app's DB uses Fuad Abdul-Baqi's 1–3033, several rows sharing one
  number (`muslim:8`, `muslim:8#2`, …).
* Muwatta Malik (Yahya's recension) — Shamela runs 1–1852 straight through
  the book; the recordings run 1–1858, a few numbers apart in places.

islamicurdubooks.com prints both numberings beside each hadith's Arabic text.
This script saves its baab pages once (under --cache), then:

* Muslim: pairs each DB row with the Shamela narration that carries the same
  Abdul-Baqi number and the most similar Arabic text.
* Malik: pairs each DB row with a Shamela number by text, then finds the
  recording as that number plus a small offset, fitted along the book against
  the recordings' file sizes. Only stretches where file size tracks text
  length as closely as the books numbered directly by `hadith_number` do
  (correlation >= 0.9 over >= 30 hadith) are kept.

Every pairing is then checked against the server listing (the file has to
exist, and no file may serve two rows). A hadith without a confident match is
left out, so the app shows it no Play button rather than a wrong recording.

    python tool/build_hadith_audio_map.py --db assets/quran_app.db --cache <dir>

Re-running reuses the saved pages; pass a fresh --cache to fetch them again.
"""

from __future__ import annotations

import argparse
import difflib
import html
import math
import os
import re
import sqlite3
import sys
import time
import urllib.request
from collections import defaultdict

SITE = "https://islamicurdubooks.com/hadith/ad.php?bsc_id="
AUDIO = "http://212.47.78.160/Hadith_audio/"  # HTTP: HTTPS forbids listings
AGENT = {"User-Agent": "Mozilla/5.0 quran-app-hadith-audio-map"}
# islamicurdubooks.com baab page ids for each book (bookid=2 and bookid=26).
PAGES = {"muslim": (4097, 5449), "malik": (37699, 38401)}
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), os.pardir,
                   "lib", "features", "hadith", "data", "hadith_audio_file_numbers.dart")

DIAC = re.compile(r"[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]")
ARABIC = re.compile(r'id="tashkeel_[^"]*_with"[^>]*>(.*?)</div>', re.S)
MUSLIM = re.compile(
    r'ترقیم عبدالباقی:\s*</span>\s*<span[^>]*>\s*([\d\-]+)\s*</span>.*?'
    r'ترقیم شاملہ:\s*</span>\s*-*\s*<span[^>]*>\s*(\d+)\s*</span>'
    r'\s*</div>\s*<div ' + ARABIC.pattern, re.S)
MALIK_NUMBER = re.compile(r'hno_color bold">\s*(\d+)\s*</span>')


def fetch(url: str) -> bytes:
    for attempt in range(4):
        try:
            return urllib.request.urlopen(urllib.request.Request(url, headers=AGENT), timeout=90).read()
        except Exception as error:  # noqa: BLE001 — retried, then raised
            if attempt == 3:
                raise
            print(f"  retry {url}: {error}", file=sys.stderr)
            time.sleep(5 * (attempt + 1))
    raise AssertionError


def save_pages(book: str, cache: str) -> list[str]:
    """Saves every baab page of [book] (following &page=N) and returns the paths in order."""
    folder = os.path.join(cache, book)
    os.makedirs(folder, exist_ok=True)
    first, last = PAGES[book]
    paths = []
    for bsc in range(first, last + 1):
        page = 1
        while True:
            path = os.path.join(folder, f"{bsc}.html" if page == 1 else f"{bsc}_p{page}.html")
            if os.path.exists(path):
                body = open(path, "rb").read()
            else:
                body = fetch(SITE + str(bsc) + ("" if page == 1 else f"&page={page}"))
                open(path, "wb").write(body)
                time.sleep(0.5)
            paths.append(path)
            if f"bsc_id={bsc}&page={page + 1}".encode() not in body:
                break
            page += 1
        if bsc % 100 == 0:
            print(f"  {book}: page {bsc} of {last}", file=sys.stderr)
    return paths


def norm(text: str | None) -> str:
    """Arabic letters only: no markup, diacritics, punctuation or spacing."""
    text = html.unescape(re.sub(r"<[^>]+>", " ", text or ""))
    text = DIAC.sub("", text)
    text = re.sub("[إأآٱ]", "ا", text).replace("ى", "ي").replace("ة", "ه")
    return re.sub(r"[^\u0621-\u064A]", "", text)


def similarity(a: str, b: str) -> float:
    return difflib.SequenceMatcher(None, a[:300], b[:300], autojunk=False).ratio()


def corr(xs, ys) -> float:
    xs = [math.log(x + 1) for x in xs]
    ys = [math.log(y + 1) for y in ys]
    n = len(xs)
    if n < 3:
        return float("nan")
    mx, my = sum(xs) / n, sum(ys) / n
    sx = math.sqrt(sum((x - mx) ** 2 for x in xs))
    sy = math.sqrt(sum((y - my) ** 2 for y in ys))
    return sum((x - mx) * (y - my) for x, y in zip(xs, ys)) / (sx * sy) if sx and sy else float("nan")


def server_files(folder: str, cache: str) -> dict[int, float]:
    """File number -> size in bytes, from the server's directory listing
    (saved under [cache] like the pages)."""
    path = os.path.join(cache, f"listing_{folder}.html")
    if not os.path.exists(path):
        open(path, "wb").write(fetch(f"{AUDIO}{folder}/?F=1"))
    listing = open(path, encoding="utf-8", errors="replace").read()
    out = {}
    for name, size in re.findall(r'href="(\d+)\.mp3".*?\d{4}-\d\d-\d\d \d\d:\d\d\s+([\d.]+[KMG]?)', listing):
        out[int(name)] = float(size.rstrip("KMG")) * {"K": 1e3, "M": 1e6, "G": 1e9}.get(size[-1], 1)
    return out


def db_rows(db: sqlite3.Connection, slug: str):
    return db.execute(
        "SELECT h.hadith_key, h.hadith_number, h.arabic_text FROM hadith h "
        "JOIN hadith_books b ON b.id = h.book_id WHERE b.slug = ? ORDER BY h.id", (slug,)).fetchall()


def unique_on_server(pairs: dict[str, int], files: dict[int, float]) -> dict[str, int]:
    claims = defaultdict(list)
    for key, number in pairs.items():
        claims[number].append(key)
    return {k: n for k, n in pairs.items() if n in files and len(claims[n]) == 1}


def build_muslim(db, cache) -> dict[str, int]:
    narrations = defaultdict(list)  # Abdul-Baqi number -> [(shamela, text)]
    seen = set()
    for path in save_pages("muslim", cache):
        for baqi, shamela, body in MUSLIM.findall(open(path, encoding="utf-8", errors="replace").read()):
            if baqi.isdigit() and int(shamela) not in seen:
                seen.add(int(shamela))
                narrations[int(baqi)].append((int(shamela), norm(body)))
    files = server_files("muslim", cache)
    rows = db_rows(db, "muslim")
    pairs = {}
    for key, number, text in rows:
        if number not in narrations:
            continue
        text = norm(text)
        score, shamela, theirs = max((similarity(text, t), s, t) for s, t in narrations[number])
        # A DB row much longer than the narration it starts with holds several
        # of Shamela's chains, so its one recording would stop part-way.
        if score >= 0.8 and 0.7 <= len(text) / max(1, len(theirs)) <= 1.4:
            pairs[key] = shamela
    pairs = unique_on_server(pairs, files)
    lengths = {k: len(t or "") for k, _, t in rows}
    check = corr([files[n] for n in pairs.values()], [lengths[k] for k in pairs])
    print(f"Muslim: {len(seen)} Shamela narrations read; {len(pairs)} of {len(rows)} hadith "
          f"matched (file size vs text length {check:.3f})", file=sys.stderr)
    return pairs


def build_malik(db, cache) -> dict[str, int]:
    site = {}
    for path in save_pages("malik", cache):
        page = open(path, encoding="utf-8", errors="replace").read()
        marks = [(m.start(), int(m.group(1))) for m in MALIK_NUMBER.finditer(page)]
        for i, (start, number) in enumerate(marks):
            end = marks[i + 1][0] if i + 1 < len(marks) else len(page)
            body = ARABIC.search(page, start, end)
            if body and number not in site:
                site[number] = norm(body.group(1))
    order = sorted(site)
    files = server_files("malik", cache)
    rows = db_rows(db, "malik")
    lengths = {k: len(t or "") for k, _, t in rows}

    # 1. DB row -> Shamela number, by text, searching near the row's place in the book.
    to_site = {}
    for i, (key, _, text) in enumerate(rows):
        centre = int(i * len(order) / len(rows))
        text = norm(text)
        score, number = max((similarity(text, site[order[j]]), order[j])
                            for j in range(max(0, centre - 80), min(len(order), centre + 80)))
        if score >= 0.8:
            to_site[key] = number

    # 2. Recording = Shamela number + offset; fit the offset along the book (Viterbi).
    items = sorted((n, k) for k, n in to_site.items())
    lf = [math.log(v) for v in files.values()]
    mf = sum(lf) / len(lf)
    sf = math.sqrt(sum((x - mf) ** 2 for x in lf) / len(lf))
    ll = [math.log(lengths[k] + 1) for _, k in items]
    ml = sum(ll) / len(ll)
    sl = math.sqrt(sum((x - ml) ** 2 for x in ll) / len(ll))
    offsets = range(-6, 9)
    step, missing = 3.0, 4.0

    def cost(i, off):
        number, key = items[i]
        size = files.get(number + off)
        if size is None:
            return missing
        return abs((math.log(size) - mf) / sf - (math.log(lengths[key] + 1) - ml) / sl)

    best = {o: cost(0, o) + step * abs(o) for o in offsets}
    back = []
    for i in range(1, len(items)):
        row, ptr = {}, {}
        for o in offsets:
            p = min(offsets, key=lambda q: best[q] + step * abs(o - q))
            row[o] = best[p] + step * abs(o - p) + cost(i, o)
            ptr[o] = p
        best = row
        back.append(ptr)
    path = [min(offsets, key=lambda o: best[o])]
    for ptr in reversed(back):
        path.append(ptr[path[-1]])
    path.reverse()

    # 3. Keep only long stretches of one offset whose sizes track the text closely.
    pairs, start = {}, 0
    for i in range(1, len(items) + 1):
        if i < len(items) and path[i] == path[start]:
            continue
        stretch = [(items[j][1], items[j][0] + path[j]) for j in range(start, i) if items[j][0] + path[j] in files]
        if len(stretch) >= 30 and corr([files[n] for _, n in stretch], [lengths[k] for k, _ in stretch]) >= 0.9:
            pairs.update(stretch)
        start = i
    pairs = unique_on_server(pairs, files)
    check = corr([files[n] for n in pairs.values()], [lengths[k] for k in pairs])
    print(f"Malik: {len(site)} Shamela hadith read; {len(to_site)} DB rows matched by text; "
          f"{len(pairs)} of {len(rows)} kept (file size vs text length {check:.3f})", file=sys.stderr)
    return pairs


def write_dart(muslim: dict[str, int], malik: dict[str, int], totals: dict[str, int]) -> None:
    def table(name: str, label: str, pairs: dict[str, int], total: int) -> list[str]:
        lines = [f"/// {label}: {len(pairs)} of {total} hadith have a matched recording.",
                 f"const Map<String, int> {name} = {{"]
        lines += [f"  '{k}': {v}," for k, v in sorted(pairs.items(), key=lambda kv: kv[1])]
        return lines + ["};", ""]

    lines = [
        "// GENERATED by tool/build_hadith_audio_map.py — do not edit by hand.",
        "//",
        "// Which recording on the server belongs to each hadith of the books whose",
        "// files are numbered by al-Maktaba al-Shamela's count rather than",
        "// `Hadith.hadithNumber`: `Hadith.hadithKey` -> file number. See",
        "// HadithAudioConfig.sources.",
        "",
    ]
    lines += table("muslimAudioFileNumbers", "Sahih Muslim", muslim, totals["muslim"])
    lines += table("malikAudioFileNumbers", "Muwatta Malik", malik, totals["malik"])
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))
    print("wrote", os.path.normpath(OUT), file=sys.stderr)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--db", required=True, help="the app's quran_app.db")
    parser.add_argument("--cache", required=True, help="folder for the saved islamicurdubooks.com pages")
    args = parser.parse_args()
    db = sqlite3.connect(args.db)
    totals = {s: len(db_rows(db, s)) for s in ("muslim", "malik")}
    write_dart(build_muslim(db, args.cache), build_malik(db, args.cache), totals)


if __name__ == "__main__":
    main()
