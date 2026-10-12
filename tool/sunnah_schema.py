"""sunnah.com's own database schema, mirrored into `assets/hadith.db`.

Shared by `tool/build_hadith_db.py` (a fresh build) and
`tool/migrate_hadith_db.py` (upgrading the shipped database in place), like
`tool/hadith_keys.py`.

## What is imported

sunnah.com publishes its schema — with sample data — in its open-source
repositories, saved verbatim under `tool/sunnah_dump/` (see SOURCE.md there
for commits and checksums). Every table in those dumps is mirrored here as
`sunnah_<table>`, under sunnah.com's own column names, so a fuller dump (or
the API, which serves the same tables) loads into the same shape:

    Collections         -> sunnah_collections
    BookData            -> sunnah_book_data     (= our hadith_chapters, Kitab)
    ChapterData         -> sunnah_chapter_data  (= our hadith_baabs, Baab)
    HadithTable         -> sunnah_hadith
    ArabicHadithTable   -> sunnah_arabic_hadith
    EnglishHadithTable  -> sunnah_english_hadith
    matchtable          -> sunnah_match

Three more tables exist only in sunnah.com's website code, never in a dump:
`Narrators`, `narrator_ahadith` (narrator <-> hadith, i.e. the isnad) and
`clusters` (the same report across collections, keyed by its taraf). They —
and the per-hadith grades, references and Qur'an citations the original
scrape dropped — are filled by `tool/sunnah_web.py` from the sunnah.com pages
`tool/scrape_sunnah_meta.py` cached under `tool/sunnah_raw/`.

## Linking to our rows

Each mirror row carries link columns (`hadith_id`/`hadith_key`, `chapter_id`,
`baab_id`, `book_id`) that point at our existing rows. A link is only written
when the source number lands on exactly one of our rows *and* the text agrees
(see `_text_agrees`); otherwise the link stays NULL and the row is kept
unlinked rather than attached to a different hadith. No existing table, row or
value is changed.

`sunnah_import_sources` records, per mirror table, where its rows came from and
how many were imported and linked.
"""

from __future__ import annotations

import os
import re
import sqlite3
from html import unescape

# Bump when the bundled database's table layout changes. 1 = hadith,
# hadith_grades and hadith_meta as `tool/hadith_keys.py` builds them; 2 adds
# the sunnah_* mirror tables.
SCHEMA_VERSION = 2

DUMP_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "sunnah_dump")

# The commits the files under tool/sunnah_dump were taken from.
COMMITS = {
    "website": "44ebc40373890c62002195c407be6e8d588f4f27",
    "api": "e650dc5acff2e57e0bea45d3bce9ab1cdc57b12f",
}
REPOS = {"website": "sunnah-com/website", "api": "sunnah-com/api"}

# ---------------------------------------------------------------------------
# mysqldump reader
# ---------------------------------------------------------------------------

_ESCAPES = {"0": "\0", "n": "\n", "r": "\r", "t": "\t", "Z": "\x1a", "b": "\b"}


def _rows(text: str, i: int):
    """The `(v, ...), (v, ...);` value list starting at text[i]."""
    while True:
        while text[i] in " \n\r\t,":
            i += 1
        if text[i] == ";":
            return
        assert text[i] == "(", text[i : i + 40]
        i += 1
        row = []
        while True:
            while text[i] in " \n\r\t":
                i += 1
            if text[i] == "'":
                i += 1
                buf = []
                while True:
                    ch = text[i]
                    if ch == "\\":
                        buf.append(_ESCAPES.get(text[i + 1], text[i + 1]))
                        i += 2
                    elif ch == "'" and text[i + 1] == "'":
                        buf.append("'")
                        i += 2
                    elif ch == "'":
                        i += 1
                        break
                    else:
                        buf.append(ch)
                        i += 1
                row.append("".join(buf))
            else:
                j = i
                while text[j] not in ",)":
                    j += 1
                token = text[i:j].strip()
                i = j
                row.append(None if token.upper() == "NULL" else token)
            while text[i] in " \n\r\t":
                i += 1
            if text[i] == ",":
                i += 1
                continue
            assert text[i] == ")"
            i += 1
            break
        yield row


