"""Converts `tool/hadith_raw/**` (fetched by `tool/scrape_sunnah.py`) into
`assets/hadith.db` — the Hadith feature's bundled, read-only database,
opened at runtime by `HadithDatabase` the same way `QuranDatabase` opens
`assets/quran.db`.

Run offline at build time so the app never scrapes or parses HTML at
runtime:

    python tool/scrape_sunnah.py
    python tool/build_hadith_db.py

Refuses to build on an incomplete scrape (missing chapters, or chapters
recorded in `tool/hadith_raw/_failed.json`) unless `--allow-incomplete` is
given, which is for iterating locally against a partial fetch — never for a
real release build.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sqlite3
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hadith_keys  # noqa: E402
import sunnah_schema  # noqa: E402

RAW_DIR = "tool/hadith_raw"
OUT = "assets/hadith.db"
# Must match tool/scrape_sunnah.py's RAW_FORMAT.
RAW_FORMAT = 2

# sunnah.com's Arabic hadith text is the sanad (chain of transmission) run
# on directly into the matn (the actual saying), with no structural marker
# between them — except that the matn is consistently wrapped in a pair of
# ASCII double-quote characters when it's a direct quotation (verified by
# sampling every book in `tool/hadith_raw`: Bukhari/Muslim/AbudDawud/
# Tirmidhi/Nasai/IbnMajah/Malik/Darimi all quote the matn this way; Musnad
# Ahmad never does, so it simply gets no split — better than guessing).
# Splitting on the first quote is a mechanical substring cut of the text
# sunnah.com already gives us: it never invents a narrator or reorders one,
# it only separates "everything before the quoted saying" from the saying
# itself. `arabic_text` itself is left untouched (still the full text).
_MATN_QUOTE_RE = re.compile(r'"')

# A short, closed list of Sunan compilers' own editorial asides that
# sunnah.com's English translation appends verbatim after the hadith's
# matn — e.g. "Abu Dawud said: This tradition has been transmitted by...".
# Anything from the marker to the end of the string is the compiler's own
# note, not part of the translated hadith text, so it's split out into its
# own field rather than left buried inside `translation_text`. Verified by
# sampling: appears in ~14% of Abu Dawud, a handful of Tirmidhi/Nasai/Ibn
# Majah entries, and never in Bukhari/Muslim/Ahmad/Malik/Darimi — so most
# hadith simply get `note = None`, which is the honest answer for them.
_COMPILER_NOTE_RE = re.compile(
    r"(Abu\s+\`?Eisa|Abu\s+Dawud|Abu\s+Da['’]?ud|An-Nasa['’]?i|"
    r"Ibn\s+Majah|Ahmad|Ad-Darimi|Malik)\s+said\s*:",
    re.IGNORECASE,
)


def split_sanad_matn(arabic_text: str) -> str | None:
    """The sanad (chain) portion of `arabic_text`, when the matn is quoted
    — see `_MATN_QUOTE_RE`. None when no quote is found (nothing invented)
    or the "chain" would be implausibly short/long to be a real split."""
    match = _MATN_QUOTE_RE.search(arabic_text)
    if match is None:
        return None
    sanad = arabic_text[: match.start()].strip()
    matn = arabic_text[match.end() :].strip()
    if len(sanad) < 8 or not matn:
        return None
    return sanad


def split_translation_note(english_text: str | None) -> tuple[str | None, str | None]:
    """(translation, note) — `note` is a compiler's own editorial aside
    appended to the translation (see `_COMPILER_NOTE_RE`); `translation` is
    everything before it. Both default to the untouched original text /
    None when no marker is found."""
    if not english_text:
        return None, None
    match = _COMPILER_NOTE_RE.search(english_text)
    if match is None:
        return english_text, None
    translation = english_text[: match.start()].strip() or None
    note = english_text[match.start() :].strip()
    return translation, note

# sunnah.com's grade text spells the same grading several ways (`Da'if`,
# `Da’if`, `Daif`, `Da if`, `Da,if`, `Da`if`; `Maudu’`, `Mawdu'`) and
# occasionally appends an English gloss or a stray comma. Normalised here so
# one grading always reads one way; the grader in parentheses is kept as is.
_GRADE_SPELLINGS = (
    (re.compile(r"[’‘`]"), "'"),
    (re.compile(r"\bDa(?:'|,| )?if\b"), "Da'if"),
    (re.compile(r"\bMa[uw]du'?(?=\W|$)"), "Maudu'"),
    (re.compile(r"\s*\((?:fabricated|weak)\)", re.IGNORECASE), ""),
    (re.compile(r"\s*,\s*(?=\()"), " "),
    (re.compile(r"^(?:Sah|Sahih),\s*Sahih\b"), "Sahih"),
)

# Grade fields whose text is not a grade at all, fixed by hand after
# checking each on sunnah.com. Keyed by the already-normalised text.
_GRADE_FIXES = {
    # Tirmidhi 662: at-Tirmidhi's own verdict sits in the grade field.
    "Abu Eisa (at-Tirmidhi) said: This Hadith is Hasan Sahih. (Darussalam)":
        "Hasan Sahih (Darussalam)",
    # Tirmidhi: Darussalam's "Sahih" with at-Tirmidhi's remark run into it.
    "Sahih. [Abu 'Eisa said:] This Hadith is Hasan Sahih. (Darussalam)":
        "Sahih (Darussalam)",
    # A bare number — a cross-reference, not a grading. No grade is better
    # than a wrong one.
    "1819 (Darussalam)": None,
}


def normalize_grade(grade: str | None) -> str | None:
    if not grade:
        return None
    for pattern, replacement in _GRADE_SPELLINGS:
        grade = pattern.sub(replacement, grade)
    grade = re.sub(r"\s+", " ", grade).strip()
    return _GRADE_FIXES.get(grade, grade) or None


# Must match tool/scrape_sunnah.py's BOOKS list — kept as a separate literal
# rather than imported so this script has no dependency on the scraper
# beyond the JSON files it writes.
BOOKS = [
    {"slug": "bukhari", "name_en": "Sahih al-Bukhari", "name_ar": "صحيح البخاري", "sort_order": 1},
    {"slug": "muslim", "name_en": "Sahih Muslim", "name_ar": "صحيح مسلم", "sort_order": 2},
    {"slug": "abudawud", "name_en": "Sunan Abi Dawud", "name_ar": "سنن أبي داود", "sort_order": 3},
    {"slug": "tirmidhi", "name_en": "Jami` at-Tirmidhi", "name_ar": "جامع الترمذي", "sort_order": 4},
    {"slug": "nasai", "name_en": "Sunan an-Nasa'i", "name_ar": "سنن النسائي", "sort_order": 5},
    {"slug": "ibnmajah", "name_en": "Sunan Ibn Majah", "name_ar": "سنن ابن ماجه", "sort_order": 6},
    {"slug": "malik", "name_en": "Muwatta Malik", "name_ar": "موطأ مالك", "sort_order": 7},
    {"slug": "ahmad", "name_en": "Musnad Ahmad", "name_ar": "مسند أحمد", "sort_order": 8},
    {"slug": "darimi", "name_en": "Sunan ad-Darimi", "name_ar": "سنن الدارمي", "sort_order": 9},
]


def load_json(path: str, default=None):
    if not os.path.exists(path):
        return default
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)


def verify_complete() -> list[str]:
    """Returns every problem found (empty on a clean, complete scrape)."""
    problems = []
    failed = load_json(f"{RAW_DIR}/_failed.json", {})
    for book in BOOKS:
        slug = book["slug"]
        chapters = load_json(f"{RAW_DIR}/{slug}/_chapters.json")
        if chapters is None or any("source_id" not in c for c in chapters):
            problems.append(f"{slug}: chapter list never fetched (or pre-source_id)")
            continue
        for chapter in chapters:
            source_id = chapter["source_id"]
            data = load_json(f"{RAW_DIR}/{slug}/{source_id}.json")
            if not isinstance(data, dict) or data.get("format") != RAW_FORMAT:
                problems.append(f"{slug}/{source_id}: chapter never fetched (or stale format)")
        for number in failed.get(slug, {}):
            problems.append(f"{slug}/{number}: recorded as a failed fetch")
    return problems


def build(allow_incomplete: bool) -> None:
    problems = verify_complete()
    if problems:
        print(f"Scrape is incomplete — {len(problems)} problem(s):")
        for problem in problems[:20]:
            print(f"  {problem}")
        if len(problems) > 20:
            print(f"  ... and {len(problems) - 20} more")
        if not allow_incomplete:
            raise SystemExit(
                "refusing to build on an incomplete scrape. Run "
                "`python tool/scrape_sunnah.py --retry-failed` (and re-run the "
                "full scrape for any book never fetched), or pass "
                "--allow-incomplete to build anyway for local iteration."
            )
        print("--allow-incomplete given: building anyway.\n")

    if os.path.exists(OUT):
        os.remove(OUT)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    db = sqlite3.connect(OUT)
    c = db.cursor()
    c.executescript(
        """
        PRAGMA journal_mode = DELETE;

        CREATE TABLE hadith_books (
            id         INTEGER PRIMARY KEY,
            slug       TEXT NOT NULL UNIQUE,
            name_ar    TEXT NOT NULL,
            name_en    TEXT NOT NULL,
            sort_order INTEGER NOT NULL
        );

        -- A Kitab. `source_id` is its sunnah.com path segment ("1", "35b",
        -- "introduction"); `chapter_number` is its integer (0 for an
        -- introduction, 35 for "35b"), so reading order is `id`, which
        -- follows sunnah.com's own page order.
        CREATE TABLE hadith_chapters (
            id              INTEGER PRIMARY KEY,
            book_id         INTEGER NOT NULL REFERENCES hadith_books(id),
            chapter_number  INTEGER NOT NULL,
            source_id       TEXT NOT NULL,
            title_ar        TEXT,
            title_en        TEXT
        );

        -- A Baab (باب) within a Kitab, exactly as sunnah.com heads it. Only
        -- Bukhari, Muslim, Abu Dawud, Tirmidhi, Nasa'i, Ibn Majah and Malik
        -- Kitab 42 have any; other Kitabs simply have no rows here. Order
        -- is `id` (page order) — `baab_number` is sunnah.com's printed label,
        -- which repeats or is absent for some sub-headings.
        CREATE TABLE hadith_baabs (
            id           INTEGER PRIMARY KEY,
            chapter_id   INTEGER NOT NULL REFERENCES hadith_chapters(id),
            baab_number  TEXT,
            title_ar     TEXT,
            title_en     TEXT,
            intro_ar     TEXT,
            intro_en     TEXT
        );

        -- book_id is denormalized off hadith_chapters.book_id so a
        -- book-level query never has to join through chapters first.
        -- baab_id is NULL in a Kitab with no Baabs, and for the few hadith
        -- sunnah.com places before a Kitab's first Baab heading.
        CREATE TABLE hadith (
            id               INTEGER PRIMARY KEY,
            book_id          INTEGER NOT NULL REFERENCES hadith_books(id),
            chapter_id       INTEGER NOT NULL REFERENCES hadith_chapters(id),
            baab_id          INTEGER REFERENCES hadith_baabs(id),
            hadith_number    INTEGER,
            reference        TEXT NOT NULL,
            in_book_reference TEXT,
            narrator         TEXT,
            arabic_text      TEXT NOT NULL,
            translation_text TEXT,
            grade            TEXT,
            sanad_text       TEXT,
            note             TEXT
        );

        CREATE INDEX idx_chapters_book ON hadith_chapters(book_id, id);
        CREATE INDEX idx_baabs_chapter ON hadith_baabs(chapter_id, id);
        CREATE INDEX idx_hadith_chapter ON hadith(chapter_id, id);
        CREATE INDEX idx_hadith_baab ON hadith(baab_id, id);
        CREATE INDEX idx_hadith_book ON hadith(book_id, id);
        -- Repeated/related narrations (sunnah.com's own lettered variants,
        -- e.g. Sahih Muslim 8a/8b/8c) are looked up by (chapter_id,
        -- hadith_number) at read time rather than stored as a separate
        -- link table — see HadithDatabaseDataSource.getRelatedNarrations.
        -- Scoped to the chapter, not the whole book: hadith_number repeats
        -- across unrelated chapters for some collections (Muwatta Malik
        -- restarts at 1 every chapter; a few Ibn Majah/Tirmidhi numbers
        -- collide by coincidence), so book-wide matching would report
        -- unrelated hadiths as variants of each other.
        CREATE INDEX idx_hadith_number ON hadith(chapter_id, hadith_number);
        """
    )

    book_ids: dict[str, int] = {}
    total_hadiths = 0
    total_baabs = 0
    with_translation = 0
    with_grade = 0
    with_narrator = 0
    with_sanad = 0
    with_note = 0

    for book in BOOKS:
        slug = book["slug"]
        c.execute(
            "INSERT INTO hadith_books (slug, name_ar, name_en, sort_order) "
            "VALUES (?,?,?,?)",
            (slug, book["name_ar"], book["name_en"], book["sort_order"]),
        )
        book_id = c.lastrowid
        book_ids[slug] = book_id

        # Page order — sunnah.com's own Kitab order, introductions first and
        # "35b" right after 35.
        chapters = load_json(f"{RAW_DIR}/{slug}/_chapters.json", [])
        for chapter in chapters:
            number = chapter["chapter_number"]
            # Pre-source_id lists only reach here under --allow-incomplete.
            source_id = chapter.get("source_id") or str(number)
            c.execute(
                "INSERT INTO hadith_chapters (book_id, chapter_number, source_id, "
                "title_ar, title_en) VALUES (?,?,?,?,?)",
                (book_id, number, source_id,
                 chapter.get("title_ar") or None, chapter.get("title_en") or None),
            )
            chapter_id = c.lastrowid

            page = load_json(f"{RAW_DIR}/{slug}/{source_id}.json", None)
            if not isinstance(page, dict) or page.get("format") != RAW_FORMAT:
                continue

            baab_ids: list[int] = []
            for baab in page["baabs"]:
                c.execute(
                    "INSERT INTO hadith_baabs (chapter_id, baab_number, title_ar, "
                    "title_en, intro_ar, intro_en) VALUES (?,?,?,?,?,?)",
                    (chapter_id, baab.get("number"), baab.get("title_ar"),
                     baab.get("title_en"), baab.get("intro_ar"), baab.get("intro_en")),
                )
                baab_ids.append(c.lastrowid)
            total_baabs += len(baab_ids)

            for hadith in page["hadiths"]:
                arabic = hadith.get("arabic_text")
                if not arabic:
                    # A hadith with no Arabic text at all is a parse failure,
                    # not real data — never shipped silently.
                    raise SystemExit(
                        f"{slug}/{source_id}: hadith {hadith.get('hadith_number')} "
                        "has no Arabic text"
                    )
                reference = (
                    hadith.get("reference_label")
                    or f"{book['name_en']} {hadith.get('in_book_reference') or source_id}"
                )
                baab_index = hadith.get("baab_index")
                baab_id = baab_ids[baab_index] if baab_index is not None else None
                grade = normalize_grade(hadith.get("grade"))
                sanad_text = split_sanad_matn(arabic)
                translation_text, note = split_translation_note(
                    hadith.get("english_text")
                )
                c.execute(
                    "INSERT INTO hadith (book_id, chapter_id, baab_id, hadith_number, "
                    "reference, in_book_reference, narrator, arabic_text, "
                    "translation_text, grade, sanad_text, note) "
                    "VALUES (?,?,?,?,?,?,?,?,?,?,?,?)",
                    (
                        book_id,
                        chapter_id,
                        baab_id,
                        hadith.get("hadith_number"),
                        reference,
                        hadith.get("in_book_reference"),
                        hadith.get("narrator"),
                        arabic,
                        translation_text,
                        grade,
                        sanad_text,
                        note,
                    ),
                )
                total_hadiths += 1
                if translation_text:
                    with_translation += 1
                if grade:
                    with_grade += 1
                if hadith.get("narrator"):
                    with_narrator += 1
                if sanad_text:
                    with_sanad += 1
                if note:
                    with_note += 1

    db.commit()
    # Stable hadith keys + normalized gradings — the same step
    # `tool/migrate_hadith_db.py` applies to an already-shipped database.
    key_stats = hadith_keys.apply(db)
    print(f"hadith_key: {key_stats['keys']}, hadith_grades: {key_stats['grades']}")
    # sunnah.com's own schema and published data — the same step
    # `tool/migrate_hadith_db.py` applies to an already-shipped database.
    sunnah_schema.apply(db)
    sunnah_problems = sunnah_schema.validate(db)
    if sunnah_problems:
        raise SystemExit("sunnah_* tables inconsistent: " + "; ".join(sunnah_problems))

    # ---- verification ----
    print("Books:")
    for row in c.execute(
        "SELECT b.slug, "
        "(SELECT COUNT(*) FROM hadith_chapters c WHERE c.book_id = b.id), "
        "(SELECT COUNT(*) FROM hadith_baabs bb JOIN hadith_chapters c "
        "  ON c.id = bb.chapter_id WHERE c.book_id = b.id), "
        "(SELECT COUNT(*) FROM hadith h WHERE h.book_id = b.id) "
        "FROM hadith_books b ORDER BY b.sort_order"
    ).fetchall():
        print(f"  {row[0]:<10} {row[1]:>4} chapters, {row[2]:>5} baabs, {row[3]:>6} hadiths")

    print(f"\nTotal hadiths: {total_hadiths}  (baabs: {total_baabs})")
    print(f"  with English translation: {with_translation} ({with_translation / max(total_hadiths, 1):.0%})")
    print(f"  with narrator:            {with_narrator} ({with_narrator / max(total_hadiths, 1):.0%})")
    print(f"  with grading:             {with_grade} ({with_grade / max(total_hadiths, 1):.0%})")
    print(f"  with sanad (chain) text:  {with_sanad} ({with_sanad / max(total_hadiths, 1):.0%})")
    print(f"  with compiler's note:     {with_note} ({with_note / max(total_hadiths, 1):.0%})")

    orphan_chapters = c.execute(
        "SELECT COUNT(*) FROM hadith_chapters c "
        "LEFT JOIN hadith_books b ON b.id = c.book_id WHERE b.id IS NULL"
    ).fetchone()[0]
    orphan_hadiths = c.execute(
        "SELECT COUNT(*) FROM hadith h "
        "LEFT JOIN hadith_chapters c ON c.id = h.chapter_id WHERE c.id IS NULL"
    ).fetchone()[0]
    # A hadith's Baab must sit in that hadith's own Kitab.
    orphan_hadiths += c.execute(
        "SELECT COUNT(*) FROM hadith h LEFT JOIN hadith_baabs bb ON bb.id = h.baab_id "
        "WHERE h.baab_id IS NOT NULL AND (bb.id IS NULL OR bb.chapter_id != h.chapter_id)"
    ).fetchone()[0]
    print(f"\nreferential integrity: {orphan_chapters} orphan chapters, "
          f"{orphan_hadiths} orphan hadiths (0/0 == sound)")
    if orphan_chapters or orphan_hadiths:
        raise SystemExit("referential integrity check failed")

    db.close()
    print(f"\nwrote {OUT} ({os.path.getsize(OUT) / 1024 / 1024:.1f} MB)")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--allow-incomplete", action="store_true",
        help="build even if the scrape is missing chapters — for local iteration only",
    )
    args = parser.parse_args()
    build(allow_incomplete=args.allow_incomplete)


if __name__ == "__main__":
    try:
        main()
    except SystemExit:
        raise
    except Exception as error:  # noqa: BLE001 - top-level guard
        print(f"\nBuild failed: {error}", file=sys.stderr)
        sys.exit(1)
