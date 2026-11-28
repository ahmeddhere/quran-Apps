"""Rebuild the Nine Books in `assets/quran_app.db` from Books9DB.

Usage:
    python tool/build_hadith_db_books9.py [--source assets/Books9DB_decrypted.db]
                                          [--bundled assets/quran_app.db]
                                          [--out build/quran_app.db]

`--bundled` must be a sunnah.com-era build (its Quran and fiqh tables are
copied as they are; its keys and English feed the carry-over below). Once
`assets/quran_app.db` has been replaced by this script's output, rebuild from
the backup kept in `tool/hadith_db_backups/quran_app.before-books9.*.db`;
the script refuses its own output.

Books9DB (the "nine books" encyclopedia database) replaces the sunnah.com
scrape as the source of every hadith table. It is fully vocalized and carries
its own inline markup, which this script turns into structured data:

    /80 12 /80                 the hadith's number          -> dropped (HadethNumbers)
    # 1 : 6 #                  printed volume : page        -> hadith.volume_page
    /4 /5 /6 /7 /69            isnad start / section marks  -> dropped
    /1 L1 R5533 name /1        a narrator, Rwah.ID 5533     -> segment ["n", name, id]
    /9 L5 R8447 name /9        the Companion                -> segment ["c", name, id]
    /3 ... /3                  the matn                     -> the "matn" region
    /20 { verse } /20, /21 /21 a Quran quotation            -> segment ["q", verse]
    /40 R19408 word /40        a rare word, ghareeb_words   -> segment ["g", word, id]
    /66 R3 /66                 a footnote, Notes.NoteID     -> segment ["f", "", id]
    <div class='albany'>…</div> al-Albani's grading         -> hadith.grade + hadith_grades

`hadith.arabic_text` is the plain text (isnad, matn, then any tail on its
own line; Quran quotations inside ﴿ ﴾), and `hadith_markup` points into it:
    {"r": [isnad_end, matn_start, matn_end], "s": [[kind, start, end, id?], ...]}
with kind n/c/q/g/f as above — see `flatten`. The reader renders the isnad,
matn and tail as separate blocks and colours or links each span.

What the app's existing tables keep:
  * the same nine slugs and book ids (bukhari = 1 ... darimi = 9),
  * `hadith_key` = `<slug>:<number>` — the sunnah.com form for every plain
    number, so saved notes re-point to the same hadith; `hadith_key_alias`
    maps the old lettered/compound keys (`muslim:8a`, `malik:book16,hadith525`)
    onto the new ones, and `hadith_meta.id_epoch` is bumped so the app's
    reconciler moves user data by key, never by stale row id,
  * the English translation, copied from the current bundled database where
    exactly one old hadith had that book and number.

The old `sunnah_*` tables are dropped: the new database's narrators, chains,
gradings and cross-references (`Takhrig`) replace them.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import sqlite3
from collections import Counter, defaultdict

ID_EPOCH = 2

# Books9DB BookID -> (slug, name_en, app book id / sort order). The app's
# own book ids are kept, since sessions and the last position store them.
BOOKS = {
    7: ("bukhari", "Sahih al-Bukhari", 1),
    5: ("muslim", "Sahih Muslim", 2),
    6: ("abudawud", "Sunan Abi Dawud", 3),
    4: ("tirmidhi", "Jami` at-Tirmidhi", 4),
    1: ("nasai", "Sunan an-Nasa'i", 5),
    2: ("ibnmajah", "Sunan Ibn Majah", 6),
    9: ("malik", "Muwatta Malik", 7),
    11: ("ahmad", "Musnad Ahmad", 8),
    8: ("darimi", "Sunan ad-Darimi", 9),
}

# ---------------------------------------------------------------- markup ----

_TOKEN_RE = re.compile(
    r"/80 [^/]*? /80"                      # number
    r"|# *\d+ *: *\d+ *#"                  # volume : page
    r"|<div class='albany'>(?P<albani>.*?)</div>"
    r"|</?D?Hokom>"
    r"|/(?P<who>[19]) L\d+ R(?P<rid>\d+) (?P<name>.*?) ?/(?P=who)(?!\d)"
    r"|/40 R(?P<gid>\d+) (?P<word>.*?) ?/40(?!\d)"
    r"|/66 R(?P<fid>\d+) ?/66(?!\d)"
    r"|/20 *(?P<q20>.*?) *?/20(?!\d)"
    r"|/21 *(?P<q21>.*?) *?/21(?!\d)"
    r"|(?<![\d/])/3(?!\d)"
    r"|(?<![\d/])/(?:4|5|6|7|69)(?!\d)",
    re.S,
)
_VOLUME_PAGE_RE = re.compile(r"# *(\d+) *: *(\d+) *#")
_SPACES_RE = re.compile(r"[ \t ]+")


def _tidy(text: str) -> str:
    text = text.replace("‏", "").replace("\r", "")
    text = _SPACES_RE.sub(" ", text)
    text = re.sub(r" *\n *", "\n", text)
    return re.sub(r"\n{3,}", "\n\n", text)


def _quran(text: str) -> str:
    text = text.strip()
    if text.startswith("{") and text.endswith("}"):
        text = text[1:-1].strip()
    return text


def parse_markup(text: str):
    """(regions, albani_grade, volume_page) for one hadith's raw Text."""
    regions: dict[str, list] = {"isnad": [], "matn": [], "tail": []}
    region = "isnad"
    matn_marks = 0
    albani = None
    vp = _VOLUME_PAGE_RE.search(text)
    volume_page = f"{vp.group(1)}/{vp.group(2)}" if vp else None

    def plain(s: str):
        if not s:
            return
        seg = regions[region]
        if seg and isinstance(seg[-1], str):
            seg[-1] += s
        else:
            seg.append(s)

    pos = 0
    for m in _TOKEN_RE.finditer(text):
        plain(text[pos:m.start()])
        pos = m.end()
        tok = m.group(0)
        if m.group("albani") is not None:
            grade = m.group("albani").split(":", 1)[-1].strip()
            albani = grade or None
        elif m.group("who"):
            kind = "c" if m.group("who") == "9" else "n"
            regions[region].append([kind, m.group("name").strip(), int(m.group("rid"))])
        elif m.group("gid"):
            regions[region].append(["g", m.group("word").strip(), int(m.group("gid"))])
        elif m.group("fid"):
            regions[region].append(["f", "", int(m.group("fid"))])
        elif m.group("q20") is not None or m.group("q21") is not None:
            verse = _quran(m.group("q20") if m.group("q20") is not None else m.group("q21"))
            if verse:
                regions[region].append(["q", verse])
        elif tok == "/3":
            matn_marks += 1
            region = "matn" if matn_marks % 2 == 1 else "tail"
        # everything else (number, volume/page, section marks) is dropped
    plain(text[pos:])

    # A text with no matn marks at all is one undivided narration.
    if matn_marks == 0:
        regions["matn"], regions["isnad"] = regions["isnad"], []

    for name, segs in regions.items():
        out = []
        for s in segs:
            if isinstance(s, str):
                s = _tidy(s)
                if s.strip():
                    out.append(s)
                elif out:
                    out.append(" ")
            else:
                out.append(s)
        # trim the region's outer whitespace; the matn's quotation marks
        # stay as printed, since a matn can close its quote mid-region
        if out and isinstance(out[0], str):
            out[0] = out[0].lstrip(" \n:،,")
        if out and isinstance(out[-1], str):
            out[-1] = out[-1].rstrip()
        regions[name] = [s for s in out if s != ""]
    return regions, albani, volume_page


