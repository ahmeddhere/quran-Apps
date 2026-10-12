"""Parses the sunnah.com pages cached by `tool/scrape_sunnah_meta.py`
(`tool/sunnah_raw/`) into the `sunnah_*` tables — narrators, every hadith's
narrator chain, clusters, and the per-hadith metadata the original scrape
dropped. Called from `tool/sunnah_schema.py`'s `apply`; reads only the cache,
so it is deterministic and never touches the network.

Every relationship is read off the page, never inferred:

* a page's hadith block is matched to our row by the same reference and
  in-book reference `tool/scrape_sunnah.py` stored, in page order, and only
  if the Arabic text agrees (`sunnah_schema._text_agrees`); its container id
  is sunnah.com's arabicURN;
* a chain is the `/narrator/<id>` links in that block's Arabic text, in
  order;
* a narrator's teachers, students and critics are their profile page's own
  lists;
* a cluster is the `data-cluster-id` sunnah.com gives it, its members the
  links it lists (`/<collection>:<number>` is our hadith_key verbatim;
  `/urn/<n>` resolves through the URNs read from the Kitab pages).
"""

from __future__ import annotations

import gzip
import json
import os
import re
import sqlite3
from html import unescape

import sunnah_schema
from scrape_sunnah import BAAB_TITLE_AS_HADITH_RE, _parse_hadith_block

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "tool", "sunnah_raw")

_TAG_RE = re.compile(r"<[^>]+>")
_WS_RE = re.compile(r"\s+")


def _text(fragment: str | None) -> str | None:
    if fragment is None:
        return None
    text = _WS_RE.sub(" ", unescape(_TAG_RE.sub(" ", fragment))).strip()
    return text or None


def _read(path: str) -> str:
    with gzip.open(path, "rt", encoding="utf-8") as f:
        return f.read()


def _cache(*parts: str) -> str:
    return os.path.join(RAW, *parts)


# ---------------------------------------------------------------------------
# Kitab pages
# ---------------------------------------------------------------------------

_BLOCK_RE = re.compile(
    r'<div class="actualHadithContainer[^"]*" id="?h(\d+)"?[^>]*>(.*?)<!-- end actual hadith container -->',
    re.S,
)
_ARABIC_PART_RE = re.compile(r'<div class="arabic_hadith_full arabic">(.*?)</div>\s*</div>', re.S)
_NARRATOR_A_RE = re.compile(r'<a href="/narrator/(\d+)"(?: title="([^"]*)")?[^>]*>(.*?)</a>', re.S)
_GRADE_TABLE_RE = re.compile(r"<table class=gradetable.*?</table>", re.S)
_TR_RE = re.compile(r"<tr[^>]*>(.*?)</tr>", re.S)
_EN_GRADE_RE = re.compile(r'<td class=english_grade width="36%">(.*?)</td>', re.S)
_AR_GRADE_RE = re.compile(r'<td[^>]*class="?arabic_grade[^>]*>(.*?)</td>', re.S)
_BOLD_RE = re.compile(r"<b>(.*?)</b>(.*)", re.S)
_REF_TABLE_RE = re.compile(r'<table class="?hadith_reference.*?</table>', re.S)
_TD_RE = re.compile(r"<td[^>]*>(.*?)</td>", re.S)
_QURAN_RE = re.compile(r'<a href="javascript:openquran\((\d+),\s*(\d+),\s*(\d+)\)"[^>]*>(.*?)</a>', re.S)
_ANNOTATION_RE = re.compile(r"<div class=hadith_annotation>(.*?)</div>\s*(?=<div|$)", re.S)


def _split_grade(cell: str | None) -> tuple[str | None, str | None]:
    """("Hasan Sahih", "Al-Albani") from `&nbsp;<b>Hasan Sahih</b> (Al-Albani)`."""
    if cell is None:
        return None, None
    m = _BOLD_RE.search(cell)
    if m is None:
        return _text(cell), None
    grade = _text(m.group(1))
    by = _text(m.group(2))
    if by:
        by = by.strip().strip("()").strip() or None
    return grade, by


def _reference_rows(block: str) -> dict[str, str]:
    table = _REF_TABLE_RE.search(block)
    rows: dict[str, str] = {}
    if table is None:
        return rows
    last = None
    for tr in _TR_RE.findall(table.group(0)):
        cells = [_text(c) or "" for c in _TD_RE.findall(tr)]
        cells = [c.strip(" : ") for c in cells]
        if len(cells) >= 2 and cells[0]:
            last = cells[0]
            rows[last] = " ".join(c for c in cells[1:] if c).strip()
        elif cells and cells[0] and last:
            rows[last] = f"{rows[last]} {cells[0]}".strip()
    return rows


