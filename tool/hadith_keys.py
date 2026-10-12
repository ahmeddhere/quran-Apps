"""Stable hadith keys and normalized gradings for `assets/hadith.db`.

Shared by `tool/build_hadith_db.py` (a fresh build) and
`tool/migrate_hadith_db.py` (upgrading the shipped database in place), so
both produce byte-identical keys and grade rows.

## hadith_key

`hadith.id` is insertion order — any rebuild that adds or drops one row
renumbers everything after it, and the user's notes, tags and sessions (which
store that id) would silently land on a different hadith. `hadith_key` is the
identity that doesn't move: sunnah.com's own permalink for the hadith,

    bukhari:402b        <- https://sunnah.com/bukhari:402b
    muslim:884b,c
    malik:book16,hadith525

i.e. `<book slug>:<reference minus the book name>`, lowercased with spaces
removed. The handful of references sunnah.com prints for two different hadith
(73 groups, mostly Jami` at-Tirmidhi) are told apart by sunnah.com's own
in-book reference (`tirmidhi:1322@book15,hadith1`), and the 11 groups that
share even that by their order on the page (`…#2`).

## hadith_grades

One row per (hadith, grader): the verdict and grader split out of the stored
`hadith.grade` text ("Sahih (Al-Albani)"), the untouched original kept in
`raw`, and where it came from in `source`. Nothing is inferred: a hadith with
no stored grade gets no row.
"""

from __future__ import annotations

import re
import sqlite3
from collections import Counter

GRADE_SOURCE = "sunnah.com"

# Bump when a rebuild changes which row any existing hadith.id names.
ID_EPOCH = 1


def _compact(text: str) -> str:
    return re.sub(r"\s+", "", text).lower()


def base_key(slug: str, book_name_en: str, reference: str) -> str:
    tail = reference[len(book_name_en):] if reference.startswith(book_name_en) else reference
    return f"{slug}:{_compact(tail)}"


def assign_keys(rows: list[tuple[int, str, str, str, str | None]]) -> dict[int, str]:
    """rows: (id, slug, book_name_en, reference, in_book_reference), in id
    order. Returns {id: hadith_key}, every key unique."""
    bases = {row[0]: base_key(row[1], row[2], row[3]) for row in rows}
    base_counts = Counter(bases.values())

    keys: dict[int, str] = {}
    for hadith_id, _slug, _name, _ref, in_book in rows:
        key = bases[hadith_id]
        if base_counts[key] > 1:
            key = f"{key}@{_compact(in_book or '')}"
        keys[hadith_id] = key

    key_counts = Counter(keys.values())
    seen: Counter = Counter()
    for hadith_id, *_ in rows:
        key = keys[hadith_id]
        if key_counts[key] > 1:
            seen[key] += 1
            keys[hadith_id] = f"{key}#{seen[key]}"
    assert len(set(keys.values())) == len(keys), "hadith_key not unique"
    return keys


_GRADER_RE = re.compile(r"\(([^()]+)\)\s*$")


def parse_grade(stored: str) -> tuple[str, str | None, str | None]:
    """(verdict, grader, detail) from a stored grade such as "Sahih
    (Al-Albani)".

    Only strips what the source text itself repeats or leaves dangling — a
    grader suffix printed twice ("Sahih (Darussalam) (Darussalam)"), an empty
    "[]", a stray closing "]" — never rewords the verdict. Whatever the
    grader wrote after an inner "(Grader)" — Darussalam's own remarks on
    Musnad Ahmad, e.g. "[Bukhari 3615 and Muslim 2009]" or "because it is
    interrupted" — is kept verbatim as [detail]."""
    text = stored.strip()
    match = _GRADER_RE.search(text)
    if match is None:
        return text, None, None
    grader = match.group(1).strip()
    verdict = text[: match.start()].strip()
    suffix = f"({grader})"
    while True:
        cleaned = verdict
        if cleaned.endswith(suffix):
            cleaned = cleaned[: -len(suffix)].strip()
        cleaned = re.sub(r"\[\s*\]\s*$", "", cleaned).strip()
        if cleaned.endswith("]") and "[" not in cleaned:
            cleaned = cleaned[:-1].strip()
        if cleaned == verdict:
            break
        verdict = cleaned
    detail = None
    inner = verdict.find(suffix)
    if inner > 0:
        detail = verdict[inner + len(suffix):].strip() or None
        verdict = verdict[:inner].strip()
        if detail is not None and re.fullmatch(r"[\[\]\s]*", detail):
            detail = None
    return verdict or text, grader, detail


