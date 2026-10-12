"""Fetches the sunnah.com pages that carry what `tool/scrape_sunnah.py`
never kept: the narrator chain of every hadith, the narrators themselves, and
sunnah.com's clusters (the same report across collections). Pages are cached
raw (gzipped) under `tool/sunnah_raw/`; `tool/sunnah_schema.py` parses that
cache into the `sunnah_*` tables, so a rebuild never refetches anything.

sunnah.com/about §8 does not permit scraping. This was run at the project
owner's explicit request, accepting that; it keeps the existing scraper's
pace (one request at a time, REQUEST_DELAY_SECONDS apart).

Phases, each resumable (a cached page is never fetched again):

    python tool/scrape_sunnah_meta.py kitabs      # 429 Kitab pages -> chains
    python tool/scrape_sunnah_meta.py narrators   # every narrator in a chain
    python tool/scrape_sunnah_meta.py clusters    # narrators' cluster lists
    python tool/scrape_sunnah_meta.py status      # what is cached / failed

Cache layout:

    tool/sunnah_raw/kitab/<slug>/<source_id>.html.gz
    tool/sunnah_raw/narrator/<id>.html.gz
    tool/sunnah_raw/narrator_hadith/<id>/list-<offset>.html.gz
    tool/sunnah_raw/narrator_hadith/<id>/cluster-<cluster_id>.html.gz
    tool/sunnah_raw/_failed.json
"""

from __future__ import annotations

import gzip
import json
import os
import re
import sys
import time
import urllib.error

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scrape_sunnah import BASE_URL, fetch  # noqa: E402

# Faster than scrape_sunnah.py's 1.5s (still one request at a time) — the
# user asked for the cluster fetch to finish sooner.
REQUEST_DELAY_SECONDS = 0.5

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "tool", "sunnah_raw")
HADITH_RAW = os.path.join(ROOT, "tool", "hadith_raw")
FAILED = os.path.join(RAW, "_failed.json")

BOOK_SLUGS = ["bukhari", "muslim", "abudawud", "tirmidhi", "nasai", "ibnmajah", "malik", "ahmad", "darimi"]

NARRATOR_LINK_RE = re.compile(r'href="/narrator/(\d+)"')
CLUSTER_ID_RE = re.compile(r'<article class="narrator-hadith-cluster" data-cluster-id="(\d+)"')
LOAD_MORE_RE = re.compile(r'data-offset="(\d+)"')


def path(*parts: str) -> str:
    return os.path.join(RAW, *parts)


def cached(p: str) -> bool:
    return os.path.exists(p) and os.path.getsize(p) > 0


def read(p: str) -> str:
    with gzip.open(p, "rt", encoding="utf-8") as f:
        return f.read()


def _load_failed() -> dict:
    if os.path.exists(FAILED):
        with open(FAILED, encoding="utf-8") as f:
            return json.load(f)
    return {}


def _save_failed(failed: dict) -> None:
    os.makedirs(RAW, exist_ok=True)
    tmp = FAILED + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(failed, f, ensure_ascii=False, indent=1, sort_keys=True)
    os.replace(tmp, FAILED)


def get(url: str, dest: str, failed: dict) -> str | None:
    """[url]'s body, from the cache or fetched into it. None on failure
    (recorded in _failed.json; a 404 is recorded as such, not retried)."""
    if cached(dest):
        return read(dest)
    if failed.get(url, "").startswith("HTTP 404"):
        return None
    while True:
        try:
            body = fetch(url)
            break
        except urllib.error.HTTPError as error:
            failed[url] = f"HTTP {error.code}"
            _save_failed(failed)
            time.sleep(REQUEST_DELAY_SECONDS)
            return None
        except Exception as error:  # noqa: BLE001 - recorded, run continues
            if not _online():
                # The PC is offline (DNS failing): wait for the connection
                # and retry this page rather than record it as failed.
                _wait_until_online()
                continue
            failed[url] = str(error)[:200]
            _save_failed(failed)
            time.sleep(REQUEST_DELAY_SECONDS)
            return None
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    tmp = dest + ".tmp"
    with gzip.open(tmp, "wt", encoding="utf-8") as f:
        f.write(body)
    os.replace(tmp, dest)
    if url in failed:
        del failed[url]
        _save_failed(failed)
    time.sleep(REQUEST_DELAY_SECONDS)
    return body