def parse_kitab(html: str, slug: str) -> list[dict]:
    """Every hadith-like block on a Kitab page, in page order."""
    out = []
    for urn, body in _BLOCK_RE.findall(html):
        parsed = _parse_hadith_block(body, slug)
        arabic_part = _ARABIC_PART_RE.search(body)
        arabic_html = arabic_part.group(1) if arabic_part else body
        chain = [
            {"narrator_id": int(nid), "name_canonical": unescape(title) if title else None,
             "name_as_written": _text(written)}
            for nid, title, written in _NARRATOR_A_RE.findall(arabic_html)
        ]
        grades = []
        table = _GRADE_TABLE_RE.search(body)
        if table:
            for tr in _TR_RE.findall(table.group(0)):
                en = _EN_GRADE_RE.search(tr)
                ar = [c for c in _AR_GRADE_RE.findall(tr) if _text(c) and "حكم" not in (_text(c) or "")[:4]]
                grade_en, by_en = _split_grade(en.group(1) if en else None)
                grade_ar, by_ar = _split_grade(ar[0] if ar else None)
                if grade_en or grade_ar:
                    grades.append({"grade_en": grade_en, "graded_by_en": by_en,
                                   "grade_ar": grade_ar, "graded_by_ar": by_ar})
        quran = [
            {"surah": int(s) + 1, "ayah_from": int(a), "ayah_to": int(b), "text": _text(t)}
            for s, a, b, t in _QURAN_RE.findall(body)
        ]
        annotations = [
            _text(a) for a in _ANNOTATION_RE.findall(body)
            if "gradetable" not in a and _text(a)
        ]
        out.append({
            "urn": int(urn), "parsed": parsed, "chain": chain, "grades": grades,
            "quran": quran, "references": _reference_rows(body), "annotations": annotations,
        })
    return out


# ---------------------------------------------------------------------------
# Narrator pages
# ---------------------------------------------------------------------------

_ORDINAL_RE = re.compile(r"^(\d+)(?:st|nd|rd|th)$")
_TARJAMA_FIELDS = {
    "تهذيب الكمال — الحافظ المزي": "bio_tahdheeb",
    "الإصابة": "bio_isaba",
    "أسد الغابة": "bio_asad",
    "الاستيعاب": "bio_istiab",
}


def _labelled_field(html: str, label: str) -> str | None:
    """The Arabic value printed after [label] in the narrator page's grids."""
    m = re.search(
        rf'<span class="label arabic-label[^"]*">{re.escape(label)}</span>\s*'
        rf'<(?:span|p) class="field arabic">(.*?)</(?:span|p)>',
        html, re.S,
    )
    return _text(m.group(1)) if m else None


def _panel_ids(html: str, panel: str) -> list[int]:
    m = re.search(rf'<section class="panel panel--{panel}">(.*?)</section>', html, re.S)
    if m is None:
        return []
    ids: list[int] = []
    for nid in re.findall(r'<a href="/narrator/(\d+)" class="name-en">', m.group(1)):
        if int(nid) not in ids:
            ids.append(int(nid))
    return ids


