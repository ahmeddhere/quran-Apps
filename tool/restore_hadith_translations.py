"""Restores the English translations of Sahih Muslim and Muwatta Malik that the
Books9 rebuild (`tool/build_hadith_db_books9.py`) dropped.

That rebuild copied a translation only where exactly one old (sunnah.com)
hadith and exactly one new row shared a book and number. Muslim breaks both
sides — sunnah.com splits a number into `8a`, `8b`, … and Books9 into
`muslim:5`, `muslim:5#2`, … — and Malik's old numbering is another count
altogether, so most of their English was left behind in the old database.

This pairs each untranslated row of the bundled database with the old
hadith whose Arabic text it matches — within the same Abdul-Baqi number for
Muslim, near the same place in the book for Malik — and copies that
hadith's translation across, refreshing the row's search text. A pairing is
kept only when the texts are near-identical (similarity >= 0.8) and of
comparable length (0.7–1.4×; a much longer row holds several of the old
narrations, and one translation would cover only the first), and no old
hadith is used twice. Rows already translated are never touched.

    python tool/restore_hadith_translations.py \\
        --db assets/quran_app.db \\
        --old tool/hadith_db_backups/hadith.db.20261008-163623.bak

Back the database up first; it is not in git. The file is VACUUMed at the
end so its size changes — `BundledDatabase` re-copies an install's database
only when the asset's size differs.
"""

from __future__ import annotations

import argparse
import difflib
import html
import os
import re
import sqlite3
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_hadith_db_books9 import normalize  # noqa: E402 — the search text's own folding

_MARKS = re.compile(r"[ؐ-ًؚ-ٰٟۖ-ۭـ]")


def letters(text: str | None) -> str:
    """Arabic letters only, for comparing two editions' texts."""
    text = html.unescape(re.sub(r"<[^>]+>", " ", text or ""))
    text = _MARKS.sub("", text)
    text = re.sub("[إأآٱ]", "ا", text).replace("ى", "ي").replace("ة", "ه")
    return re.sub(r"[^ء-ي]", "", text)


def similarity(a: str, b: str) -> float:
    return difflib.SequenceMatcher(None, a[:300], b[:300], autojunk=False).ratio()


def rows(db: sqlite3.Connection, slug: str):
    return db.execute(
        "SELECT h.id, h.hadith_key, h.hadith_number, h.arabic_text, h.translation_text "
        "FROM hadith h JOIN hadith_books b ON b.id = h.book_id WHERE b.slug = ? ORDER BY h.id",
        (slug,)).fetchall()


def match_book(new: sqlite3.Connection, old: sqlite3.Connection, slug: str) -> dict[int, str]:
    """New row id -> translation, for the rows of [slug] that have none."""
    olds = [(n, letters(a), t) for _, _, n, a, t in rows(old, slug) if t and t.strip()]
    by_number: dict[int, list[int]] = {}
    for i, (n, _, _) in enumerate(olds):
        if n is not None:
            by_number.setdefault(n, []).append(i)
    current = rows(new, slug)
    best: dict[int, tuple[float, int]] = {}  # old index -> (score, new row id)
    for position, (row_id, _, number, arabic, translation) in enumerate(current):
        if translation and translation.strip():
            continue
        text = letters(arabic)
        if slug == "muslim":
            candidates = by_number.get(number, [])
        else:
            centre = int(position * len(olds) / len(current))
            candidates = range(max(0, centre - 60), min(len(olds), centre + 60))
        scored = [(similarity(text, olds[i][1]), i) for i in candidates]
        if not scored:
            continue
        score, i = max(scored)
        ratio = len(text) / max(1, len(olds[i][1]))
        if score >= 0.8 and 0.7 <= ratio <= 1.4 and score > best.get(i, (0, 0))[0]:
            best[i] = (score, row_id)
    return {row_id: olds[i][2] for i, (_, row_id) in best.items()}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--db", required=True, help="the bundled quran_app.db to update in place")
    parser.add_argument("--old", required=True, help="a pre-Books9 hadith.db that still has the English")
    args = parser.parse_args()

    size_before = os.path.getsize(args.db)
    new = sqlite3.connect(args.db)
    old = sqlite3.connect(f"file:{args.old}?mode=ro", uri=True)
    for slug in ("muslim", "malik"):
        before = sum(1 for r in rows(new, slug) if r[4] and r[4].strip())
        found = match_book(new, old, slug)
        for row_id, translation in found.items():
            arabic = new.execute("SELECT arabic_text FROM hadith WHERE id = ?", (row_id,)).fetchone()[0]
            new.execute("UPDATE hadith SET translation_text = ? WHERE id = ? "
                        "AND (translation_text IS NULL OR trim(translation_text) = '')", (translation, row_id))
            new.execute("UPDATE hadith_search SET text = ? WHERE hadith_id = ?",
                        (normalize(f"{arabic} {translation}"), row_id))
        total = len(rows(new, slug))
        print(f"{slug}: {before} -> {before + len(found)} of {total} translated (+{len(found)})")
    new.commit()
    new.execute("VACUUM")
    new.close()
    size_after = os.path.getsize(args.db)
    print(f"size {size_before} -> {size_after} bytes")
    if size_after == size_before:
        print("WARNING: size unchanged — installs will keep their old copy", file=sys.stderr)


if __name__ == "__main__":
    main()