def read_dump(path: str) -> dict[str, dict]:
    """{table: {"columns": [(name, mysql_type)], "rows": [[...]]}} — every
    value as the dump's own text (or None for NULL)."""
    with open(path, encoding="utf-8") as f:
        text = f.read()
    tables: dict[str, dict] = {}
    for m in re.finditer(r"CREATE TABLE `(\w+)` \((.*?)\n\)", text, re.S):
        columns = re.findall(r"^\s*`(\w+)`\s+(\w+)", m.group(2), re.M)
        tables[m.group(1)] = {"columns": columns, "rows": []}
    for m in re.finditer(r"INSERT INTO `(\w+)`(?: \(([^)]*)\))? VALUES\s*", text):
        table = tables[m.group(1)]
        if m.group(2):
            named = [c.strip(" `") for c in m.group(2).split(",")]
            assert named == [c for c, _ in table["columns"]], m.group(1)
        table["rows"].extend(_rows(text, m.end()))
    for name, table in tables.items():
        for row in table["rows"]:
            assert len(row) == len(table["columns"]), name
    return tables


def _sqlite_type(mysql_type: str) -> str:
    mysql_type = mysql_type.lower()
    if mysql_type in ("int", "tinyint", "smallint", "bigint"):
        return "INTEGER"
    if mysql_type in ("decimal", "float", "double"):
        return "REAL"
    return "TEXT"


def _convert(value, sqlite_type: str):
    """A dump value as stored here. MySQL's NOT NULL columns hold '' (or a
    0 default) for "no value"; '' becomes NULL, numbers become numbers."""
    if value is None or value == "":
        return None
    if sqlite_type == "INTEGER":
        return int(value)
    if sqlite_type == "REAL":
        return float(value)
    return value


# ---------------------------------------------------------------------------
# Matching
# ---------------------------------------------------------------------------

_TAG_RE = re.compile(r"<[^>]+>")
_ARABIC_MARKS_RE = re.compile("[ؐ-ًؚ-ٰٟۖ-ۭـ]")
_NON_LETTER_RE = re.compile("[^ء-ي]+")


def _arabic_words(text: str | None) -> list[str]:
    text = unescape(_TAG_RE.sub(" ", text or ""))
    text = _ARABIC_MARKS_RE.sub("", text)
    return _NON_LETTER_RE.sub(" ", text).split()


def _text_agrees(a: str | None, b: str | None) -> str | None:
    """How [a] and [b] are confirmed to be the same Arabic text, or None.

    'text': at least 60% of their words in common. 'chain': the first 12
    words — the opening of the isnad — identical, for the hadith whose text
    one side holds only part of (the bundled Bukhari text is truncated for
    some hadith; see RAW_FORMAT in tool/scrape_sunnah.py). 'contained': the
    shorter side, at least 12 words, appears word for word inside the
    longer — the truncated text kept a later span of the hadith than its
    opening (sunnah.com puts the compiler's ta'liq before the chain)."""
    wa, wb = _arabic_words(a), _arabic_words(b)
    if not wa or not wb:
        return None
    sa, sb = set(wa), set(wb)
    if len(sa & sb) / len(sa | sb) >= 0.6:
        return "text"
    if len(wa) >= 12 and len(wb) >= 12 and wa[:12] == wb[:12]:
        return "chain"
    short, long_ = (wa, wb) if len(wa) <= len(wb) else (wb, wa)
    if len(short) >= 12 and f" {' '.join(short)} " in f" {' '.join(long_)} ":
        return "contained"
    return None


def _compact(text: str) -> str:
    return re.sub(r"\s+", "", text).lower()


class _HadithIndex:
    def __init__(self, conn: sqlite3.Connection):
        self.rows: dict[str, tuple[int, str]] = {}
        for hadith_id, key, arabic in conn.execute(
            "SELECT id, hadith_key, arabic_text FROM hadith"
        ):
            self.rows[key] = (hadith_id, arabic)

    def link(self, collection: str, number, arabic: str | None):
        """(hadith_id, hadith_key, method) for a source row, or Nones. The
        key is sunnah.com's permalink `<collection>:<number>` — exactly how
        tool/hadith_keys.py builds ours — plus the `@…`/`#n` forms it uses to
        tell apart hadith sharing one printed number."""
        if not collection or number in (None, ""):
            return None, None, None
        base = f"{collection}:{_compact(str(number))}"
        candidates = [
            key for key in self.rows
            if key == base or key.startswith(base + "@") or key.startswith(base + "#")
        ] if base not in self.rows else [base]
        verified = []
        for key in candidates:
            method = _text_agrees(arabic, self.rows[key][1])
            if method:
                verified.append((key, method))
        if len(verified) != 1:
            return None, None, None
        key, method = verified[0]
        return self.rows[key][0], key, f"number+{method}"


