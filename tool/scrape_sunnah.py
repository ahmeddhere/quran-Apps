"""Scrapes the Nine Books (Kutub al-Tis'ah) from sunnah.com — the Hadith
feature's one source of truth. Run `tool/build_hadith_db.py` afterwards to
turn the fetched data into `assets/hadith.db`; the app itself never talks to
sunnah.com — this is a fetch artifact, not a bundled asset, the same
relationship `tool/import_hisnmuslim.py` has to `tool/adhkar_raw.json`.

sunnah.com has no public API (its old developer API no longer issues new
keys), so this reads the same HTML pages a browser would, at a deliberately
slow pace — see REQUEST_DELAY_SECONDS. `robots.txt` at the time of writing
allows crawling everything except `/selectiondata/*`, which this script
never touches.

Output layout, one file per (book, chapter) so a run can be interrupted and
resumed without re-fetching anything already on disk:

    tool/hadith_raw/<book_slug>/_chapters.json   — that book's chapter list
    tool/hadith_raw/<book_slug>/<source_id>.json — that chapter's Baabs and
                                                    hadiths (`source_id` is
                                                    the Kitab's sunnah.com
                                                    path: `1`, `35b`,
                                                    `introduction`)
    tool/hadith_raw/_failed.json                  — (book, chapter) pairs
                                                      that failed every retry

Usage:
    python tool/scrape_sunnah.py                  # fetch every book
    python tool/scrape_sunnah.py --only bukhari    # fetch one book
    python tool/scrape_sunnah.py --only bukhari --limit-chapters 3
    python tool/scrape_sunnah.py --verify          # report gaps, fetch nothing
    python tool/scrape_sunnah.py --retry-failed     # retry only _failed.json entries

Nothing here overwrites a chapter file that already exists — rerun after a
crash, a rate-limit block, or a network drop and it picks up where it left
off. `--verify` is what a build should run before trusting the data is
complete; `tool/build_hadith_db.py` runs it automatically and refuses to
build on a gap.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
from html import unescape

RAW_DIR = "tool/hadith_raw"
FAILED_PATH = f"{RAW_DIR}/_failed.json"

BASE_URL = "https://sunnah.com"
USER_AGENT = (
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
    "(KHTML, like Gecko) Chrome/120.0 Safari/537.36"
)

# Seconds between requests — slow enough to be a polite, single-threaded
# crawl rather than a load test. The full nine-book run takes hours at this
# pace; that is the intended trade-off, not a bug to speed past.
REQUEST_DELAY_SECONDS = 1.5
MAX_ATTEMPTS = 5
# Exponential backoff, in seconds, before each retry after the 1st attempt.
RETRY_BACKOFF = (2, 5, 15, 40)

# The Nine Books, in the traditional Kutub al-Tis'ah order. `slug` is
# sunnah.com's own collection path (`sunnah.com/<slug>`); names are read
# straight off sunnah.com's homepage collection cards.
BOOKS = [
    {"slug": "bukhari", "name_en": "Sahih al-Bukhari", "name_ar": "صحيح البخاري"},
    {"slug": "muslim", "name_en": "Sahih Muslim", "name_ar": "صحيح مسلم"},
    {"slug": "nasai", "name_en": "Sunan an-Nasa'i", "name_ar": "سنن النسائي"},
    {"slug": "abudawud", "name_en": "Sunan Abi Dawud", "name_ar": "سنن أبي داود"},
    {"slug": "tirmidhi", "name_en": "Jami` at-Tirmidhi", "name_ar": "جامع الترمذي"},
    {"slug": "ibnmajah", "name_en": "Sunan Ibn Majah", "name_ar": "سنن ابن ماجه"},
    {"slug": "malik", "name_en": "Muwatta Malik", "name_ar": "موطأ مالك"},
    {"slug": "ahmad", "name_en": "Musnad Ahmad", "name_ar": "مسند أحمد"},
    {"slug": "darimi", "name_en": "Sunan ad-Darimi", "name_ar": "سنن الدارمي"},
]

# `source_id` is the Kitab's own path segment on sunnah.com — usually its
# number, but not always: `/muslim/introduction`, `/ibnmajah/introduction`,
# `/darimi/introduction` (whose `obi` id is negative and number label empty)
# and `/nasai/35b` (labelled "35b"). Matching only `\d+` here once silently
# dropped those four Kitabs (1,089 hadith).
CHAPTER_BLOCK_RE = re.compile(
    r'<div class="book_title title" id="obi-?\d+">\s*'
    r'<a href="/(?P<slug>[a-z]+)/(?P<source_id>[0-9a-z]+)">\s*'
    r'<div class="book_number title_number">(?P<label>[^<]*)</div>'
    r'<div class="english english_book_name">(?P<name_en>.*?)</div>'
    r'<div class="arabic arabic_book_name">(?P<name_ar>.*?)</div>',
    re.DOTALL,
)

HADITH_BLOCK_RE = re.compile(
    r'<div class="actualHadithContainer[^"]*"[^>]*>(?P<body>.*?)'
    r'<!-- end actual hadith container -->',
    re.DOTALL,
)
NARRATOR_RE = re.compile(
    r'<div class=hadith_narrated>(?P<text>.*?)</div>', re.DOTALL
)
ENGLISH_TEXT_RE = re.compile(
    r'<div class=text_details>(?P<text>.*?)</div>\s*(?:<div class=clear>|</div></div><div class="arabic)',
    re.DOTALL,
)
# A few classes carry a trailing " arabic" modifier in some books' markup
# (e.g. Malik: `class="arabic_sanad arabic"`) and not others (Bukhari:
# `class="arabic_sanad"`) — `[^"]*` absorbs either.
ARABIC_SANAD_RE = re.compile(
    r'<span class="arabic_sanad[^"]*">(?P<text>.*?)</span>', re.DOTALL
)
ARABIC_MATN_RE = re.compile(
    r'<span class="arabic_text_details[^"]*">(?P<text>.*?)</span>', re.DOTALL
)
ARABIC_FULL_RE = re.compile(
    r'<div class="arabic_hadith_full arabic">(?P<text>.*?)</div>\s*</div>',
    re.DOTALL,
)
# The usual format (Bukhari, Muslim, Abu Dawud, Tirmidhi, Nasa'i, Ibn Majah,
# Ahmad, Darimi): a "Reference" row linking `/<slug>:<n>`, `<n>` being that
# hadith's number within the whole collection. `<n>` sometimes carries a
# trailing letter (`/muslim:8b`) — Sahih Muslim in particular numbers
# chained variant narrations of the same hadith `8a`, `8b`, `8c`... — kept
# in the matched href but not in the captured `number` group, which stays
# a plain int (the base hadith number; the letter survives in `label`,
# the link's own display text, e.g. "Sahih Muslim 8b").
REFERENCE_RE = re.compile(
    r'<b>Reference</b></td><td>&nbsp;:&nbsp;<a href="/[a-z]+:(?P<number>\d+)[a-z]?">'
    r'(?P<label>[^<]*)</a>',
)
IN_BOOK_REF_RE = re.compile(
    r'In-book reference</td><td>&nbsp;:&nbsp;(?P<text>[^<]*)<',
)
# Muwatta Malik and Sunan ad-Darimi carry no per-collection "Reference" row
# at all — only an in-chapter row under one of these two labels (the
# in-book "Book X, Hadith Y") and either a 3-segment share-link permalink
# `/malik/<chapter>/<n>` (Malik, `<n>` being the hadith's number *within
# that chapter*) or a global urn `/urn/<id>` (Darimi, not a usable per-book
# number at all — the trailing digits of the reference text itself are
# used instead, see parse_hadiths).
ALT_IN_BOOK_REF_RE = re.compile(
    r'(?:Arabic/English book reference|Arabic reference)'
    r'</td><td>&nbsp;:(?:&nbsp;)?\s*(?P<text>[^<]*)<',
)
SHARE_LINK_RE = re.compile(r"share\(this, '/[a-z]+/\d+/(?P<number>\d+)'\)")
TRAILING_NUMBER_RE = re.compile(r"(\d+)\s*$")
GRADE_RE = re.compile(
    r'<td class=english_grade width="36%">&nbsp;(?P<text>.*?)</td>', re.DOTALL
)

TAG_RE = re.compile(r"<[^>]+>")
WHITESPACE_RE = re.compile(r"[ \t\r\n]+")


def strip_tags(html_fragment: str) -> str:
    """Plain text from an HTML fragment: tags dropped, entities decoded,
    whitespace collapsed. Good enough for narrator/body text that sunnah.com
    only ever nests with `<p>`, `<a>` and `<span>`."""
    text = TAG_RE.sub(" ", html_fragment)
    text = unescape(text)
    return WHITESPACE_RE.sub(" ", text).strip()


def fetch(url: str) -> str:
    """GETs [url] with a browser-like header set (sunnah.com 403s a bare
    default User-Agent) and retries transient failures with backoff. Raises
    on a 404 immediately — that's not transient, and after MAX_ATTEMPTS on
    anything else."""
    request = urllib.request.Request(
        url,
        headers={
            "User-Agent": USER_AGENT,
            "Accept": "text/html,application/xhtml+xml",
            "Accept-Language": "en-US,en;q=0.9",
            "Referer": BASE_URL + "/",
        },
    )
    last_error: Exception | None = None
    for attempt in range(MAX_ATTEMPTS):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                return response.read().decode("utf-8", errors="replace")
        except urllib.error.HTTPError as error:
            if error.code == 404:
                raise
            last_error = error
        except OSError as error:  # URLError, timeouts, SSL EOFs, connection resets
            last_error = error
        if attempt < MAX_ATTEMPTS - 1:
            delay = RETRY_BACKOFF[min(attempt, len(RETRY_BACKOFF) - 1)]
            print(f"    retry {attempt + 1}/{MAX_ATTEMPTS - 1} for {url} "
                  f"after {last_error} — waiting {delay}s")
            time.sleep(delay)
    raise RuntimeError(f"failed to fetch {url} after {MAX_ATTEMPTS} attempts: {last_error}")


def chapter_number_for(source_id: str) -> int:
    """The integer `hadith_chapters.chapter_number` for a Kitab path segment:
    the number itself, its numeric prefix for a split Kitab (`35b` → 35,
    shown after Kitab 35 — order comes from page position, not this), and
    0 for an introduction (Muqaddimah), which sunnah.com lists first."""
    digits = re.match(r"\d+", source_id)
    return int(digits.group(0)) if digits else 0


def parse_chapters(html: str, slug: str) -> list[dict]:
    chapters = []
    for match in CHAPTER_BLOCK_RE.finditer(html):
        if match.group("slug") != slug:
            continue
        source_id = match.group("source_id")
        chapters.append(
            {
                "source_id": source_id,
                "chapter_number": chapter_number_for(source_id),
                "title_en": strip_tags(match.group("name_en")),
                "title_ar": strip_tags(match.group("name_ar")),
            }
        )
    return chapters


# A Baab (باب) heading inside a Kitab page — sunnah.com's "Chapter: …"
# sub-heading that the hadith under it belong to, e.g. Bukhari 1's
# "(1) باب كَيْفَ كَانَ بَدْءُ الْوَحْىِ". Only six collections mark these
# up (Bukhari, Muslim, Abu Dawud, Tirmidhi, Nasa'i, Ibn Majah); Malik, Ahmad
# and Darimi pages carry none, and none is invented for them.
BAAB_START_RE = re.compile(r"<div class=chapter>")
BAAB_NUMBER_RE = re.compile(r"<div class=echapno>(?P<text>.*?)</div>", re.DOTALL)
BAAB_EN_RE = re.compile(r"<div class=englishchapter>(?P<text>.*?)</div>", re.DOTALL)
BAAB_AR_RE = re.compile(r'<div class="arabicchapter arabic">(?P<text>.*?)</div>', re.DOTALL)
# The Baab's own lead-in text (al-Bukhari's tarjama verses/athar, Muslim's
# Introduction prose) between its heading and its first hadith.
BAAB_INTRO_EN_RE = re.compile(r'<div class="echapintro">(?P<text>.*?)</div>', re.DOTALL)
BAAB_INTRO_AR_RE = re.compile(r'<div class="arabic achapintro">(?P<text>.*?)</div>', re.DOTALL)
# Muwatta Malik has no Baab markup, but one Kitab (42) emits its Baab titles
# as text-only "hadith" entries — Arabic "باب …", no English. Those are
# headings, not hadith; recognised by this shape and kept as Baabs.
BAAB_TITLE_AS_HADITH_RE = re.compile(r"^\s*بَ?ا?بُ?\s")
# Bukhari-style header line — "Narrated 'Umar bin Al-Khattab:" — is just
# the narrator's name. Every other collection's `hadith_narrated` block is
# instead the opening clause of the translation itself ("Anas b. Malik
# reported:", "It was narrated from Abu Hurairah that the Prophet (ﷺ)
# said:"), cut off from the rest at its first colon.
NARRATED_HEADER_RE = re.compile(r"^Narrated\s*:?\s*(?P<name>.+?)\s*:?\s*$", re.DOTALL)
# Narrator names read verbatim off such an opening clause; when neither
# pattern matches cleanly the narrator is left empty, never guessed.
LEAD_IN_NARRATOR_RES = (
    re.compile(
        r"^It (?:is|was) (?:narrated|reported) (?:on the authority of|from) "
        r"(?P<name>[^,:;\"“”]{2,60}?)\s*"
        r"(?: that\b| who\b| with\b| said\b| says\b| reported\b| narrated\b|,|:)"
    ),
    re.compile(
        r"^(?:It (?:is|was) (?:narrated|reported) that )?"
        r"(?P<name>[^,:;\"“”]{2,60}?)\s+"
        r"(?:\(may Allah be pleased with (?:him|her|them|both of them)\)\s+)?"
        # "X narrated to us/me" opens a chain (Muslim's Introduction): X is
        # the compiler's own teacher, not the hadith's narrator.
        r"(?:reported|narrated|related|said|says|reports|narrates)\b(?! to (?:us|me)\b)"
    ),
)
_NAME_STOPWORDS = re.compile(
    r"\b(?:that|the Messenger|the Prophet|Allah's|heard|related to me|asked|came|"
    r"who|from his|he|narrators?|chain|tradition|above)\b"
)
# A "Narrated …:" header whose text is really a sentence — sunnah.com puts
# a clause there now and then ("Narrated Hudhaifa that he saw a person
# bowing…", "Narrated It was narrated that Abu Hurairah said:", or just
# "Narrated :"). Such a header is handled like an opening clause instead.
_SENTENCE_LIKE_HEADER_RE = re.compile(
    # Case-sensitive on purpose: "Said bin Jubair" is a name, "said" a verb.
    r"^\W*$|[\"“”]|\b(?:[Tt]hat|said|says|reported|narrated|related|heard|who)\b"
)


def narrator_from_lead_in(lead_in: str) -> str | None:
    for pattern in LEAD_IN_NARRATOR_RES:
        match = pattern.match(lead_in)
        if match is None:
            continue
        name = match.group("name").strip()
        if _NAME_STOPWORDS.search(name):
            return None
        return name
    return None


def _baab_at(html: str, start: int, end: int) -> dict:
    segment = html[start:end]

    def grab(pattern):
        match = pattern.search(segment)
        text = strip_tags(match.group("text")) if match else ""
        return text or None

    title_en = grab(BAAB_EN_RE)
    if title_en is not None:
        title_en = re.sub(r"^Chapter\s*:?\s*", "", title_en).strip() or None
    number = grab(BAAB_NUMBER_RE)
    if number is not None:
        number = number.strip("() ") or None
    return {
        "number": number,
        "title_ar": grab(BAAB_AR_RE),
        "title_en": title_en,
        "intro_ar": grab(BAAB_INTRO_AR_RE),
        "intro_en": grab(BAAB_INTRO_EN_RE),
    }


def parse_hadiths(html: str, slug: str, chapter_number: int) -> dict:
    """One Kitab page → {"baabs": [...], "hadiths": [...]}, each hadith's
    `baab_index` pointing into `baabs` (None before the page's first Baab
    heading, or on a page with none). Baabs with no hadith under them are
    kept — al-Bukhari has many title-only Baabs."""
    hadith_blocks = list(HADITH_BLOCK_RE.finditer(html))
    baab_starts = [m.start() for m in BAAB_START_RE.finditer(html)]
    boundaries = sorted(baab_starts + [b.start() for b in hadith_blocks] + [len(html)])

    events: list[tuple[int, object]] = [(pos, None) for pos in baab_starts]
    events += [(block.start(), block) for block in hadith_blocks]
    events.sort(key=lambda event: event[0])

    baabs: list[dict] = []
    hadiths: list[dict] = []
    current_baab: int | None = None
    for pos, block in events:
        if block is None:
            end = next(b for b in boundaries if b > pos)
            baabs.append(_baab_at(html, pos, end))
            current_baab = len(baabs) - 1
            continue
        hadith = _parse_hadith_block(block.group("body"), slug)
        if hadith is None:
            continue
        arabic = hadith["arabic_text"] or ""
        if (
            not hadith["english_text"]
            and BAAB_TITLE_AS_HADITH_RE.match(arabic)
            and len(arabic) < 150
        ):
            baabs.append(
                {"number": None, "title_ar": arabic, "title_en": None,
                 "intro_ar": None, "intro_en": None}
            )
            current_baab = len(baabs) - 1
            continue
        hadith["baab_index"] = current_baab
        hadiths.append(hadith)
    return {"baabs": baabs, "hadiths": hadiths}


def _parse_hadith_block(body: str, slug: str) -> dict | None:
    reference = REFERENCE_RE.search(body)
    in_book_match = IN_BOOK_REF_RE.search(body)
    if reference is not None:
        hadith_number = int(reference.group("number"))
        reference_label = strip_tags(reference.group("label"))
        in_book_reference = strip_tags(in_book_match.group("text")) if in_book_match else None
    else:
        reference_label = None
        alt_in_book = ALT_IN_BOOK_REF_RE.search(body)
        share_link = SHARE_LINK_RE.search(body)
        if alt_in_book is not None or share_link is not None:
            # Malik/Darimi-style block — see ALT_IN_BOOK_REF_RE/SHARE_LINK_RE.
            in_book_reference = strip_tags(alt_in_book.group("text")) if alt_in_book else None
            if share_link is not None:
                hadith_number = int(share_link.group("number"))
            else:
                # Darimi: no per-chapter number anywhere but the trailing
                # digits of the in-book reference text itself.
                trailing = TRAILING_NUMBER_RE.search(in_book_reference or "")
                hadith_number = int(trailing.group(1)) if trailing else None
        elif in_book_match is not None:
            # A real entry sunnah.com gives no collection number — mostly
            # unnumbered variant chains (Muslim's Introduction narrations
            # 8–91, Bukhari 76:29, …). Kept with its in-book reference only;
            # dropping these once silently lost 28 hadith.
            in_book_reference = strip_tags(in_book_match.group("text"))
            hadith_number = None
        else:
            # Not a real hadith entry — sunnah.com occasionally wraps intro
            # text in the same container markup.
            return None

    narrated_match = NARRATOR_RE.search(body)
    lead_in = strip_tags(narrated_match.group("text")) if narrated_match else ""

    english_match = ENGLISH_TEXT_RE.search(body)
    english_text = strip_tags(english_match.group("text")) if english_match else ""

    header = NARRATED_HEADER_RE.match(lead_in) if lead_in else None
    # A stray closing quote after the name ("Narrated Hakim bin Hizam\":")
    # is sunnah.com markup noise, not part of the name.
    header_name = header.group("name").strip().rstrip("\"”") if header else ""
    if header is not None and not _SENTENCE_LIKE_HEADER_RE.search(header_name):
        narrator = header_name
    elif lead_in:
        if header is not None:
            # Drop the "Narrated" label, keep the clause (and its colon).
            rest = re.sub(r"^Narrated\s*", "", lead_in)
            lead_in = rest if rest.strip(" :") else ""
        # The opening clause is part of the translation — put it back
        # rather than leave the translation starting mid-sentence.
        english_text = f"{lead_in} {english_text}".strip()
        # Malik's clauses open with the riwaya formula ("Yahya related to me
        # from Malik from …"), whose first name is the Muwatta's transmitter,
        # not the hadith's narrator — so no name is read off them.
        narrator = None if slug == "malik" else narrator_from_lead_in(lead_in)
    else:
        narrator = None

    # The whole arabic_hadith_full block, every span in it, in page order.
    # Reading only the first arabic_sanad / arabic_text_details span (as
    # format 2 did) silently dropped the rest of the hadith wherever
    # sunnah.com splits it across several spans — Sahih al-Bukhari 4854's
    # whole matn, Quran verses and all, sits in a *second* arabic_sanad span.
    full_match = ARABIC_FULL_RE.search(body)
    if full_match:
        arabic_text = strip_tags(full_match.group("text"))
    else:
        arabic_parts = [
            strip_tags(m.group("text"))
            for m in sorted(
                [*ARABIC_SANAD_RE.finditer(body), *ARABIC_MATN_RE.finditer(body)],
                key=lambda m: m.start(),
            )
        ]
        arabic_text = " ".join(part for part in arabic_parts if part)

    if not english_text and not arabic_text:
        # Neither text landed — not a real hadith entry.
        return None

    grade_match = GRADE_RE.search(body)

    return {
        "hadith_number": hadith_number,
        "reference_label": reference_label,
        "in_book_reference": in_book_reference,
        "narrator": narrator or None,
        "english_text": english_text or None,
        "arabic_text": arabic_text or None,
        "grade": strip_tags(grade_match.group("text")) if grade_match else None,
    }


def load_json(path: str, default):
    if not os.path.exists(path):
        return default
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)


def save_json(path: str, data) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)


def record_failure(failed: dict, slug: str, source_id: str, error: str) -> None:
    failed.setdefault(slug, {})[source_id] = error
    save_json(FAILED_PATH, failed)


def clear_failure(failed: dict, slug: str, source_id: str) -> None:
    if slug in failed and source_id in failed[slug]:
        del failed[slug][source_id]
        if not failed[slug]:
            del failed[slug]
        save_json(FAILED_PATH, failed)


# Bumped whenever a chapter file's shape changes; files of an older format
# are re-fetched rather than trusted. 2 = {"format", "baabs", "hadiths"}
# with Baab headings, in-book-only entries and full English lead-ins.
# The bundled data is format 2, fetched before parse_hadith read the whole
# Arabic block (format 2 kept only the first span, truncating the Arabic of
# thousands of hadith). sunnah.com's terms (/about §8) do not permit
# scraping: refresh the data through their API, not by re-running this.
RAW_FORMAT = 2


def chapter_path(slug: str, source_id: str) -> str:
    return f"{RAW_DIR}/{slug}/{source_id}.json"


def is_current(path: str) -> bool:
    data = load_json(path, None)
    return isinstance(data, dict) and data.get("format") == RAW_FORMAT


def load_chapter_list(slug: str) -> list[dict] | None:
    """The cached chapter list, or None when absent or written before
    `source_id` existed (which also means it is missing non-numeric
    Kitabs such as `/muslim/introduction`)."""
    chapters = load_json(f"{RAW_DIR}/{slug}/_chapters.json", None)
    if chapters is None or any("source_id" not in c for c in chapters):
        return None
    return chapters


def fetch_chapter(slug: str, source_id: str, failed: dict) -> None:
    try:
        html = fetch(f"{BASE_URL}/{slug}/{source_id}")
        page = parse_hadiths(html, slug, chapter_number_for(source_id))
        if not page["hadiths"]:
            raise RuntimeError("0 hadiths parsed — page structure may have changed")
        save_json(chapter_path(slug, source_id), {"format": RAW_FORMAT, **page})
        clear_failure(failed, slug, source_id)
        print(f"    {len(page['hadiths'])} hadiths, {len(page['baabs'])} baabs")
    except Exception as error:  # noqa: BLE001 - recorded, not fatal to the run
        print(f"    FAILED: {error}")
        record_failure(failed, slug, source_id, str(error))
    time.sleep(REQUEST_DELAY_SECONDS)


def scrape_book(slug: str, limit_chapters: int | None, failed: dict) -> None:
    chapters_path = f"{RAW_DIR}/{slug}/_chapters.json"
    chapters = load_chapter_list(slug)
    if chapters is None:
        print(f"[{slug}] fetching chapter list...")
        html = fetch(f"{BASE_URL}/{slug}")
        time.sleep(REQUEST_DELAY_SECONDS)
        chapters = parse_chapters(html, slug)
        if not chapters:
            raise RuntimeError(f"[{slug}] no chapters parsed — page structure may have changed")
        save_json(chapters_path, chapters)
        print(f"[{slug}] {len(chapters)} chapters")
    else:
        print(f"[{slug}] {len(chapters)} chapters (cached)")

    if limit_chapters is not None:
        chapters = chapters[:limit_chapters]

    for chapter in chapters:
        source_id = chapter["source_id"]
        if is_current(chapter_path(slug, source_id)):
            continue
        print(f"[{slug}] fetching chapter {source_id} ({chapter['title_en']})...")
        fetch_chapter(slug, source_id, failed)


def verify() -> bool:
    """Reports exactly which (book, chapter) pairs are missing, stale or
    recorded as failed. Returns True iff the fetched set is complete and
    current for every book under BOOKS."""
    failed = load_json(FAILED_PATH, {})
    complete = True
    for book in BOOKS:
        slug = book["slug"]
        chapters = load_chapter_list(slug)
        if chapters is None:
            print(f"[{slug}] MISSING chapter list — not fetched yet (or pre-source_id)")
            complete = False
            continue

        missing = [
            c["source_id"] for c in chapters
            if not is_current(chapter_path(slug, c["source_id"]))
        ]
        book_failed = failed.get(slug, {})
        if missing or book_failed:
            complete = False
            print(
                f"[{slug}] incomplete: {len(missing)}/{len(chapters)} chapters "
                f"missing or stale, {len(book_failed)} recorded failures"
            )
        else:
            print(f"[{slug}] complete: {len(chapters)} chapters")

    return complete


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--only", help="scrape a single book slug (e.g. bukhari)")
    parser.add_argument(
        "--limit-chapters", type=int, default=None,
        help="only fetch the first N chapters of each book (for a quick trial run)",
    )
    parser.add_argument(
        "--verify", action="store_true",
        help="report what's missing/failed and exit; fetches nothing",
    )
    parser.add_argument(
        "--retry-failed", action="store_true",
        help="retry only the (book, chapter) pairs recorded in _failed.json",
    )
    args = parser.parse_args()

    if args.verify:
        ok = verify()
        sys.exit(0 if ok else 1)

    books = [b for b in BOOKS if b["slug"] == args.only] if args.only else BOOKS
    if args.only and not books:
        print(f"unknown book slug: {args.only!r}", file=sys.stderr)
        sys.exit(1)

    failed = load_json(FAILED_PATH, {})

    if args.retry_failed:
        for slug, chapters in list(failed.items()):
            for source_id in list(chapters):
                if is_current(chapter_path(slug, source_id)):
                    clear_failure(failed, slug, source_id)
                    continue
                print(f"[{slug}] retrying chapter {source_id}...")
                fetch_chapter(slug, source_id, failed)
        return

    for book in books:
        scrape_book(book["slug"], args.limit_chapters, failed)

    print()
    verify()


if __name__ == "__main__":
    try:
        main()
    except Exception as error:  # noqa: BLE001 - top-level guard
        print(f"\nScrape failed: {error}", file=sys.stderr)
        sys.exit(1)
