"""Audits `assets/hadith.db` against the official sunnah.com API
(api.sunnah.com) to find hadith the API has that our database doesn't.

Development/import tooling only — never run by the Flutter app, never ships
in the app bundle, and the API key it uses never goes near `lib/` or
`assets/hadith.db`'s own code path.

## Where the key goes

Either works:

* the `SUNNAH_API_KEY` Windows environment variable (already set on this
  machine), or
* `tool/.env` (gitignored — see `.gitignore`), one line:
  `SUNNAH_API_KEY=<your key>`. This file is read only by this script, never
  by the Flutter app, and never committed.

A real environment variable always wins over `tool/.env` if both are set.
This script only ever reads the key with `os.environ["SUNNAH_API_KEY"]`
(after loading `tool/.env` into the environment, if present); it is never
printed or logged.

If a new key is ever needed: sunnah.com/developers is where the official API
key is issued (note: `tool/scrape_sunnah.py`'s docstring records that as of
this project's last scrape, sunnah.com's old developer API had stopped
issuing new keys — this script exists for whenever a working key is
available, current or future).

## Usage

    python tool/sunnah_api_audit.py check-key      # key present? API reachable?
    python tool/sunnah_api_audit.py audit          # compare API vs our db, report only
    python tool/sunnah_api_audit.py audit --json report.json

Nothing here writes to `assets/hadith.db`. Importing anything the audit
finds missing is a separate, explicit step once the audit's findings are
reviewed (see `apply_missing` below) — this script never does it on its own.
"""

from __future__ import annotations

import argparse
import json
import os
import sqlite3
import sys
import time
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DB_PATH = os.path.join(ROOT, "assets", "hadith.db")
DOTENV_PATH = os.path.join(ROOT, "tool", ".env")