def plain_text(segs: list) -> str:
    parts = []
    for s in segs:
        if isinstance(s, str):
            parts.append(s)
        elif s[0] == "q":
            parts.append(f"﴿{s[1]}﴾")
        else:
            parts.append(s[1])
    return "".join(parts).strip()


def flatten(regions: dict[str, list]) -> tuple[str, str | None, dict]:
    """(arabic_text, sanad_text, markup) — markup as offsets into the text.

    markup = {"r": [isnad_end, matn_start, matn_end], "s": [[kind, start,
    end, id?], ...]}: the isnad is text[:isnad_end], the matn
    text[matn_start:matn_end], anything after it the tail (the compiler's
    remark, a second chain…). Offsets count UTF-16 code units, which for
    this all-BMP text equal Python's character offsets.
    """
    text = ""
    spans = []
    bounds = {}
    for name in ("isnad", "matn", "tail"):
        segs = regions[name]
        if text and segs:
            text += "\n" if name == "tail" else " "
        start = len(text)
        for s in segs:
            if isinstance(s, str):
                text += s
                continue
            kind = s[0]
            shown = f"﴿{s[1]}﴾" if kind == "q" else s[1]
            span = [kind, len(text), len(text) + len(shown)]
            if len(s) > 2:
                span.append(s[2])
            spans.append(span)
            text += shown
        bounds[name] = (start, len(text))
    sanad = text[: bounds["isnad"][1]].strip() or None
    markup = {"r": [bounds["isnad"][1], bounds["matn"][0], bounds["matn"][1]], "s": spans}
    return text, sanad, markup