def _online() -> bool:
    import socket
    try:
        socket.getaddrinfo("sunnah.com", 443)
        return True
    except OSError:
        return False


def _wait_until_online() -> None:
    print(f"    offline — waiting for the connection ({time.strftime('%H:%M')})", flush=True)
    while not _online():
        time.sleep(60)
    print(f"    back online ({time.strftime('%H:%M')})", flush=True)


def kitab_list() -> list[tuple[str, str]]:
    """(slug, source_id) for every Kitab already in our database, from the
    chapter lists `tool/scrape_sunnah.py` cached."""
    result = []
    for slug in BOOK_SLUGS:
        with open(os.path.join(HADITH_RAW, slug, "_chapters.json"), encoding="utf-8") as f:
            result += [(slug, c["source_id"]) for c in json.load(f)]
    return result


def phase_kitabs(failed: dict) -> None:
    kitabs = kitab_list()
    for i, (slug, source_id) in enumerate(kitabs, 1):
        dest = path("kitab", slug, f"{source_id}.html.gz")
        if cached(dest):
            continue
        print(f"[kitab {i}/{len(kitabs)}] {slug}/{source_id}", flush=True)
        get(f"{BASE_URL}/{slug}/{source_id}", dest, failed)


def narrator_ids_in_chains() -> list[int]:
    ids: set[int] = set()
    for slug, source_id in kitab_list():
        p = path("kitab", slug, f"{source_id}.html.gz")
        if cached(p):
            ids.update(int(x) for x in NARRATOR_LINK_RE.findall(read(p)))
    return sorted(ids)


def phase_narrators(failed: dict) -> None:
    ids = narrator_ids_in_chains()
    print(f"{len(ids)} distinct narrators in the cached chains", flush=True)
    for i, nid in enumerate(ids, 1):
        dest = path("narrator", f"{nid}.html.gz")
        if cached(dest):
            continue
        if i % 25 == 0 or i == 1:
            print(f"[narrator {i}/{len(ids)}] {nid}", flush=True)
        get(f"{BASE_URL}/narrator/{nid}", dest, failed)


# The Nine Books, as the narrator hadith pages' `collections` filter takes
# them — clusters are listed only as far as they touch these collections.
COLLECTIONS_PARAM = ",".join(BOOK_SLUGS)


def phase_clusters(failed: dict) -> None:
    """Every narrator's cluster list, page by page, with each cluster whose
    list shows fewer links than it holds expanded in full."""
    ids = narrator_ids_in_chains()
    for i, nid in enumerate(ids, 1):
        if i % 25 == 0 or i == 1:
            print(f"[clusters {i}/{len(ids)}] narrator {nid}", flush=True)
        offset = 0
        while True:
            query = f"?collections={COLLECTIONS_PARAM}" + (f"&offset={offset}" if offset else "")
            page = get(f"{BASE_URL}/narrator/{nid}/hadith/list{query}",
                       path("narrator_hadith", str(nid), f"list-{offset}.html.gz"), failed)
            if page is None:
                break
            for cluster_id, body in _clusters_needing_expansion(page):
                get(f"{BASE_URL}/narrator/{nid}/hadith/cluster/{cluster_id}?collections={COLLECTIONS_PARAM}",
                    path("narrator_hadith", str(nid), f"cluster-{cluster_id}.html.gz"), failed)
            more = LOAD_MORE_RE.search(page)
            next_offset = int(more.group(1)) if more else None
            if next_offset is None or next_offset <= offset:
                break
            offset = next_offset


def cached_narrator_ids() -> list[int]:
    d = path("narrator")
    return sorted(int(f.split(".")[0]) for f in os.listdir(d) if f.endswith(".html.gz")) if os.path.isdir(d) else []