def _load_dotenv() -> None:
    """Loads `tool/.env` (KEY=value per line) into os.environ, without
    overriding a variable the environment already set. No dependency --
    the file is one line, this doesn't need python-dotenv."""
    if not os.path.exists(DOTENV_PATH):
        return
    with open(DOTENV_PATH, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            key, _, value = line.partition("=")
            key, value = key.strip(), value.strip().strip("'\"")
            if key and value and key not in os.environ:
                os.environ[key] = value


_load_dotenv()

# The official API's documented base URL and auth header (sunnah.com's own
# developer docs). If your key's provider differs, these are the two
# constants to change -- nothing else in this script assumes a shape beyond
# "JSON in, paginated by `?page=`, limit/total in the body".
API_BASE = "https://api.sunnah.com/v1"
API_KEY_HEADER = "X-API-Key"

REQUEST_DELAY_SECONDS = 0.5
MAX_ATTEMPTS = 3


class ApiError(RuntimeError):
    pass


def _key() -> str:
    try:
        key = os.environ["SUNNAH_API_KEY"]
    except KeyError:
        raise ApiError(
            "SUNNAH_API_KEY is not set. Either set it as a Windows "
            "environment variable (`setx SUNNAH_API_KEY <value>` then "
            "restart the shell), or put `SUNNAH_API_KEY=<value>` as the "
            "only line in tool/.env (gitignored)."
        ) from None
    if not key:
        raise ApiError("SUNNAH_API_KEY is set but empty.")
    return key


def _get(path: str, params: dict | None = None) -> dict:
    """GET API_BASE + path with the configured key. Raises ApiError with the
    response body on anything but 200, after MAX_ATTEMPTS retries on
    transient network errors (not on 4xx, which will not fix itself)."""
    query = ""
    if params:
        query = "?" + "&".join(f"{k}={v}" for k, v in params.items() if v is not None)
    url = f"{API_BASE}{path}{query}"
    request = urllib.request.Request(url, headers={API_KEY_HEADER: _key(), "Accept": "application/json"})
    last_error: Exception | None = None
    for attempt in range(MAX_ATTEMPTS):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                return json.loads(response.read().decode("utf-8"))
        except urllib.error.HTTPError as error:
            body = error.read().decode("utf-8", errors="replace")
            raise ApiError(f"{path}: HTTP {error.code} - {body}") from None
        except OSError as error:  # URLError, timeouts, connection resets
            last_error = error
            if attempt < MAX_ATTEMPTS - 1:
                time.sleep(2 * (attempt + 1))
    raise ApiError(f"{path}: failed after {MAX_ATTEMPTS} attempts: {last_error}")


def check_key() -> None:
    """Verifies the key is set and the API accepts it, without printing the
    key itself. Exits non-zero with a clear message on either failure."""
    key = _key()
    print(f"SUNNAH_API_KEY is set (length {len(key)}).")
    try:
        data = _get("/collections")
    except ApiError as error:
        print(f"API check FAILED: {error}", file=sys.stderr)
        sys.exit(1)
    collections = data.get("data", data) if isinstance(data, dict) else data
    print(f"API reachable: {len(collections)} collection(s) returned.")


# ---------------------------------------------------------------------------
# Paging
# ---------------------------------------------------------------------------

def _paged(path: str, params: dict | None = None, limit: int = 100):
    """Yields every item across the API's `?page=` pagination for [path].

    The API's own page shape (confirmed against /collections and
    /collections/<x>/books): {"data": [...], "total", "limit", "previous",
    "next"} -- `next` is null/None on the last page, there is no
    totalPages/total_pages field, and requesting a page past the end 404s
    rather than returning an empty list."""
    page = 1
    params = dict(params or {})
    while True:
        params["page"] = page
        params["limit"] = limit
        try:
            body = _get(path, params)
        except ApiError as error:
            if page > 1 and "HTTP 404" in str(error):
                break
            raise
        items = body.get("data", [])
        yield from items
        if not items or body.get("next") in (None, "", False):
            break
        page += 1
        time.sleep(REQUEST_DELAY_SECONDS)


# ---------------------------------------------------------------------------
# Our database
# ---------------------------------------------------------------------------

def _our_counts(conn: sqlite3.Connection) -> dict[str, dict]:
    """{book_slug: {"book_name_en", "chapters": {source_id: hadith_count}, "total"}}"""
    out: dict[str, dict] = {}
    for book_id, slug, name_en in conn.execute("SELECT id, slug, name_en FROM hadith_books"):
        chapters: dict[str, int] = {}
        for chapter_id, source_id in conn.execute(
            "SELECT id, source_id FROM hadith_chapters WHERE book_id = ?", (book_id,)
        ):
            chapters[source_id] = conn.execute(
                "SELECT COUNT(*) FROM hadith WHERE chapter_id = ?", (chapter_id,)
            ).fetchone()[0]
        out[slug] = {
            "book_name_en": name_en,
            "chapters": chapters,
            "total": sum(chapters.values()),
        }
    return out


# The API's collection names vs. our hadith_books.slug -- same Nine Books,
# spelled the way sunnah.com's API docs list them. Extend if the API exposes
# a collection our db doesn't carry yet (e.g. riyadussalihin, adab, mishkat);
# those would show up as "not in our db at all", not a per-book mismatch.
API_SLUG_TO_OURS = {
    "bukhari": "bukhari",
    "muslim": "muslim",
    "nasai": "nasai",
    "abudawud": "abudawud",
    "tirmidhi": "tirmidhi",
    "ibnmajah": "ibnmajah",
    "malik": "malik",
    "ahmad": "ahmad",
    "darimi": "darimi",
}


def audit(report_path: str | None) -> dict:
    """Compares the API's hadith counts per (collection, book) against ours.
    Never writes to assets/hadith.db -- read-only on both sides."""
    if not os.path.exists(DB_PATH):
        raise ApiError(f"{DB_PATH} not found")
    conn = sqlite3.connect(DB_PATH)
    ours = _our_counts(conn)
    conn.close()

    collections_resp = _get("/collections")
    api_collections = {c["name"]: c for c in collections_resp.get("data", [])}

    report: dict = {"collections": {}}
    for api_slug, our_slug in API_SLUG_TO_OURS.items():
        if api_slug not in api_collections:
            report["collections"][api_slug] = {"status": "missing from API response"}
            continue
        if our_slug not in ours:
            report["collections"][api_slug] = {"status": "missing from our db entirely"}
            continue
        print(f"[{api_slug}] fetching books from API...")
        api_books = list(_paged(f"/collections/{api_slug}/books"))
        book_report = {}
        for b in api_books:
            source_id = str(b.get("bookNumber") or "")
            api_count = b.get("numberOfHadith") or 0
            # "book": [{"lang": "en", "name": "Revelation"}, {"lang": "ar", ...}]
            title_en = next((t["name"] for t in b.get("book", []) if t.get("lang") == "en"), None)
            our_count = ours[our_slug]["chapters"].get(source_id)
            book_report[source_id] = {
                "title_en": title_en,
                "api_hadith_count": api_count,
                "our_hadith_count": our_count,
                "delta": None if our_count is None else api_count - our_count,
                "in_our_db": our_count is not None,
            }
        api_total = sum(x["api_hadith_count"] for x in book_report.values())
        report["collections"][api_slug] = {
            "status": "compared",
            "api_total_hadith": api_total,
            "our_total_hadith": ours[our_slug]["total"],
            "total_delta": api_total - ours[our_slug]["total"],
            "books": book_report,
        }
        time.sleep(REQUEST_DELAY_SECONDS)

    print("\n=== Audit summary ===")
    for slug, entry in report["collections"].items():
        if entry["status"] != "compared":
            print(f"  {slug}: {entry['status']}")
            continue
        flag = "OK" if entry["total_delta"] == 0 else f"DELTA {entry['total_delta']:+d}"
        print(f"  {slug}: api={entry['api_total_hadith']} ours={entry['our_total_hadith']} [{flag}]")

    if report_path:
        with open(report_path, "w", encoding="utf-8") as f:
            json.dump(report, f, ensure_ascii=False, indent=2)
        print(f"\nFull report written to {report_path}")

    return report


def apply_missing(_report_path: str) -> None:
    """Placeholder for the import step -- deliberately not implemented yet.

    Importing anything the audit finds missing needs the same text-matching
    verification `tool/sunnah_schema.py::_text_agrees` already uses (never
    trust a book/chapter number alone -- confirm the Arabic text agrees
    before writing a row), plus a decision on where API-only hadith should
    land in our `hadith_chapters`/`hadith_baabs` structure. That is a
    follow-up once an `audit` report shows there is something real to
    import; wire it up against the actual report shape then, rather than
    blind.
    """
    raise NotImplementedError(
        "Import is intentionally not implemented yet -- run `audit` first, "
        "review its report, then decide with the project owner what (if "
        "anything) in it is safe to import."
    )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("check-key", help="verify SUNNAH_API_KEY is set and the API accepts it")
    audit_parser = sub.add_parser("audit", help="compare the API's hadith counts against assets/hadith.db")
    audit_parser.add_argument("--json", dest="json_path", default=None, help="write the full report to this path")
    args = parser.parse_args()

    try:
        if args.command == "check-key":
            check_key()
        elif args.command == "audit":
            audit(args.json_path)
    except ApiError as error:
        print(f"\n{error}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