# --------------------------------------------------------------- headings ---

_BASMALA_RE = re.compile(
    r"^\s*بِسْمِ\s+الل[َّ]*[هـ]ِ?\s+الر[َّ]*َ?حْ?مَ?نِ?\s+الر[َّ]*َ?حِ?يمِ?[\s.،,:]*"
)
_MAX_TITLE = 140


def _strip_basmala(text: str) -> str:
    stripped = _BASMALA_RE.sub("", text, count=1)
    return stripped if stripped.strip() else text


def heading_title_intro(text: str) -> tuple[str, str | None]:
    """A heading's short title and, where it runs on, the full wording."""
    text = _tidy(_strip_basmala(_TOKEN_RE.sub(
        lambda m: f"﴿{_quran(m.group('q20'))}﴾" if m.group("q20") is not None else "",
        text,
    ))).strip()
    lines = [l.strip() for l in text.split("\n") if l.strip()]
    if not lines:
        return "", None
    first = lines[0]
    title = first
    if len(first) > _MAX_TITLE:
        cut = -1
        for mark in (".", "؛", "،"):
            i = first.find(mark, 20, _MAX_TITLE)
            if i > 0:
                cut = i
                break
        title = first[:cut].strip() if cut > 0 else first[:_MAX_TITLE].rsplit(" ", 1)[0] + " …"
    title = title.rstrip(" .")
    intro = text if (len(lines) > 1 or title != first.rstrip(" .")) else None
    return title, intro


# ------------------------------------------------------------- narrators ----

_VERDICT_PREFIX_RE = re.compile(r"^\s*قال في \(?تقريب التهذيب\)?\s*:\s*")


def narrator_verdict(ibn_hajar: str | None) -> str | None:
    if not ibn_hajar:
        return None
    v = _VERDICT_PREFIX_RE.sub("", ibn_hajar).strip().rstrip(" .")
    return v or None


def narrator_tier(verdict: str | None, tabaka: int | None) -> int | None:
    """The app's 1..5 reliability tier for an Ibn Hajar verdict."""
    if tabaka == 1:
        return 1
    if not verdict:
        return None
    v = verdict
    if any(w in v for w in ("كذاب", "متهم", "وضاع", "يضع")):
        return 5
    if any(w in v for w in ("متروك", "منكر", "ضعيف", "لين", "مجهول العين")) and "صدوق" not in v:
        return 4
    if v.startswith("مجهول") or any(w in v for w in ("مستور", "مجهول الحال")):
        return 3
    if any(w in v for w in ("صدوق", "لا بأس", "مقبول", "حسن الحديث")):
        return 2
    if any(w in v for w in ("ثقة", "ثبت", "حافظ", "إمام", "حجة", "صحابي", "صحابية", "صحبة", "رؤية", "أم المؤمنين")):
        return 1
    return None


# ----------------------------------------------------------------- search ---

# Exactly `ArabicText.normalize` (lib/core/utils/arabic_text.dart): the app
# normalizes the query the same way and matches it as a substring.
_NORM_MARKS = re.compile("[ً-ٰۖ-ۭـ]")
_NORM_ALEF = re.compile("[آأإٱ]")


def normalize(text: str) -> str:
    text = _NORM_MARKS.sub("", text)
    text = _NORM_ALEF.sub("ا", text)
    for a, b in (("ى", "ي"), ("ة", "ه"), ("ؤ", "و"), ("ئ", "ي")):
        text = text.replace(a, b)
    return re.sub(r"\s+", " ", text).strip().lower()


def _int(text) -> int | None:
    m = re.search(r"\d+", str(text or ""))
    return int(m.group()) if m else None


# ------------------------------------------------------------------ build ---