def apply(conn: sqlite3.Connection) -> dict[str, int]:
    """Adds `hadith.hadith_key` and the `hadith_grades` table to [conn] —
    idempotent. Never touches an existing column's values."""
    c = conn.cursor()
    columns = {row[1] for row in c.execute("PRAGMA table_info(hadith)")}
    if "hadith_key" not in columns:
        c.execute("ALTER TABLE hadith ADD COLUMN hadith_key TEXT")

    rows = c.execute(
        "SELECT h.id, b.slug, b.name_en, h.reference, h.in_book_reference "
        "FROM hadith h JOIN hadith_books b ON b.id = h.book_id ORDER BY h.id"
    ).fetchall()
    keys = assign_keys(rows)
    # A key, once assigned, never changes — user data is saved against it.
    # Only rows without one get the computed key; a later correction to a
    # row's reference (Sahih al-Bukhari 5709-5712, once stored as "Book 76,
    # Hadith 29") must not move its key.
    existing = dict(c.execute("SELECT id, hadith_key FROM hadith WHERE hadith_key IS NOT NULL"))
    taken = set(existing.values())
    new_keys = {}
    for hadith_id, key in keys.items():
        if hadith_id in existing:
            continue
        assert key not in taken, f"computed key {key} already belongs to another row"
        new_keys[hadith_id] = key
        taken.add(key)
    keys = {**keys, **existing}
    c.executemany(
        "UPDATE hadith SET hadith_key = ? WHERE id = ?",
        [(key, hadith_id) for hadith_id, key in new_keys.items()],
    )
    c.execute("CREATE UNIQUE INDEX IF NOT EXISTS idx_hadith_key ON hadith(hadith_key)")

    c.execute("DROP TABLE IF EXISTS hadith_grades")
    c.execute(
        """
        CREATE TABLE hadith_grades (
            id         INTEGER PRIMARY KEY,
            hadith_id  INTEGER NOT NULL REFERENCES hadith(id),
            hadith_key TEXT NOT NULL,
            grader     TEXT,
            grade      TEXT NOT NULL,
            detail     TEXT,
            source     TEXT NOT NULL,
            raw        TEXT NOT NULL
        )
        """
    )
    graded = c.execute(
        "SELECT id, hadith_key, grade FROM hadith WHERE grade IS NOT NULL AND trim(grade) != '' ORDER BY id"
    ).fetchall()
    grade_rows = []
    for hadith_id, key, stored in graded:
        verdict, grader, detail = parse_grade(stored)
        grade_rows.append((hadith_id, key, grader, verdict, detail, GRADE_SOURCE, stored))
    c.executemany(
        "INSERT INTO hadith_grades "
        "(hadith_id, hadith_key, grader, grade, detail, source, raw) "
        "VALUES (?,?,?,?,?,?,?)",
        grade_rows,
    )
    c.execute("CREATE INDEX IF NOT EXISTS idx_hadith_grades_hadith ON hadith_grades(hadith_id)")

    # Which numbering `hadith.id` is in. User data saved before hadith_key
    # existed only knows an id, and that id is only meaningful in the
    # numbering it was saved under: epoch 1 is the numbering every
    # pre-hadith_key release shipped. A rebuild that renumbers rows must bump
    # this, and the app then stops trusting bare ids (see
    # HadithUserDataReconciler) rather than mapping them to wrong hadith.
    c.execute("CREATE TABLE IF NOT EXISTS hadith_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)")
    c.execute(
        "INSERT OR IGNORE INTO hadith_meta (key, value) VALUES ('id_epoch', ?)",
        (str(ID_EPOCH),),
    )
    conn.commit()
    return {"keys": len(keys), "grades": len(grade_rows)}