def parse_narrator(html: str, narrator_id: int) -> dict:
    hero = re.search(r'<section class="hero">(.*?)</section>', html, re.S)
    hero_html = hero.group(1) if hero else ""
    titles = re.findall(r'<h1 class="hero-title(?: arabic)?">(.*?)</h1>', hero_html, re.S)
    alt = re.findall(r'<p class="hero-alt-name arabic">\((.*?)\)</p>', hero_html, re.S)
    alt_en = re.findall(r'<p class="hero-alt-name">\((.*?)\)</p>', hero_html, re.S)
    tier = re.search(r'pill-grade pill-grade--([\w-]+)', hero_html)
    label_en = re.search(r'<span class="pill-text">(.*?)</span>', hero_html, re.S)
    label_ar = re.search(r'<div class="badges" dir="rtl">.*?<span class="arabic">(.*?)</span>', hero_html, re.S)
    generation = None
    gen = re.search(r'<span class="label">Generation</span>\s*<div class="field-line">\s*<span class="field">(.*?)</span>',
                    hero_html, re.S)
    if gen and _ORDINAL_RE.match(_text(gen.group(1)) or ""):
        generation = int(_ORDINAL_RE.match(_text(gen.group(1))).group(1))
    birth = death = None
    dates = re.search(r'<span class="pill-secondary">(.*?)</span>', hero_html, re.S)
    if dates:
        d = _text(dates.group(1)) or ""
        if m := re.fullmatch(r"d\. (\S+) AH", d):
            death = m.group(1)
        elif m := re.fullmatch(r"(\S+) – (\S+) AH", d):
            birth, death = m.group(1), m.group(2)
        elif m := re.fullmatch(r"(\S+) AH", d):
            birth = m.group(1)
    gender = re.search(r'<span class="mso mso-md">(male|female)</span>', hero_html)
    lineage = re.search(r'<p class="lineage arabic">(.*?)</p>', html, re.S)
    count = re.search(r'<h3 class="section-title">([\d,]+) Hadith Narrated</h3>', html)
    critics = [
        {"name": _text(n), "opinion": _text(o)}
        for n, o in re.findall(
            r'<div class="verdict verdict--ar">\s*<span class="arabic verdict-scholar">(.*?)</span>\s*'
            r'<p class="critic-quote arabic">(.*?)</p>', html, re.S)
    ]
    bios = {}
    for label, body in re.findall(
        r'<span class="accordion-title arabic" dir="rtl">(.*?)</span>.*?'
        r'<div class="tarjama-expander">(.*?)<div class="tarjama-fade"></div>', html, re.S
    ):
        field = _TARJAMA_FIELDS.get(_text(label) or "")
        if field:
            bios[field] = body.strip()
    teachers, students = _panel_ids(html, "teachers"), _panel_ids(html, "students")
    return {
        "narrator_id": narrator_id,
        "name": _text(titles[1]) if len(titles) > 1 else None,
        "name_en": _text(titles[0]) if titles else None,
        "alt_name": _text(alt[0]) if alt else None,
        "alt_name_en": _text(alt_en[0]) if alt_en else None,
        "lineage": _text(lineage.group(1)) if lineage else None,
        "kunya": _labelled_field(hero_html, "الكنية"),
        "epithet": _labelled_field(hero_html, "اللقب"),
        "generation": generation,
        "date_of_birth": birth,
        "death_year": death,
        "gender": {"male": "M", "female": "F"}.get(gender.group(1)) if gender else None,
        "reliability_label": _text(label_ar.group(1)) if label_ar else None,
        "reliability_label_en": _text(label_en.group(1)) if label_en else None,
        "reliability_tier": tier.group(1) if tier else None,
        "ikhtilat": 1 if "pill-flag--warning\">Ikhtilat" in hero_html else 0,
        "tadlis": 1 if "pill-flag--warning\">Tadlis" in hero_html else 0,
        "profession": _labelled_field(html, "الصنعة"),
        "legal_school": _labelled_field(html, "المذهب"),
        "residence": _labelled_field(html, "بلد الإقامة"),
        "descriptor": _labelled_field(html, "الوصف"),
        "nasab": _labelled_field(html, "النسب والنسبة"),
        "in_bukhari": 1 if "أخرج له البخاري" in html else 0,
        "in_muslim": 1 if "أخرج له مسلم" in html else 0,
        "teachers": ",".join(map(str, teachers)) or None,
        "students": ",".join(map(str, students)) or None,
        "critic_opinions": json.dumps(critics, ensure_ascii=False) if critics else None,
        "narration_count": int(count.group(1).replace(",", "")) if count else None,
        "bio_tahdheeb": bios.get("bio_tahdheeb"),
        "bio_isaba": bios.get("bio_isaba"),
        "bio_asad": bios.get("bio_asad"),
        "bio_istiab": bios.get("bio_istiab"),
        "_teacher_ids": teachers,
        "_student_ids": students,
        "_critics": critics,
    }


# ---------------------------------------------------------------------------
# Cluster pages
# ---------------------------------------------------------------------------

_ARTICLE_RE = re.compile(
    r'<article class="narrator-hadith-cluster" data-cluster-id="(\d+)">(.*?)</article>', re.S
)
_TARAF_RE = re.compile(r'<h4 class="narrator-cluster-title arabic" dir="rtl" title="([^"]*)"')
_CLUSTER_LINK_RE = re.compile(r'<a class="narrator-cluster-link" href="([^"]+)">(.*?)</a>', re.S)


def parse_cluster_list(html: str) -> list[dict]:
    out = []
    for cluster_id, body in _ARTICLE_RE.findall(html):
        taraf = _TARAF_RE.search(body)
        out.append({
            "cluster_id": int(cluster_id),
            "taraf": unescape(taraf.group(1)).strip() if taraf else None,
            "links": [(href, _text(label)) for href, label in _CLUSTER_LINK_RE.findall(body)],
            "expandable": "narrator-cluster-expand" in body,
        })
    return out