# ---------------------------------------------------------------------------
# Tables
# ---------------------------------------------------------------------------

def _dump(origin: str, filename: str) -> dict:
    return read_dump(os.path.join(DUMP_DIR, origin, filename))


# (our table, source table, primary key, link columns)
_MIRRORS = [
    ("sunnah_collections", "Collections", "collectionID",
     [("book_id", "INTEGER REFERENCES hadith_books(id)")]),
    ("sunnah_book_data", "BookData", "collection, ourBookID",
     [("chapter_id", "INTEGER REFERENCES hadith_chapters(id)")]),
    ("sunnah_chapter_data", "ChapterData", "collection, arabicBookID, babID",
     [("baab_id", "INTEGER REFERENCES hadith_baabs(id)")]),
    ("sunnah_hadith", "HadithTable", "arabicURN", None),
    ("sunnah_arabic_hadith", "ArabicHadithTable", "arabicURN", None),
    ("sunnah_english_hadith", "EnglishHadithTable", "englishURN", None),
    ("sunnah_match", "matchtable", "arabicURN", None),
]
_HADITH_LINK = [
    ("hadith_id", "INTEGER REFERENCES hadith(id)"),
    ("hadith_key", "TEXT"),
    ("link_method", "TEXT"),
]


def _load_sources() -> dict[str, dict]:
    """Each source table's rows, from the newest file that has it. Where the
    same table is in both repositories, the website's (the schema the site
    runs on) is used and the API copy is checked against it."""
    website = {}
    for filename in ("00-samplegitdb.sql", "01-hadithTable.sql", "02-collections.sql", "03-bookdata.sql"):
        for name, table in _dump("website", filename).items():
            table["origin"] = f"website/{filename}"
            website[name] = table
    api = _dump("api", "00-samplegitdb.sql")
    for table in api.values():
        table["origin"] = "api/00-samplegitdb.sql"
    return {"website": website, "api": api}


def _row_dicts(table: dict) -> list[dict]:
    names = [c for c, _ in table["columns"]]
    types = {c: _sqlite_type(t) for c, t in table["columns"]}
    return [{c: _convert(v, types[c]) for c, v in zip(names, row)} for row in table["rows"]]


def _create(c: sqlite3.Cursor, name: str, columns: list[tuple[str, str]], primary_key: str | None):
    body = ",\n    ".join(f'"{col}" {typ}' for col, typ in columns)
    if primary_key:
        body += f",\n    PRIMARY KEY ({primary_key})"
    c.execute(f"DROP TABLE IF EXISTS {name}")
    c.execute(f"CREATE TABLE {name} (\n    {body}\n)")


def _insert(c: sqlite3.Cursor, name: str, rows: list[dict]):
    if not rows:
        return
    cols = list(rows[0])
    quoted = ", ".join('"' + col + '"' for col in cols)
    c.executemany(
        f"INSERT INTO {name} ({quoted}) VALUES ({', '.join('?' for _ in cols)})",
        [tuple(r[col] for col in cols) for r in rows],
    )