SCHEMA = """
CREATE TABLE hadith_books (
    id         INTEGER PRIMARY KEY,
    slug       TEXT NOT NULL UNIQUE,
    name_ar    TEXT NOT NULL,
    name_en    TEXT NOT NULL,
    sort_order INTEGER NOT NULL
);
-- A Kitab (a top-level heading of the book). `source_id` is its Books9DB
-- HadethID; reading order is `id`. `intro_ar`, as for a Baab, is the
-- heading's full wording where the title had to be shortened.
CREATE TABLE hadith_chapters (
    id              INTEGER PRIMARY KEY,
    book_id         INTEGER NOT NULL REFERENCES hadith_books(id),
    chapter_number  INTEGER NOT NULL,
    source_id       TEXT NOT NULL,
    title_ar        TEXT,
    title_en        TEXT,
    intro_ar        TEXT
);
-- Every heading below a Kitab, flattened in page order. `intro_ar` is the
-- heading's full wording (the tarjama) where the title had to be shortened
-- or it runs on past one line.
CREATE TABLE hadith_baabs (
    id           INTEGER PRIMARY KEY,
    chapter_id   INTEGER NOT NULL REFERENCES hadith_chapters(id),
    baab_number  TEXT,
    title_ar     TEXT,
    title_en     TEXT,
    intro_ar     TEXT,
    intro_en     TEXT
);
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
    note             TEXT,
    hadith_key       TEXT NOT NULL UNIQUE,
    volume_page      TEXT,
    hadith_type      TEXT
);
CREATE INDEX idx_chapters_book ON hadith_chapters(book_id, id);
CREATE INDEX idx_baabs_chapter ON hadith_baabs(chapter_id, id);
CREATE INDEX idx_hadith_chapter ON hadith(chapter_id, id);
CREATE INDEX idx_hadith_baab ON hadith(baab_id, id);
CREATE INDEX idx_hadith_book ON hadith(book_id, id);
CREATE INDEX idx_hadith_number ON hadith(chapter_id, hadith_number);
CREATE INDEX idx_hadith_book_number ON hadith(hadith_number);

CREATE TABLE hadith_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);

CREATE TABLE hadith_grades (
    id         INTEGER PRIMARY KEY,
    hadith_id  INTEGER NOT NULL REFERENCES hadith(id),
    hadith_key TEXT NOT NULL,
    grader     TEXT,
    grade      TEXT NOT NULL,
    detail     TEXT,
    source     TEXT NOT NULL,
    raw        TEXT NOT NULL
);
CREATE INDEX idx_hadith_grades_hadith ON hadith_grades(hadith_id);

-- The hadith's text as structured segments, see this script's docstring.
CREATE TABLE hadith_markup (
    hadith_id INTEGER PRIMARY KEY REFERENCES hadith(id),
    segments  TEXT NOT NULL
);
CREATE TABLE hadith_sharh (
    hadith_id INTEGER PRIMARY KEY REFERENCES hadith(id),
    text      TEXT NOT NULL
);
-- The narrators of the isnad in chain order (the Companion last).
CREATE TABLE hadith_chain (
    hadith_id       INTEGER NOT NULL REFERENCES hadith(id),
    position        INTEGER NOT NULL,
    narrator_id     INTEGER NOT NULL,
    name_as_written TEXT,
    is_companion    INTEGER NOT NULL,
    PRIMARY KEY (hadith_id, position)
) WITHOUT ROWID;
CREATE INDEX idx_hadith_chain_narrator ON hadith_chain(narrator_id);
CREATE TABLE hadith_narrators (
    narrator_id  INTEGER PRIMARY KEY,
    name         TEXT,
    full_name    TEXT,
    kunya        TEXT,
    nasab        TEXT,
    laqab        TEXT,
    tabaka       INTEGER,
    residence    TEXT,
    birth        TEXT,
    death        TEXT,
    death_place  TEXT,
    notes        TEXT,
    verdict      TEXT,
    tier         INTEGER
);
CREATE TABLE hadith_narrator_opinions (
    narrator_id INTEGER NOT NULL,
    position    INTEGER NOT NULL,
    critic      TEXT,
    opinion     TEXT,
    PRIMARY KEY (narrator_id, position)
) WITHOUT ROWID;
-- Takhrij: the same hadith (kind 1, mutaba'ah — same Companion) or a
-- supporting one (kind 2, shahid — another Companion) elsewhere in the Nine
-- Books; kind 0 where the Companions can't be compared.
CREATE TABLE hadith_related (
    hadith_id  INTEGER NOT NULL,
    related_id INTEGER NOT NULL,
    kind       INTEGER NOT NULL,
    PRIMARY KEY (hadith_id, related_id)
) WITHOUT ROWID;
CREATE TABLE hadith_gharib (id INTEGER PRIMARY KEY, meaning TEXT NOT NULL);
CREATE TABLE hadith_footnotes (id INTEGER PRIMARY KEY, text TEXT NOT NULL);
-- What search matches against, normalized as `ArabicText.normalize` does:
-- the text (with any English) and the chain (narrator line + isnad, else
-- the whole text, which opens with it). Apart from `hadith` so a plain
-- hadith query never carries it.
CREATE TABLE hadith_search (
    hadith_id INTEGER PRIMARY KEY REFERENCES hadith(id),
    text      TEXT NOT NULL,
    chain     TEXT NOT NULL
);
-- A key the app stored before this rebuild -> the key that hadith has now.
CREATE TABLE hadith_key_alias (
    old_key    TEXT PRIMARY KEY,
    hadith_key TEXT NOT NULL
) WITHOUT ROWID;
"""