def parse_cluster_links(html: str) -> list[tuple[str, str | None]]:
    return [(href, _text(label)) for href, label in _CLUSTER_LINK_RE.findall(html)]


# ---------------------------------------------------------------------------
# Import
# ---------------------------------------------------------------------------

TABLES = {
    # Columns sunnah.com's Narrators table has (per its website templates),
    # plus the English forms its pages print.
    "sunnah_narrators": """
        narrator_id INTEGER PRIMARY KEY, name TEXT, name_en TEXT, alt_name TEXT,
        alt_name_en TEXT, lineage TEXT, kunya TEXT, epithet TEXT, generation INTEGER,
        date_of_birth TEXT, death_year TEXT, gender TEXT, reliability_label TEXT,
        reliability_label_en TEXT, reliability_tier TEXT, ikhtilat INTEGER, tadlis INTEGER,
        profession TEXT, legal_school TEXT, residence TEXT, descriptor TEXT, nasab TEXT,
        in_bukhari INTEGER, in_muslim INTEGER, teachers TEXT, students TEXT,
        critic_opinions TEXT, narration_count INTEGER, bio_tahdheeb TEXT, bio_isaba TEXT,
        bio_asad TEXT, bio_istiab TEXT""",
    # sunnah.com's narrator_ahadith, one row per (hadith, chain position).
    # bhid/gk_collection_id are sunnah.com-internal ids no page shows: NULL.
    "sunnah_narrator_ahadith": """
        narrator_id INTEGER NOT NULL, bhid INTEGER, gk_collection_id INTEGER,
        cluster_id INTEGER REFERENCES sunnah_clusters(cluster_id),
        arabicURN INTEGER NOT NULL REFERENCES sunnah_hadith_refs(arabicURN),
        position INTEGER NOT NULL, name_as_written TEXT, name_canonical TEXT,
        hadith_id INTEGER REFERENCES hadith(id), hadith_key TEXT,
        PRIMARY KEY (arabicURN, position)""",
    "sunnah_clusters": """
        cluster_id INTEGER PRIMARY KEY, taraf TEXT, prominence_score REAL""",
    # A cluster's members, as listed on sunnah.com (Nine Books only).
    "sunnah_cluster_hadith": """
        cluster_id INTEGER NOT NULL REFERENCES sunnah_clusters(cluster_id),
        href TEXT NOT NULL, reference TEXT, arabicURN INTEGER,
        hadith_id INTEGER REFERENCES hadith(id), hadith_key TEXT,
        PRIMARY KEY (cluster_id, href)""",
    "sunnah_narrator_relations": """
        narrator_id INTEGER NOT NULL REFERENCES sunnah_narrators(narrator_id),
        relation TEXT NOT NULL, position INTEGER NOT NULL, other_narrator_id INTEGER NOT NULL,
        PRIMARY KEY (narrator_id, relation, position)""",
    "sunnah_narrator_critic_opinions": """
        narrator_id INTEGER NOT NULL REFERENCES sunnah_narrators(narrator_id),
        position INTEGER NOT NULL, critic_name TEXT, opinion TEXT,
        PRIMARY KEY (narrator_id, position)""",
    # Every hadith block on the Kitab pages, by sunnah.com's arabicURN.
    "sunnah_hadith_refs": """
        arabicURN INTEGER PRIMARY KEY, collection TEXT NOT NULL, kitab_source_id TEXT NOT NULL,
        reference TEXT, in_book_reference TEXT, english_translation_reference TEXT,
        usc_msa_reference TEXT, other_references TEXT,
        hadith_id INTEGER REFERENCES hadith(id), hadith_key TEXT, link_method TEXT""",
    "sunnah_hadith_grades": """
        arabicURN INTEGER NOT NULL REFERENCES sunnah_hadith_refs(arabicURN),
        position INTEGER NOT NULL, grade_en TEXT, graded_by_en TEXT, grade_ar TEXT,
        graded_by_ar TEXT, hadith_id INTEGER REFERENCES hadith(id), hadith_key TEXT,
        PRIMARY KEY (arabicURN, position)""",
    "sunnah_hadith_annotations": """
        arabicURN INTEGER NOT NULL REFERENCES sunnah_hadith_refs(arabicURN),
        position INTEGER NOT NULL, text TEXT NOT NULL,
        hadith_id INTEGER REFERENCES hadith(id), hadith_key TEXT,
        PRIMARY KEY (arabicURN, position)""",
    # surah is 1-based: sunnah.com's openquran(s, a, b) opens quran.com/<s+1>.
    "sunnah_quran_refs": """
        arabicURN INTEGER NOT NULL REFERENCES sunnah_hadith_refs(arabicURN),
        position INTEGER NOT NULL, surah INTEGER NOT NULL, ayah_from INTEGER NOT NULL,
        ayah_to INTEGER NOT NULL, text TEXT,
        hadith_id INTEGER REFERENCES hadith(id), hadith_key TEXT,
        PRIMARY KEY (arabicURN, position)""",
    # The text the original scrape cut short (its RAW_FORMAT 2 kept only the
    # first Arabic span): the page's whole Arabic, and the part after our
    # stored text — the compiler's own words after the hadith ("قال أبو
    # عيسى …", "قال أبو عبد الله …"). Only where our text is exactly the
    # page's opening. English where ours has none.
    "sunnah_hadith_text": """
        arabicURN INTEGER PRIMARY KEY REFERENCES sunnah_hadith_refs(arabicURN),
        arabic_full TEXT, arabic_after TEXT, english_full TEXT,
        hadith_id INTEGER NOT NULL REFERENCES hadith(id), hadith_key TEXT NOT NULL""",
}