def apply(conn: sqlite3.Connection) -> dict[str, dict]:
    """Creates (or recreates) every sunnah_* table and fills it from
    tool/sunnah_dump — idempotent, and never touches another table's rows
    beyond adding `schema_version` to hadith_meta. Returns per-table stats."""
    c = conn.cursor()
    sources = _load_sources()
    website, api = sources["website"], sources["api"]
    index = _HadithIndex(conn)
    books = {slug: book_id for book_id, slug in c.execute("SELECT id, slug FROM hadith_books")}
    chapters = {
        (slug, source_id): (chapter_id, title_ar)
        for chapter_id, slug, source_id, title_ar in c.execute(
            "SELECT ch.id, b.slug, ch.source_id, ch.title_ar FROM hadith_chapters ch "
            "JOIN hadith_books b ON b.id = ch.book_id"
        )
    }
    baabs: dict[int, list[tuple[int, str, str]]] = {}
    for baab_id, chapter_id, number, title_ar in c.execute(
        "SELECT id, chapter_id, baab_number, title_ar FROM hadith_baabs ORDER BY id"
    ):
        baabs.setdefault(chapter_id, []).append((baab_id, number, title_ar))

    stats: dict[str, dict] = {}

    def record(table, source_table, origin, source_rows, rows, linked, note):
        stats[table] = {
            "source_table": source_table, "origin": origin, "source_rows": source_rows,
            "imported": len(rows), "linked": linked, "note": note,
        }

    for table, source_name, primary_key, links in _MIRRORS:
        source = website[source_name]
        columns = [(col, _sqlite_type(typ)) for col, typ in source["columns"]]
        rows = _row_dicts(source)
        note = []
        api_rows = _row_dicts(api[source_name]) if source_name in api else []
        source_rows = len(rows)

        if source_name == "Collections":
            # The API dump is an older copy: a collection the website dump
            # lacks is added (its includes* flags are the website's has*
            # columns under older names, so they map onto those), unless it
            # reuses a website collectionID — e.g. "riyadussaliheen", the old
            # spelling of "riyadussalihin".
            by_id = {r["collectionID"]: r for r in rows}
            names = {r["name"] for r in rows}
            renamed = {"includesVolumes": "hasvolumes", "includesBooks": "hasbooks",
                       "includesChapters": "haschapters"}
            for r in api_rows:
                if r["name"] in names:
                    continue
                if r["collectionID"] in by_id:
                    if r["name"] != by_id[r["collectionID"]]["name"]:
                        note.append(f"api '{r['name']}' skipped: collectionID {r['collectionID']} "
                                    f"is '{by_id[r['collectionID']]['name']}' in the website dump")
                    continue
                added = {col: None for col, _ in columns}
                for col, value in r.items():
                    if col in renamed:
                        added[renamed[col]] = {1: "yes", 0: "no"}.get(value, value)
                    elif col in added:
                        added[col] = value
                rows.append(added)
                by_id[r["collectionID"]] = added
                note.append(f"'{r['name']}' from api dump")
            source_rows += len(api_rows)
        elif api_rows:
            # Same table in both repositories: the website copy is the later
            # edit (BookData: last_updated 2020 vs 2013, intros filled in,
            # totals corrected), so its row is used where both have one; a
            # row only the API copy has is added.
            key_cols = [k.strip() for k in primary_key.split(",")]
            web_by_key = {tuple(r[k] for k in key_cols): r for r in rows}
            differing = []
            for r in api_rows:
                w = web_by_key.get(tuple(r[k] for k in key_cols))
                if w is None:
                    rows.append({col: r.get(col) for col, _ in columns})
                    note.append(f"row {tuple(r[k] for k in key_cols)} from api dump")
                elif any(w[col] != r[col] for col in r if col in w):
                    differing.append(str(r[key_cols[-1]]))
            source_rows += len(api_rows)
            if differing:
                note.append(f"api dump differs on {len(differing)} rows "
                            f"({', '.join(differing)}); website version kept")
            else:
                note.append(f"api dump identical on shared columns ({len(api_rows)} rows)")

        linked = 0
        if source_name == "Collections":
            for r in rows:
                r["book_id"] = books.get(r["name"])
                linked += r["book_id"] is not None
        elif source_name == "BookData":
            for r in rows:
                r["chapter_id"] = None
                hit = chapters.get((r["collection"], str(r["ourBookID"])))
                if hit and _text_agrees(r["arabicBookName"], hit[1]):
                    r["chapter_id"] = hit[0]
                    linked += 1
        elif source_name == "ChapterData":
            for r in rows:
                r["baab_id"] = None
                if r["arabicBookID"] is None or float(r["arabicBookID"]) != int(r["arabicBookID"]):
                    continue
                chapter = chapters.get((r["collection"], str(int(r["arabicBookID"]))))
                if chapter is None:
                    continue
                matches = [
                    b for b in baabs.get(chapter[0], [])
                    if b[1] == (r["arabicBabNumber"] or "").strip()
                    and _text_agrees(r["arabicBabName"], b[2])
                ]
                if len(matches) == 1:
                    r["baab_id"] = matches[0][0]
                    linked += 1
        elif source_name in ("HadithTable", "ArabicHadithTable"):
            text_col = "arabicText" if source_name == "HadithTable" else "hadithText"
            for r in rows:
                r["hadith_id"], r["hadith_key"], r["link_method"] = index.link(
                    r["collection"], r["hadithNumber"], r[text_col]
                )
            linked = _keep_unique_links(rows)

        if links is None:
            links = _HADITH_LINK
        _create(c, table, columns + list(links), primary_key)
        for r in rows:
            for col, _ in links:
                r.setdefault(col, None)
        _insert(c, table, rows)
        stats_note = "; ".join(note) or None
        record(table, source_name, source["origin"], source_rows, rows, linked, stats_note)

    # English rows and matchtable rows carry no hadith number of ours (the
    # English hadithNumber is the old USC-MSA translation numbering): they
    # link through the Arabic row they are paired with.
    for table, urn_col in (("sunnah_english_hadith", "matchingArabicURN"), ("sunnah_match", "arabicURN")):
        c.execute(
            f"UPDATE {table} SET (hadith_id, hadith_key, link_method) = ("
            f"  SELECT a.hadith_id, a.hadith_key, 'arabicURN' FROM sunnah_arabic_hadith a"
            f"  WHERE a.arabicURN = {table}.{urn_col} AND a.hadith_key IS NOT NULL)"
        )
        stats[table]["linked"] = c.execute(
            f"SELECT count(*) FROM {table} WHERE hadith_key IS NOT NULL"
        ).fetchone()[0]

    # Narrators, chains, clusters and per-hadith page metadata: in no dump,
    # parsed from the sunnah.com pages cached under tool/sunnah_raw (empty
    # tables when that cache is absent).
    import sunnah_web  # noqa: PLC0415 - imports this module back

    source_names = {"sunnah_narrators": "Narrators", "sunnah_narrator_ahadith": "narrator_ahadith",
                    "sunnah_clusters": "clusters"}
    for table, s in sunnah_web.apply(conn).items():
        stats[table] = {
            "source_table": source_names.get(table, "(website pages)"),
            "origin": "tool/sunnah_raw (sunnah.com pages)",
            "source_rows": s["imported"], "imported": s["imported"], "linked": s["linked"],
            "note": s["note"],
        }

    c.execute("CREATE INDEX IF NOT EXISTS idx_sunnah_hadith_key ON sunnah_hadith(hadith_key)")
    c.execute("CREATE INDEX IF NOT EXISTS idx_sunnah_arabic_key ON sunnah_arabic_hadith(hadith_key)")
    c.execute("CREATE INDEX IF NOT EXISTS idx_sunnah_english_key ON sunnah_english_hadith(hadith_key)")

    c.execute("DROP TABLE IF EXISTS sunnah_import_sources")
    c.execute(
        """
        CREATE TABLE sunnah_import_sources (
            table_name   TEXT PRIMARY KEY,
            source_table TEXT NOT NULL,
            repository   TEXT,
            git_commit   TEXT,
            source_file  TEXT NOT NULL,
            source_rows  INTEGER NOT NULL,
            imported     INTEGER NOT NULL,
            linked       INTEGER NOT NULL,
            note         TEXT
        )
        """
    )
    for table, s in stats.items():
        origin = s["origin"].split("/")[0]
        c.execute(
            "INSERT INTO sunnah_import_sources VALUES (?,?,?,?,?,?,?,?,?)",
            (table, s["source_table"], REPOS.get(origin), COMMITS.get(origin), s["origin"],
             s["source_rows"], s["imported"], s["linked"], s["note"]),
        )

    c.execute("CREATE TABLE IF NOT EXISTS hadith_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)")
    c.execute(
        "INSERT INTO hadith_meta (key, value) VALUES ('schema_version', ?) "
        "ON CONFLICT(key) DO UPDATE SET value = excluded.value",
        (str(SCHEMA_VERSION),),
    )
    conn.commit()
    return stats