def phase_relations(failed: dict) -> None:
    """Profiles of every teacher and student the cached profiles name —
    narrators who never appear in a Nine-Books chain themselves."""
    known = set(cached_narrator_ids())
    wanted: set[int] = set()
    for nid in sorted(known):
        html = read(path("narrator", f"{nid}.html.gz"))
        for panel in ("teachers", "students"):
            m = re.search(rf'<section class="panel panel--{panel}">(.*?)</section>', html, re.S)
            if m:
                wanted.update(int(x) for x in re.findall(r'href="/narrator/(\d+)"', m.group(1)))
    todo = sorted(wanted - known - {int(u.rsplit("/", 1)[1]) for u in failed if re.search(r"/narrator/\d+$", u)})
    print(f"{len(todo)} teacher/student profiles to fetch", flush=True)
    for i, nid in enumerate(todo, 1):
        if i % 25 == 0 or i == 1:
            print(f"[relations {i}/{len(todo)}] {nid}", flush=True)
        get(f"{BASE_URL}/narrator/{nid}", path("narrator", f"{nid}.html.gz"), failed)


def unresolved_cluster_permalinks() -> list[str]:
    """`/<collection>:<number>` cluster links into our nine books that are
    not verbatim one of our hadith_keys."""
    import sqlite3
    db = sqlite3.connect(f"file:{os.path.join(ROOT, 'assets', 'hadith.db')}?mode=ro", uri=True)
    keys = {k for (k,) in db.execute("SELECT hadith_key FROM hadith")}
    db.close()
    hrefs: set[str] = set()
    base = path("narrator_hadith")
    for nid in os.listdir(base) if os.path.isdir(base) else []:
        for f in os.listdir(os.path.join(base, nid)):
            hrefs.update(re.findall(r'class="narrator-cluster-link" href="(/[a-z]+:[^"]+)"',
                                    read(os.path.join(base, nid, f))))
    return sorted(h for h in hrefs if h.split(":")[0][1:] in BOOK_SLUGS and h[1:] not in keys)


def permalink_file(href: str) -> str:
    return path("permalink", re.sub(r"[^a-z0-9]+", "_", href[1:]) + ".html.gz")


def phase_permalinks(failed: dict) -> None:
    todo = unresolved_cluster_permalinks()
    print(f"{len(todo)} cluster permalinks to resolve", flush=True)
    for href in todo:
        get(f"{BASE_URL}{href}", permalink_file(href), failed)


def _clusters_needing_expansion(page: str):
    for m in re.finditer(
        r'<article class="narrator-hadith-cluster" data-cluster-id="(\d+)">(.*?)</article>', page, re.S
    ):
        if "narrator-cluster-expand" in m.group(2):
            yield m.group(1), m.group(2)


def status() -> None:
    kitabs = kitab_list()
    done = sum(cached(path("kitab", s, f"{i}.html.gz")) for s, i in kitabs)
    print(f"kitab pages: {done}/{len(kitabs)}")
    nids = narrator_ids_in_chains()
    print(f"narrator pages: {sum(cached(path('narrator', f'{n}.html.gz')) for n in nids)}/{len(nids)}")
    with_lists = sum(cached(path("narrator_hadith", str(n), "list-0.html.gz")) for n in nids)
    print(f"narrators with cluster lists: {with_lists}/{len(nids)}")
    print(f"failed: {len(_load_failed())}")


def main() -> None:
    phase = sys.argv[1] if len(sys.argv) > 1 else "status"
    failed = _load_failed()
    if phase == "kitabs":
        phase_kitabs(failed)
    elif phase == "narrators":
        phase_narrators(failed)
    elif phase == "clusters":
        phase_clusters(failed)
    elif phase == "permalinks":
        phase_permalinks(failed)
    elif phase == "relations":
        phase_relations(failed)
    elif phase == "retry":
        for url in list(failed):
            del failed[url]
        _save_failed(failed)
        print("cleared _failed.json; rerun the phases")
        return
    status()


if __name__ == "__main__":
    main()