def _text_after(page: str, ours: str) -> str | None:
    """What [page] says after [ours], when [ours] is exactly [page]'s
    opening — compared character for character, whitespace ignored. None
    when it isn't, or nothing follows."""
    target = [ch for ch in ours if not ch.isspace()]
    if not target:
        return None
    i = matched = 0
    while i < len(page) and matched < len(target):
        ch = page[i]
        if not ch.isspace():
            if ch != target[matched]:
                return None
            matched += 1
        i += 1
    if matched < len(target):
        return None
    # Drop the quote marks and stops that close the quoted matn.
    rest = page[i:].lstrip(' \u200f\u200e"\'.\u060c:\u061b')
    return rest.strip() or None

_KNOWN_REFERENCE_LABELS = {
    "Reference": "reference",
    "In-book reference": "in_book_reference",
    "English translation": "english_translation_reference",
    "USC-MSA web (English) reference": "usc_msa_reference",
}


def apply(conn: sqlite3.Connection) -> dict[str, dict]:
    c = conn.cursor()
    for table, body in TABLES.items():
        c.execute(f"DROP TABLE IF EXISTS {table}")
    for table, body in TABLES.items():
        c.execute(f"CREATE TABLE {table} ({body})")

    stats = {t: {"imported": 0, "linked": 0, "note": []} for t in TABLES}
    books = {slug: name for slug, name in c.execute("SELECT slug, name_en FROM hadith_books")}
    ours: dict[tuple[str, str], list[tuple]] = {}
    for row in c.execute(
        "SELECT b.slug, ch.source_id, h.id, h.hadith_key, h.reference, h.in_book_reference, h.arabic_text, "
        "h.translation_text "
        "FROM hadith h JOIN hadith_chapters ch ON ch.id = h.chapter_id JOIN hadith_books b ON b.id = h.book_id "
        "ORDER BY h.id"
    ):
        ours.setdefault((row[0], row[1]), []).append(row[2:])
    key_ids = {key: hid for hid, key in c.execute("SELECT id, hadith_key FROM hadith")}
    texts = {row[0]: (row[4], row[5]) for rows in ours.values() for row in rows}

    # ---- Kitab pages -------------------------------------------------------
    urn_to_key: dict[int, tuple[int, str]] = {}
    pages = 0
    unmatched_blocks = headings = 0
    for (slug, source_id), rows in sorted(ours.items(), key=lambda kv: kv[1][0][0]):
        page_path = _cache("kitab", slug, f"{source_id}.html.gz")
        if not os.path.exists(page_path):
            continue
        pages += 1
        used: set[int] = set()
        for block in parse_kitab(_read(page_path), slug):
            parsed = block["parsed"]
            link = (None, None, None)
            if parsed is not None:
                arabic = parsed["arabic_text"] or ""
                if (not parsed["english_text"] and BAAB_TITLE_AS_HADITH_RE.match(arabic)
                        and len(arabic) < 150):
                    headings += 1
                    continue
                reference = parsed["reference_label"] or (
                    f"{books[slug]} {parsed['in_book_reference'] or source_id}")
                for hid, key, ref, in_book, our_arabic, _our_english in rows:
                    if hid in used or ref != reference or in_book != parsed["in_book_reference"]:
                        continue
                    method = sunnah_schema._text_agrees(arabic, our_arabic)
                    if method is None:
                        # Same reference and in-book reference, and our
                        # (truncated) text is the page's opening word for
                        # word — too short for _text_agrees' 12-word floor.
                        ours_words = sunnah_schema._arabic_words(our_arabic)
                        page_words = sunnah_schema._arabic_words(arabic)
                        if len(ours_words) >= 8 and page_words[:len(ours_words)] == ours_words:
                            method = "prefix"
                    if method:
                        link = (hid, key, f"reference+{method}")
                        used.add(hid)
                    break
            hid, key, method = link
            if key is None:
                unmatched_blocks += 1
            else:
                urn_to_key[block["urn"]] = (hid, key)
            refs = block["references"]
            other = {k: v for k, v in refs.items() if k not in _KNOWN_REFERENCE_LABELS}
            values = {col: refs.get(label) for label, col in _KNOWN_REFERENCE_LABELS.items()}
            c.execute(
                "INSERT OR IGNORE INTO sunnah_hadith_refs VALUES (?,?,?,?,?,?,?,?,?,?,?)",
                (block["urn"], slug, source_id, values["reference"], values["in_book_reference"],
                 values["english_translation_reference"], values["usc_msa_reference"],
                 json.dumps(other, ensure_ascii=False) if other else None, hid, key, method),
            )
            for pos, n in enumerate(block["chain"], 1):
                c.execute(
                    "INSERT INTO sunnah_narrator_ahadith (narrator_id, arabicURN, position, "
                    "name_as_written, name_canonical, hadith_id, hadith_key) VALUES (?,?,?,?,?,?,?)",
                    (n["narrator_id"], block["urn"], pos, n["name_as_written"], n["name_canonical"], hid, key),
                )
            for pos, g in enumerate(block["grades"], 1):
                c.execute("INSERT INTO sunnah_hadith_grades VALUES (?,?,?,?,?,?,?,?)",
                          (block["urn"], pos, g["grade_en"], g["graded_by_en"], g["grade_ar"],
                           g["graded_by_ar"], hid, key))
            for pos, text in enumerate(block["annotations"], 1):
                c.execute("INSERT INTO sunnah_hadith_annotations VALUES (?,?,?,?,?)",
                          (block["urn"], pos, text, hid, key))
            for pos, qr in enumerate(block["quran"], 1):
                c.execute("INSERT INTO sunnah_quran_refs VALUES (?,?,?,?,?,?,?,?)",
                          (block["urn"], pos, qr["surah"], qr["ayah_from"], qr["ayah_to"], qr["text"], hid, key))
            if hid is not None and parsed is not None:
                our = texts[hid]
                after = _text_after(parsed["arabic_text"] or "", our[0] or "")
                english = parsed["english_text"] if not (our[1] or "").strip() else None
                if after or english:
                    c.execute(
                        "INSERT INTO sunnah_hadith_text VALUES (?,?,?,?,?,?)",
                        (block["urn"], parsed["arabic_text"] if after else None, after,
                         english, hid, key),
                    )
    stats["sunnah_hadith_refs"]["note"].append(
        f"{pages} Kitab pages; {headings} Baab headings skipped; {unmatched_blocks} blocks not matched to our rows")

    # ---- Narrators ---------------------------------------------------------
    narrator_ids = sorted({r[0] for r in c.execute("SELECT DISTINCT narrator_id FROM sunnah_narrator_ahadith")})
    missing_profiles = sum(not os.path.exists(_cache("narrator", f"{nid}.html.gz")) for nid in narrator_ids)
    # Every cached profile: the chain narrators, plus the teachers and
    # students they name (fetched by scrape_sunnah_meta.py's relations phase).
    profile_dir = _cache("narrator")
    profile_ids = sorted(
        int(f.split(".")[0]) for f in os.listdir(profile_dir) if f.endswith(".html.gz")
    ) if os.path.isdir(profile_dir) else []
    columns = [col.split()[0] for col in TABLES["sunnah_narrators"].split(",")]
    for nid in profile_ids:
        n = parse_narrator(_read(_cache("narrator", f"{nid}.html.gz")), nid)
        c.execute(f"INSERT INTO sunnah_narrators ({', '.join(columns)}) VALUES ({', '.join('?' * len(columns))})",
                  [n[col] for col in columns])
        for relation, ids in (("teacher", n["_teacher_ids"]), ("student", n["_student_ids"])):
            c.executemany("INSERT INTO sunnah_narrator_relations VALUES (?,?,?,?)",
                          [(nid, relation, i, other) for i, other in enumerate(ids, 1)])
        c.executemany("INSERT INTO sunnah_narrator_critic_opinions VALUES (?,?,?,?)",
                      [(nid, i, op["name"], op["opinion"]) for i, op in enumerate(n["_critics"], 1)])
    stats["sunnah_narrators"]["note"].append(
        f"{len(narrator_ids)} narrators in chains ({missing_profiles} without a profile page); "
        f"{len(profile_ids)} profiles in all")

    # ---- Clusters ----------------------------------------------------------
    members: dict[int, dict[str, str | None]] = {}
    tarafs: dict[int, str | None] = {}
    narrator_cluster: list[tuple[int, int, str]] = []
    for nid in narrator_ids:
        directory = _cache("narrator_hadith", str(nid))
        if not os.path.isdir(directory):
            continue
        lists = sorted((f for f in os.listdir(directory) if f.startswith("list-")),
                       key=lambda f: int(f[5:].split(".")[0]))
        for list_file in lists:
            for cluster in parse_cluster_list(_read(os.path.join(directory, list_file))):
                cid = cluster["cluster_id"]
                tarafs.setdefault(cid, cluster["taraf"])
                links = cluster["links"]
                expanded = os.path.join(directory, f"cluster-{cid}.html.gz")
                if os.path.exists(expanded):
                    links = parse_cluster_links(_read(expanded))
                for href, label in links:
                    members.setdefault(cid, {}).setdefault(href, label)
                    narrator_cluster.append((nid, cid, href))
    for cid in sorted(tarafs):
        c.execute("INSERT INTO sunnah_clusters VALUES (?,?,NULL)", (cid, tarafs[cid]))
    unresolved = 0
    href_key: dict[str, tuple[int | None, str | None, int | None]] = {}
    for cid in sorted(members):
        for href, label in sorted(members[cid].items()):
            hid = key = urn = None
            if m := re.fullmatch(r"/urn/(\d+)", href):
                urn = int(m.group(1))
                if urn in urn_to_key:
                    hid, key = urn_to_key[urn]
            elif m := re.fullmatch(r"/([a-z]+:[^/?#]+)", href):
                if m.group(1) in key_ids:
                    key, hid = m.group(1), key_ids[m.group(1)]
                else:
                    # Not verbatim one of our keys ("4353" of a combined
                    # "4353, 4354", a shared number): the permalink page's own
                    # hadith block says which hadith it is — linked only when
                    # it shows exactly one, whose URN we matched.
                    permalink = _cache("permalink", re.sub(r"[^a-z0-9]+", "_", href[1:]) + ".html.gz")
                    if os.path.exists(permalink):
                        urns = {int(u) for u, _ in _BLOCK_RE.findall(_read(permalink))}
                        if len(urns) == 1 and (only := urns.pop()) in urn_to_key:
                            urn = only
                            hid, key = urn_to_key[only]
            if key is None:
                unresolved += 1
            href_key[href] = (hid, key, urn)
            c.execute("INSERT INTO sunnah_cluster_hadith VALUES (?,?,?,?,?,?)", (cid, href, label, urn, hid, key))
    stats["sunnah_cluster_hadith"]["note"].append(f"{unresolved} member links not resolvable to one of our hadith")
    # narrator_ahadith.cluster_id: the cluster sunnah.com lists that hadith
    # under on that narrator's own page.
    conflicts = 0
    assigned: dict[tuple[int, str], int] = {}
    for nid, cid, href in narrator_cluster:
        key = href_key[href][1]
        if key is None:
            continue
        previous = assigned.setdefault((nid, key), cid)
        if previous != cid:
            conflicts += 1
    # Indexes first: the UPDATE below runs once per (narrator, hadith) pair.
    c.execute("CREATE INDEX idx_sunnah_na_key ON sunnah_narrator_ahadith(hadith_key, position)")
    c.execute("CREATE INDEX idx_sunnah_na_narrator ON sunnah_narrator_ahadith(narrator_id)")
    c.execute("CREATE INDEX idx_sunnah_na_cluster ON sunnah_narrator_ahadith(cluster_id)")
    c.execute("CREATE INDEX idx_sunnah_ch_key ON sunnah_cluster_hadith(hadith_key)")
    c.execute("CREATE INDEX idx_sunnah_refs_key ON sunnah_hadith_refs(hadith_key)")
    c.execute("CREATE INDEX idx_sunnah_grades_key ON sunnah_hadith_grades(hadith_key)")
    c.execute("CREATE INDEX idx_sunnah_quran_key ON sunnah_quran_refs(hadith_key)")
    c.execute("CREATE INDEX idx_sunnah_text_key ON sunnah_hadith_text(hadith_key)")
    c.executemany("UPDATE sunnah_narrator_ahadith SET cluster_id = ? WHERE narrator_id = ? AND hadith_key = ?",
                  [(cid, nid, key) for (nid, key), cid in sorted(assigned.items())])
    if conflicts:
        stats["sunnah_narrator_ahadith"]["note"].append(f"{conflicts} (narrator, hadith) pairs listed under two clusters")

    for table in TABLES:
        stats[table]["imported"] = c.execute(f"SELECT count(*) FROM {table}").fetchone()[0]
        has_key = any(r[1] == "hadith_key" for r in c.execute(f"PRAGMA table_info({table})"))
        stats[table]["linked"] = (c.execute(f"SELECT count(*) FROM {table} WHERE hadith_key IS NOT NULL").fetchone()[0]
                                  if has_key else stats[table]["imported"])
        stats[table]["note"] = "; ".join(stats[table]["note"]) or None

    return stats