def build(source: str, bundled: str, out: str) -> None:
    src = sqlite3.connect(f"file:{source}?mode=ro", uri=True)
    old = sqlite3.connect(f"file:{bundled}?mode=ro", uri=True)
    # The old keys and English can only come from a sunnah.com build: a
    # database this script already wrote has neither the lettered keys to
    # alias nor anything new to carry over.
    try:
        built_from = old.execute(
            "SELECT value FROM hadith_meta WHERE key = 'source'"
        ).fetchone()
    except sqlite3.OperationalError:
        built_from = None
    if built_from and built_from[0] == "Books9DB":
        raise SystemExit(
            f"{bundled} is already a Books9 build. Pass --bundled the "
            "pre-Books9 database (tool/hadith_db_backups/"
            "quran_app.before-books9.*.db)."
        )

    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    if os.path.exists(out):
        os.remove(out)
    shutil.copyfile(bundled, out)
    db = sqlite3.connect(out)
    db.execute("PRAGMA journal_mode = OFF")
    db.execute("PRAGMA synchronous = OFF")
    for (name,) in db.execute(
        "SELECT name FROM sqlite_master WHERE type='table' AND "
        "(name LIKE 'sunnah\\_%' ESCAPE '\\' OR name LIKE 'hadith%')"
    ).fetchall():
        db.execute(f'DROP TABLE "{name}"')
    db.executescript(SCHEMA)

    # The old English translations and keys, by (slug, number).
    old_by_number: dict[tuple[str, int], list[tuple]] = defaultdict(list)
    # A database this script built itself shares its keys (`muslim:5#2`), so
    # its translations — including those `tool/restore_hadith_translations.py`
    # matched in by text — carry over by key; by number they would be lost
    # wherever a number has several rows.
    has_meta = old.execute("SELECT 1 FROM sqlite_master WHERE name = 'hadith_meta'").fetchone()
    old_epoch = old.execute(
        "SELECT value FROM hadith_meta WHERE key = 'id_epoch'"
    ).fetchone() if has_meta else None
    same_keys = old_epoch is not None and str(old_epoch[0]) == str(ID_EPOCH)
    old_by_key: dict[str, tuple] = {}
    for slug, number, key, translation, note in old.execute(
        "SELECT b.slug, h.hadith_number, h.hadith_key, h.translation_text, h.note "
        "FROM hadith h JOIN hadith_books b ON b.id = h.book_id"
    ):
        if number is not None:
            old_by_number[(slug, number)].append((key, translation, note))
        if same_keys and key:
            old_by_key[key] = (translation, note)

    footnotes = {
        i: _tidy(t).strip()
        for i, t in src.execute("SELECT NoteID, NoteText FROM Notes")
        if t and t.strip()
    }
    names_ar = {bid: name for bid, name in src.execute("SELECT BookID, BookName FROM Books")}
    for src_id, (slug, name_en, app_id) in BOOKS.items():
        db.execute(
            "INSERT INTO hadith_books (id, slug, name_ar, name_en, sort_order) VALUES (?,?,?,?,?)",
            (app_id, slug, names_ar[src_id], name_en, app_id),
        )

    auto_to_id: dict[int, int] = {}
    key_of: dict[int, str] = {}
    albani_of: dict[int, str] = {}
    companions_of: dict[int, frozenset] = {}
    keys_used: Counter = Counter()
    first_key_for_number: dict[tuple[str, int], str] = {}
    stats = Counter()

    for src_id, (slug, name_en, app_id) in sorted(BOOKS.items(), key=lambda kv: kv[1][2]):
        rows = src.execute(
            "SELECT AutoID, HadethID, ParentID, Type, Text, HadethNumbers, SharhText, "
            "HadethType, RawyAlaa, BriefText FROM Hadeths WHERE BookID = ? ORDER BY HadethID",
            (src_id,),
        ).fetchall()
        by_hid = {r[1]: r for r in rows}

        def headings_above(hid: int) -> tuple[int | None, int | None]:
            """(Kitab heading, nearest sub-heading) HadethIDs of [hid]."""
            chain = []
            while hid in by_hid and len(chain) < 20:
                chain.append(hid)
                parent = by_hid[hid][2]
                if parent == 0 or parent not in by_hid:
                    break
                hid = parent
            headings = [h for h in chain if by_hid[h][3] == 1]
            if not headings:
                return None, None
            return headings[-1], (headings[0] if len(headings) > 1 else None)

        chapter_ids: dict[int, int] = {}
        baab_ids: dict[int, int] = {}
        chapter_number = 0
        baab_counter: Counter = Counter()

        for auto_id, hid, parent, typ, text, numbers, sharh, htype, rawy, brief in rows:
            if typ == 1:
                title, intro = heading_title_intro(text or "")
                if not title:
                    title = (brief or "").strip()
                if parent == 0 or parent not in by_hid:
                    chapter_number += 1
                    cur = db.execute(
                        "INSERT INTO hadith_chapters "
                        "(book_id, chapter_number, source_id, title_ar, intro_ar) "
                        "VALUES (?,?,?,?,?)",
                        (app_id, chapter_number, str(chapter_number), title, intro),
                    )
                    chapter_ids[hid] = cur.lastrowid
                    stats["chapters"] += 1
                else:
                    kitab, _ = headings_above(hid)
                    chapter_id = chapter_ids[kitab]
                    baab_counter[chapter_id] += 1
                    cur = db.execute(
                        "INSERT INTO hadith_baabs (chapter_id, baab_number, title_ar, intro_ar) "
                        "VALUES (?,?,?,?)",
                        (chapter_id, str(baab_counter[chapter_id]), title, intro),
                    )
                    baab_ids[hid] = cur.lastrowid
                    stats["baabs"] += 1
                continue

            kitab, baab = headings_above(parent)
            if kitab is None or kitab not in chapter_ids:
                raise SystemExit(f"{slug}: hadith {hid} has no Kitab heading")
            regions, albani, volume_page = parse_markup(text or "")
            arabic = plain_text(regions["isnad"] + regions["matn"] + regions["tail"])
            if not arabic:
                # A number the edition prints with only a footnote ("not in
                # the manuscript…"): the footnote is the entry's text.
                notes = [footnotes[s[2]] for reg in regions.values() for s in reg
                         if isinstance(s, list) and s[0] == "f" and s[2] in footnotes]
                if not notes:
                    raise SystemExit(f"{slug}: hadith {hid} has no text")
                regions = {"isnad": [], "matn": ["\n".join(notes)], "tail": []}
                stats["footnote_only"] += 1
            arabic, sanad, markup = flatten(regions)

            nums = [int(x) for x in re.findall(r"\d+", numbers or "")]
            number = nums[0] if nums else None
            base = f"{slug}:{number}" if number is not None else f"{slug}:n{hid}"
            keys_used[base] += 1
            key = base if keys_used[base] == 1 else f"{base}#{keys_used[base]}"
            if number is not None:
                first_key_for_number.setdefault((slug, number), key)

            translation = note = None
            if key in old_by_key:
                translation, note = old_by_key[key]
                if translation:
                    stats["translations"] += 1
            elif number is not None and keys_used[base] == 1:
                olds = old_by_number.get((slug, number), [])
                if len(olds) == 1:
                    _, translation, note = olds[0]
                    if translation:
                        stats["translations"] += 1

            cur = db.execute(
                "INSERT INTO hadith (book_id, chapter_id, baab_id, hadith_number, reference, "
                "in_book_reference, narrator, arabic_text, translation_text, grade, sanad_text, "
                "note, hadith_key, volume_page, hadith_type) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                (
                    app_id, chapter_ids[kitab], baab_ids.get(baab) if baab else None, number,
                    f"{name_en} {number}" if number is not None else name_en,
                    ",".join(map(str, nums[1:])) or None,
                    (rawy or "").strip() or None, arabic, translation, albani, sanad, note, key,
                    volume_page, (htype or "").strip() or None,
                ),
            )
            hadith_id = cur.lastrowid
            auto_to_id[auto_id] = hadith_id
            key_of[hadith_id] = key
            db.execute(
                "INSERT INTO hadith_search VALUES (?,?,?)",
                (
                    hadith_id,
                    normalize(f"{arabic} {translation or ''}"),
                    normalize(f"{(rawy or '').strip()} {sanad or arabic}"),
                ),
            )

            db.execute(
                "INSERT INTO hadith_markup (hadith_id, segments) VALUES (?,?)",
                (hadith_id, json.dumps(markup, ensure_ascii=False, separators=(",", ":"))),
            )
            sharh_text = _tidy(sharh or "").strip()
            if len(sharh_text) > 5:
                db.execute("INSERT INTO hadith_sharh (hadith_id, text) VALUES (?,?)", (hadith_id, sharh_text))
            if albani:
                albani_of[hadith_id] = albani
                db.execute(
                    "INSERT INTO hadith_grades (hadith_id, hadith_key, grader, grade, detail, source, raw) "
                    "VALUES (?,?,?,?,?,?,?)",
                    (hadith_id, key, "الألباني", albani, None, "albani", albani),
                )

            # The chain: every narrator of the isnad, then the Companion
            # wherever the text names them.
            position = 0
            comps = set()
            links = [s for s in regions["isnad"] if isinstance(s, list) and s[0] in ("n", "c")]
            links += [s for s in regions["matn"] if isinstance(s, list) and s[0] == "c"]
            for kind, name, rid in links:
                position += 1
                db.execute(
                    "INSERT INTO hadith_chain VALUES (?,?,?,?,?)",
                    (hadith_id, position, rid, name, 1 if kind == "c" else 0),
                )
                if kind == "c":
                    comps.add(rid)
            companions_of[auto_id] = frozenset(comps)

    # Scholars' rulings beyond al-Albani's.
    for hadith_auto, hokom, scientist, source_ref in src.execute(
        "SELECT HadethAutoId, Hokom, Scientist, Source FROM Ahkam ORDER BY HokomId"
    ):
        hid = auto_to_id.get(hadith_auto)
        hokom = _tidy(re.sub(r"</?D?Hokom>", "", hokom or "")).strip()
        if hid is None or not hokom:
            continue
        # al-Albani's verdict already came with the text itself.
        if (scientist or "").strip() == "الألباني" and albani_of.get(hid) == hokom:
            continue
        db.execute(
            "INSERT INTO hadith_grades (hadith_id, hadith_key, grader, grade, detail, source, raw) "
            "VALUES (?,?,?,?,?,?,?)",
            (hid, key_of[hid], (scientist or "").strip() or None, hokom,
             (source_ref or "").strip() or None, "ahkam", hokom),
        )

    # Narrators and what the critics said of them.
    def clean(value):
        return (_tidy(value).strip().rstrip(" .") or None) if value else None

    def year(value):
        # "148هـ ، وقيل : 150هـ" -> "148 ، وقيل : 150"; the app adds هـ.
        return clean(re.sub(r"\s*هـ", "", value)) if value else None

    for (rid, name, kunya, nasab, laqab, shohra, tabaka, country, dob, dod, death_pos,
         notes, ibn_hajar, short) in src.execute(
        "SELECT ID, Name, Konia, Nasab, Laqab, Shohra, Tabaka, Country, DOB, DOD, DeathPos, "
        "Notes, IbnHajarSay, ShortName FROM Rwah"
    ):
        tab = _int(tabaka)
        verdict = narrator_verdict(ibn_hajar)
        db.execute(
            "INSERT INTO hadith_narrators VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
            (rid, clean(short) or clean(shohra) or clean(name), clean(name), clean(kunya),
             clean(nasab), clean(laqab), tab, clean(country), year(dob), year(dod),
             clean(death_pos), clean(notes), verdict, narrator_tier(verdict, tab)),
        )
    position_of: Counter = Counter()
    for rawy, shohra, say in src.execute(
        "SELECT RawyId, Shohra, Say FROM RwahAqwal ORDER BY AqwalId"
    ):
        say = _tidy(say or "").strip()
        if not say:
            continue
        position_of[rawy] += 1
        db.execute(
            "INSERT INTO hadith_narrator_opinions VALUES (?,?,?,?)",
            (rawy, position_of[rawy], (shohra or "").strip().rstrip(" .") or None, say),
        )

    # Takhrij.
    batch = []
    for h_auto, r_auto, typ in src.execute(
        "SELECT HadethAutoId, TakhrigAutoID, TakhregType FROM Takhrig"
    ):
        a, b = auto_to_id.get(h_auto), auto_to_id.get(r_auto)
        if a is None or b is None or a == b:
            continue
        if typ == 1:
            kind = 1
        elif typ == 3:
            kind = 2
        else:
            ca, cb = companions_of.get(h_auto), companions_of.get(r_auto)
            kind = 0 if not ca or not cb else (1 if ca & cb else 2)
        batch.append((a, b, kind))
        if len(batch) >= 200_000:
            db.executemany("INSERT OR IGNORE INTO hadith_related VALUES (?,?,?)", batch)
            batch.clear()
    db.executemany("INSERT OR IGNORE INTO hadith_related VALUES (?,?,?)", batch)

    db.executemany(
        "INSERT INTO hadith_gharib VALUES (?,?)",
        [(i, _tidy(m).strip()) for i, m in src.execute("SELECT ID, Mean FROM ghareeb_words") if m and m.strip()],
    )
    db.executemany("INSERT INTO hadith_footnotes VALUES (?,?)", footnotes.items())

    # Old keys that changed shape -> the hadith with that book and number.
    new_keys = set(key_of.values())
    aliases = []
    for (slug, number), olds in old_by_number.items():
        target = first_key_for_number.get((slug, number))
        if target is None:
            continue
        for old_key, *_ in olds:
            if old_key and old_key not in new_keys:
                aliases.append((old_key, target))
    db.executemany("INSERT OR IGNORE INTO hadith_key_alias VALUES (?,?)", aliases)
    db.execute("INSERT INTO hadith_meta VALUES ('id_epoch', ?)", (str(ID_EPOCH),))
    db.execute("INSERT INTO hadith_meta VALUES ('source', 'Books9DB')")
    db.commit()

    # ---- verification ----
    print("Books:")
    for slug, chapters, baabs, hadiths in db.execute(
        "SELECT b.slug, "
        "(SELECT COUNT(*) FROM hadith_chapters c WHERE c.book_id = b.id), "
        "(SELECT COUNT(*) FROM hadith_baabs bb JOIN hadith_chapters c ON c.id = bb.chapter_id "
        " WHERE c.book_id = b.id), "
        "(SELECT COUNT(*) FROM hadith h WHERE h.book_id = b.id) "
        "FROM hadith_books b ORDER BY b.sort_order"
    ):
        print(f"  {slug:<10} {chapters:>4} kitabs, {baabs:>5} baabs, {hadiths:>6} hadith")
    for table in ("hadith_sharh", "hadith_grades", "hadith_chain", "hadith_narrators",
                  "hadith_narrator_opinions", "hadith_related", "hadith_gharib",
                  "hadith_footnotes", "hadith_key_alias"):
        print(f"  {table:<26} {db.execute(f'SELECT COUNT(*) FROM {table}').fetchone()[0]:>9}")
    print(f"  English carried over: {stats['translations']}")
    print(f"  footnote-only entries: {stats['footnote_only']}")
    orphans = db.execute(
        "SELECT COUNT(*) FROM hadith h LEFT JOIN hadith_baabs bb ON bb.id = h.baab_id "
        "WHERE h.baab_id IS NOT NULL AND (bb.id IS NULL OR bb.chapter_id != h.chapter_id)"
    ).fetchone()[0]
    if orphans:
        raise SystemExit(f"{orphans} hadith sit under a Baab of another Kitab")
    db.execute("VACUUM")
    db.close()
    print(f"\nwrote {out} ({os.path.getsize(out) / 1024 / 1024:.1f} MB)")


def main() -> None:
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("--source", default="assets/Books9DB_decrypted.db")
    parser.add_argument("--bundled", default="assets/quran_app.db")
    parser.add_argument("--out", default="build/quran_app.db")
    args = parser.parse_args()
    build(args.source, args.bundled, args.out)


if __name__ == "__main__":
    main()