def _keep_unique_links(rows: list[dict]) -> int:
    """At most one source row per hadith_key: when two claim the same hadith
    (sunnah.com sometimes prints one number on two narrations), neither is
    trusted over the other unless exactly one matched on its text."""
    by_key: dict[str, list[dict]] = {}
    for r in rows:
        if r["hadith_key"]:
            by_key.setdefault(r["hadith_key"], []).append(r)
    for claims in by_key.values():
        if len(claims) == 1:
            continue
        on_text = [r for r in claims if r["link_method"] == "number+text"]
        keep = on_text[0] if len(on_text) == 1 else None
        for r in claims:
            if r is not keep:
                r["hadith_id"] = r["hadith_key"] = r["link_method"] = None
    return sum(1 for r in rows if r["hadith_key"])


def validate(conn: sqlite3.Connection) -> list[str]:
    """Every problem with the sunnah_* tables (empty when sound)."""
    problems = []
    q = lambda sql: conn.execute(sql).fetchone()[0]  # noqa: E731
    for table, imported, linked in conn.execute(
        "SELECT table_name, imported, linked FROM sunnah_import_sources"
    ).fetchall():
        if q(f"SELECT count(*) FROM {table}") != imported:
            problems.append(f"{table}: row count != recorded import count")
        has_key = any(r[1] == "hadith_key" for r in conn.execute(f"PRAGMA table_info({table})"))
        if has_key:
            if q(f"SELECT count(*) FROM {table} WHERE hadith_key IS NOT NULL") != linked:
                problems.append(f"{table}: linked count mismatch")
            if q(f"SELECT count(*) FROM {table} t LEFT JOIN hadith h ON h.id = t.hadith_id "
                 f"WHERE t.hadith_key IS NOT NULL AND (h.id IS NULL OR h.hadith_key != t.hadith_key)"):
                problems.append(f"{table}: hadith_id/hadith_key not pointing at the same hadith")
            if q(f"SELECT count(*) FROM {table} WHERE (hadith_id IS NULL) != (hadith_key IS NULL)"):
                problems.append(f"{table}: half-written link")
            if table not in _MANY_ROWS_PER_HADITH and q(
                f"SELECT count(*) - count(DISTINCT hadith_key) FROM {table} WHERE hadith_key IS NOT NULL"
            ):
                problems.append(f"{table}: one hadith linked from two rows")
    checks = {
        "sunnah_collections: a collection name listed twice":
            "SELECT count(*) - count(DISTINCT name) FROM sunnah_collections",
        "sunnah_collections.book_id names another book":
            "SELECT count(*) FROM sunnah_collections s JOIN hadith_books b ON b.id = s.book_id "
            "WHERE b.slug != s.name",
        "sunnah_book_data.chapter_id outside its collection":
            "SELECT count(*) FROM sunnah_book_data s JOIN hadith_chapters ch ON ch.id = s.chapter_id "
            "JOIN hadith_books b ON b.id = ch.book_id WHERE b.slug != s.collection "
            "OR ch.source_id != CAST(s.ourBookID AS TEXT)",
        "sunnah_chapter_data.baab_id outside its Kitab":
            "SELECT count(*) FROM sunnah_chapter_data s JOIN hadith_baabs bb ON bb.id = s.baab_id "
            "JOIN hadith_chapters ch ON ch.id = bb.chapter_id JOIN hadith_books b ON b.id = ch.book_id "
            "WHERE b.slug != s.collection OR ch.source_id != CAST(CAST(s.arabicBookID AS INTEGER) AS TEXT) "
            "OR bb.baab_number != s.arabicBabNumber",
        "sunnah_chapter_data: one Baab linked twice":
            "SELECT count(baab_id) - count(DISTINCT baab_id) FROM sunnah_chapter_data",
        "sunnah_hadith link disagrees with sunnah_arabic_hadith":
            "SELECT count(*) FROM sunnah_hadith h JOIN sunnah_arabic_hadith a ON a.arabicURN = h.arabicURN "
            "WHERE h.hadith_key IS NOT a.hadith_key AND h.hadith_key IS NOT NULL AND a.hadith_key IS NOT NULL",
        "matchtable pairing disagrees with the Arabic/English tables":
            "SELECT count(*) FROM sunnah_match m JOIN sunnah_arabic_hadith a ON a.arabicURN = m.arabicURN "
            "WHERE a.matchingEnglishURN != m.englishURN",
        "English/Arabic URNs not paired both ways":
            "SELECT count(*) FROM sunnah_english_hadith e JOIN sunnah_arabic_hadith a "
            "ON a.arabicURN = e.matchingArabicURN WHERE a.matchingEnglishURN != e.englishURN",
        "a linked hadith whose collection is not its book":
            "SELECT count(*) FROM sunnah_arabic_hadith s JOIN hadith h ON h.id = s.hadith_id "
            "JOIN hadith_books b ON b.id = h.book_id WHERE b.slug != s.collection",
    }
    for label, sql in checks.items():
        if q(sql):
            problems.append(label)
    if q("SELECT value FROM hadith_meta WHERE key = 'schema_version'") != str(SCHEMA_VERSION):
        problems.append("hadith_meta.schema_version not set")
    import sunnah_web  # noqa: PLC0415 - imports this module back

    return problems + sunnah_web.validate(conn)


# One row per chain position, grade, annotation, Qur'an reference or cluster.
_MANY_ROWS_PER_HADITH = {
    "sunnah_narrator_ahadith", "sunnah_cluster_hadith", "sunnah_hadith_grades",
    "sunnah_hadith_annotations", "sunnah_quran_refs",
}