def validate(conn: sqlite3.Connection) -> list[str]:
    problems = []
    q = lambda sql: conn.execute(sql).fetchone()[0]  # noqa: E731
    for table in ("sunnah_narrator_ahadith", "sunnah_cluster_hadith", "sunnah_hadith_refs",
                  "sunnah_hadith_grades", "sunnah_hadith_annotations", "sunnah_quran_refs", "sunnah_hadith_text"):
        if q(f"SELECT count(*) FROM {table} t LEFT JOIN hadith h ON h.id = t.hadith_id "
             f"WHERE t.hadith_key IS NOT NULL AND (h.id IS NULL OR h.hadith_key != t.hadith_key)"):
            problems.append(f"{table}: hadith_id/hadith_key disagree")
        if q(f"SELECT count(*) FROM {table} WHERE (hadith_id IS NULL) != (hadith_key IS NULL)"):
            problems.append(f"{table}: half-written link")
    checks = {
        "a hadith linked from two Kitab blocks":
            "SELECT count(hadith_key) - count(DISTINCT hadith_key) FROM sunnah_hadith_refs",
        "a chain row's hadith disagrees with its block's":
            "SELECT count(*) FROM sunnah_narrator_ahadith n JOIN sunnah_hadith_refs r USING (arabicURN) "
            "WHERE n.hadith_key IS NOT r.hadith_key",
        "chain positions not 1..n":
            "SELECT count(*) FROM (SELECT arabicURN FROM sunnah_narrator_ahadith GROUP BY arabicURN "
            "HAVING max(position) != count(*) OR min(position) != 1)",
        "a chain row whose block is missing":
            "SELECT count(*) FROM sunnah_narrator_ahadith n LEFT JOIN sunnah_hadith_refs r USING (arabicURN) "
            "WHERE r.arabicURN IS NULL",
        "a cluster member whose cluster is missing":
            "SELECT count(*) FROM sunnah_cluster_hadith m LEFT JOIN sunnah_clusters c USING (cluster_id) "
            "WHERE c.cluster_id IS NULL",
        "a chain row pointing at a missing cluster":
            "SELECT count(*) FROM sunnah_narrator_ahadith n LEFT JOIN sunnah_clusters c USING (cluster_id) "
            "WHERE n.cluster_id IS NOT NULL AND c.cluster_id IS NULL",
        "a chain row's cluster that does not list its hadith":
            "SELECT count(*) FROM sunnah_narrator_ahadith n WHERE n.cluster_id IS NOT NULL AND NOT EXISTS "
            "(SELECT 1 FROM sunnah_cluster_hadith m WHERE m.cluster_id = n.cluster_id AND m.hadith_key = n.hadith_key)",
        "a /urn/ member resolved to a hadith other than that URN's block":
            "SELECT count(*) FROM sunnah_cluster_hadith m JOIN sunnah_hadith_refs r ON r.arabicURN = m.arabicURN "
            "WHERE m.hadith_key IS NOT r.hadith_key",
        "relations/critics of a narrator with no profile":
            "SELECT (SELECT count(*) FROM sunnah_narrator_relations x LEFT JOIN sunnah_narrators n USING (narrator_id) "
            "WHERE n.narrator_id IS NULL) + (SELECT count(*) FROM sunnah_narrator_critic_opinions x "
            "LEFT JOIN sunnah_narrators n USING (narrator_id) WHERE n.narrator_id IS NULL)",
        "quran reference with an impossible surah":
            "SELECT count(*) FROM sunnah_quran_refs WHERE surah NOT BETWEEN 1 AND 114",
    }
    for label, sql in checks.items():
        if q(sql):
            problems.append(label)
    return problems
