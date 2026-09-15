"""Convert the MySQL dump (assets/Database.sql) into a prebuilt SQLite database
(assets/quran.db) with an app-focused schema and precomputed page mappings.

Run offline at build time so the app never parses SQL at runtime.
"""
import os
import re
import sqlite3
import sys

SRC = sys.argv[1]
OUT = sys.argv[2]


def extract_values(table, sql):
    """Return the raw VALUES body for `INSERT INTO <table> ... VALUES ...;`.

    quran_text is split across 114 separate INSERT statements, so collect all.
    """
    pattern = (
        r'INSERT INTO\s+`?' + table + r'`?\s*(?:\([^)]*\))?\s*VALUES(.*?);\s*(?:\n|$)'
    )
    bodies = re.findall(pattern, sql, re.S)
    if not bodies:
        raise SystemExit(f'no INSERT found for {table}')
    return bodies


def parse_tuples(body):
    """Parse `(a, 'b', NULL), (...)` into a list of python tuples.

    Handles single-quoted strings with '' and backslash escapes.
    """
    rows = []
    i = 0
    n = len(body)
    while i < n:
        if body[i] != '(':
            i += 1
            continue
        i += 1
        vals = []
        cur = ''
        in_str = False
        while i < n:
            c = body[i]
            if in_str:
                if c == '\\' and i + 1 < n:
                    cur += body[i + 1]
                    i += 2
                    continue
                if c == "'":
                    if i + 1 < n and body[i + 1] == "'":
                        cur += "'"
                        i += 2
                        continue
                    in_str = False
                    i += 1
                    continue
                cur += c
                i += 1
                continue
            if c == "'":
                in_str = True
                cur = '' if cur.strip() == '' else cur
                i += 1
                continue
            if c == ',':
                vals.append(cur.strip())
                cur = ''
                i += 1
                continue
            if c == ')':
                vals.append(cur.strip())
                i += 1
                break
            cur += c
            i += 1
        rows.append([None if v.upper() == 'NULL' else v for v in vals])
    return rows


def main():
    sql = open(SRC, encoding='utf-8').read()

    surah_rows = parse_tuples(extract_values('surahs', sql)[0])
    page_rows = parse_tuples(extract_values('pages', sql)[0])
    juz_rows = parse_tuples(extract_values('juz', sql)[0])
    hizb_rows = parse_tuples(extract_values('hizb', sql)[0])
    maqra_rows = parse_tuples(extract_values('maqra', sql)[0])
    jalad_rows = parse_tuples(extract_values('jalad', sql)[0])

    text_rows = []
    for body in extract_values('quran_text', sql):
        text_rows.extend(parse_tuples(body))

    print(f'parsed: {len(surah_rows)} surahs, {len(page_rows)} pages, '
          f'{len(juz_rows)} juz, {len(hizb_rows)} hizb, {len(maqra_rows)} maqra, '
          f'{len(jalad_rows)} jalad, '
          f'{len(text_rows)} ayahs')

    # surahs: (id, ayahs_count, start_ayah, name_ar, name_translation, name_en,
    #          surah_type, surah_order, rukus_count)
    surahs = {}
    for r in surah_rows:
        surahs[int(r[0])] = {
            'id': int(r[0]),
            'ayahs_count': int(r[1]),
            'start_ayah': int(r[2]),
            'name_ar': r[3],
            'name_translation': r[4],
            'name_en': r[5],
            'surah_type': r[6],
        }

    def global_id(surah_id, ayah_number):
        """Absolute ayah index across the whole Quran (1-based)."""
        return surahs[int(surah_id)]['start_ayah'] + int(ayah_number) - 1

    # pages: (id, surah_id, ayah_number) -> the ayah each page STARTS with
    pages = []
    for r in page_rows:
        pid = int(r[0])
        pages.append({
            'page': pid,
            'surah_id': int(r[1]),
            'ayah_number': int(r[2]),
            'start_global': global_id(r[1], r[2]),
        })
    pages.sort(key=lambda p: p['page'])

    # Sanity: page start positions must be strictly increasing.
    for a, b in zip(pages, pages[1:]):
        if b['start_global'] < a['start_global']:
            raise SystemExit(
                f"page order broken: page {a['page']} starts at {a['start_global']} "
                f"but page {b['page']} starts at {b['start_global']}")

    starts = [p['start_global'] for p in pages]

    def page_for_global(g):
        """Page number containing absolute ayah `g` (last page starting <= g)."""
        lo, hi = 0, len(starts) - 1
        best = 0
        while lo <= hi:
            mid = (lo + hi) // 2
            if starts[mid] <= g:
                best = mid
                lo = mid + 1
            else:
                hi = mid - 1
        return pages[best]['page']

    page_start_global = {p['page']: p['start_global'] for p in pages}
    last_page = pages[-1]['page']

    def end_page(next_global):
        """Last page of a division that runs up to where `next_global` begins.

        A division ends on the page before the next one when the next division
        opens that page, and shares the page with it otherwise — which is the
        common case, since these boundaries fall on verses, not on page breaks.
        """
        if next_global is None:
            return last_page
        page = page_for_global(next_global)
        return page - 1 if page_start_global[page] == next_global else page

    def divisions(rows):
        """Rows of `(id, surah_id, ayah_number, ...)` as ordered divisions.

        Each carries the absolute position it opens at, its start page and the
        page it runs to — the page range every division needs and none of them
        stores.
        """
        out = [{
            'id': int(r[0]),
            'surah_id': int(r[1]),
            'ayah_number': int(r[2]),
            'start_global': global_id(r[1], r[2]),
        } for r in rows]
        out.sort(key=lambda d: d['id'])
        for a, b in zip(out, out[1:]):
            if b['start_global'] <= a['start_global']:
                raise SystemExit(
                    f"division order broken: {a['id']} starts at "
                    f"{a['start_global']}, {b['id']} at {b['start_global']}")
        for i, d in enumerate(out):
            nxt = out[i + 1]['start_global'] if i + 1 < len(out) else None
            d['start_page'] = page_for_global(d['start_global'])
            d['end_page'] = end_page(nxt)
        return out

    def enclosing(divs, g):
        """Id of the division of `divs` that the position `g` falls inside."""
        found = divs[0]['id']
        for d in divs:
            if d['start_global'] <= g:
                found = d['id']
            else:
                break
        return found

    juz = divisions(juz_rows)
    hizb = divisions(hizb_rows)
    maqra = divisions(maqra_rows)
    jalad = divisions(jalad_rows)

    # Each juz is two hizb, so the odd hizb opens its juz and the even one
    # opens at the juz's midpoint. The dump states neither, so both are derived
    # here — and the odd ones are checked against where the juz actually starts,
    # which fails the build rather than shipping a misaligned division.
    juz_start = {j['id']: j['start_global'] for j in juz}
    for h in hizb:
        h['juz_id'] = (h['id'] + 1) // 2
        if h['id'] % 2 == 1 and h['start_global'] != juz_start[h['juz_id']]:
            raise SystemExit(
                f"hizb {h['id']} starts at {h['start_global']} but juz "
                f"{h['juz_id']} starts at {juz_start[h['juz_id']]}")

    # jalad is the only source table that names itself and states where it
    # belongs; the rest of its shape is derived like every other division.
    jalad_by_id = {int(r[0]): r for r in jalad_rows}
    for d in jalad:
        src = jalad_by_id[d['id']]
        d['name'] = src[3]
        # The dump's own juz_id/page_id are cross-checked against what the
        # verse positions say, so a bad row fails the build rather than
        # shipping a volume that starts on the wrong page.
        if int(src[5]) != d['start_page']:
            raise SystemExit(
                f"jalad {d['id']} ({d['name']}): dump says page {src[5]}, "
                f"verses say page {d['start_page']}")
        if int(src[4]) != enclosing(juz, d['start_global']):
            raise SystemExit(
                f"jalad {d['id']} ({d['name']}): dump says juz {src[4]}, "
                f"verses say juz {enclosing(juz, d['start_global'])}")

    # Every maqra belongs to exactly one juz and one jalad — the division of
    # each kind it opens inside. Jalad boundaries fall mid-juz, so this is the
    # only thing that says which volume a given maqra is bound into.
    for m in maqra:
        m['juz_id'] = enclosing(juz, m['start_global'])
        m['jalad_id'] = enclosing(jalad, m['start_global'])

    # surah -> start page (page containing the surah's first ayah)
    for s in surahs.values():
        s['start_page'] = page_for_global(s['start_ayah'])

    # page -> juz number (last juz starting at or before this page's start)
    juz_starts = [(j['start_page'], j['id']) for j in juz]
    for p in pages:
        jn = 1
        for sp, jid in juz_starts:
            if sp <= p['page']:
                jn = jid
            else:
                break
        p['juz_number'] = jn

    if os.path.exists(OUT):
        os.remove(OUT)
    db = sqlite3.connect(OUT)
    c = db.cursor()
    c.executescript('''
        PRAGMA journal_mode = DELETE;

        -- No image column: the app ships no page pictures. Every page is laid
        -- out and rasterized on the device by mushaf_render, keyed on the page
        -- number alone.
        CREATE TABLE pages (
            page_number   INTEGER PRIMARY KEY,
            start_surah_id INTEGER NOT NULL,
            start_ayah_number INTEGER NOT NULL,
            juz_number    INTEGER NOT NULL
        );

        CREATE TABLE surahs (
            id           INTEGER PRIMARY KEY,
            name_ar      TEXT NOT NULL,
            name_en      TEXT,
            name_translation TEXT,
            surah_type   TEXT,
            ayahs_count  INTEGER NOT NULL,
            start_page   INTEGER NOT NULL,
            start_ayah   INTEGER NOT NULL
        );

        CREATE TABLE juz (
            id           INTEGER PRIMARY KEY,
            start_page   INTEGER NOT NULL,
            end_page     INTEGER NOT NULL,
            start_surah_id INTEGER NOT NULL,
            start_ayah_number INTEGER NOT NULL
        );

        -- The 60 hizb: each juz split in two. juz_id is resolved here so
        -- the Juz -> Hizb hierarchy is a join and never a guess.
        CREATE TABLE hizb (
            id           INTEGER PRIMARY KEY,
            juz_id       INTEGER NOT NULL,
            start_page   INTEGER NOT NULL,
            end_page     INTEGER NOT NULL,
            start_surah_id INTEGER NOT NULL,
            start_ayah_number INTEGER NOT NULL
        );

        -- The 240 maqra: the eight reading portions each juz is divided into.
        -- juz_id and jalad_id are resolved here rather than in the app, so the
        -- Juz -> Maqra -> Jalad hierarchy is a join and never a guess.
        CREATE TABLE maqra (
            id           INTEGER PRIMARY KEY,
            juz_id       INTEGER NOT NULL,
            jalad_id     INTEGER NOT NULL,
            start_page   INTEGER NOT NULL,
            end_page     INTEGER NOT NULL,
            start_surah_id INTEGER NOT NULL,
            start_ayah_number INTEGER NOT NULL
        );

        -- The seven jalad: the bound volumes the Mushaf is read in, one per
        -- day of the week. Their boundaries fall inside juz, not on them.
        CREATE TABLE jalad (
            id           INTEGER PRIMARY KEY,
            name         TEXT    NOT NULL,
            start_page   INTEGER NOT NULL,
            end_page     INTEGER NOT NULL,
            start_surah_id INTEGER NOT NULL,
            start_ayah_number INTEGER NOT NULL
        );

        CREATE TABLE quran_text (
            id          INTEGER PRIMARY KEY,
            surah_id    INTEGER NOT NULL,
            ayah_number INTEGER NOT NULL,
            text        TEXT NOT NULL
        );

        CREATE INDEX idx_pages_juz ON pages(juz_number);
        CREATE INDEX idx_hizb_juz ON hizb(juz_id);
        CREATE INDEX idx_maqra_juz ON maqra(juz_id);
        CREATE INDEX idx_maqra_jalad ON maqra(jalad_id);
        CREATE INDEX idx_surahs_start_page ON surahs(start_page);
        CREATE INDEX idx_text_surah_ayah ON quran_text(surah_id, ayah_number);
    ''')

    c.executemany(
        'INSERT INTO pages VALUES (?,?,?,?)',
        [(p['page'], p['surah_id'], p['ayah_number'], p['juz_number'])
         for p in pages])

    c.executemany(
        'INSERT INTO surahs VALUES (?,?,?,?,?,?,?,?)',
        [(s['id'], s['name_ar'], s['name_en'], s['name_translation'],
          s['surah_type'], s['ayahs_count'], s['start_page'], s['start_ayah'])
         for s in sorted(surahs.values(), key=lambda x: x['id'])])

    c.executemany(
        'INSERT INTO juz VALUES (?,?,?,?,?)',
        [(j['id'], j['start_page'], j['end_page'], j['surah_id'], j['ayah_number'])
         for j in juz])

    c.executemany(
        'INSERT INTO hizb VALUES (?,?,?,?,?,?)',
        [(h['id'], h['juz_id'], h['start_page'], h['end_page'], h['surah_id'],
          h['ayah_number']) for h in hizb])

    c.executemany(
        'INSERT INTO maqra VALUES (?,?,?,?,?,?,?)',
        [(m['id'], m['juz_id'], m['jalad_id'], m['start_page'], m['end_page'],
          m['surah_id'], m['ayah_number']) for m in maqra])

    c.executemany(
        'INSERT INTO jalad VALUES (?,?,?,?,?,?)',
        [(d['id'], d['name'], d['start_page'], d['end_page'], d['surah_id'],
          d['ayah_number']) for d in jalad])

    c.executemany(
        'INSERT INTO quran_text VALUES (?,?,?,?)',
        [(int(r[0]), int(r[1]), int(r[2]), r[3]) for r in text_rows])

    db.commit()

    # ---- verification ----
    n_pages = c.execute('SELECT COUNT(*) FROM pages').fetchone()[0]
    lo, hi = c.execute('SELECT MIN(page_number), MAX(page_number) FROM pages').fetchone()
    gaps = c.execute('''
        SELECT COUNT(*) FROM (
            SELECT d FROM (
                SELECT page_number - ROW_NUMBER() OVER (ORDER BY page_number) AS d
                FROM pages
            ) GROUP BY d
        )''').fetchone()[0]
    print(f'pages: {n_pages} rows, range {lo}..{hi}, contiguous_groups={gaps} '
          f'(1 == no gaps)')
    print('surahs:', c.execute('SELECT COUNT(*) FROM surahs').fetchone()[0])
    print('juz:', c.execute('SELECT COUNT(*) FROM juz').fetchone()[0])
    print('hizb:', c.execute('SELECT COUNT(*) FROM hizb').fetchone()[0])
    print('maqra:', c.execute('SELECT COUNT(*) FROM maqra').fetchone()[0])
    print('jalad:', c.execute('SELECT COUNT(*) FROM jalad').fetchone()[0])
    print('ayahs:', c.execute('SELECT COUNT(*) FROM quran_text').fetchone()[0])
    per_juz = c.execute(
        'SELECT juz_id, COUNT(*) FROM maqra GROUP BY juz_id ORDER BY juz_id'
    ).fetchall()
    print(f'maqra per juz: {sorted({x[1] for x in per_juz})} '
          f'across {len(per_juz)} juz')
    orphans = c.execute(
        'SELECT COUNT(*) FROM maqra m '
        'LEFT JOIN juz j ON j.id = m.juz_id '
        'LEFT JOIN jalad d ON d.id = m.jalad_id '
        'WHERE j.id IS NULL OR d.id IS NULL').fetchone()[0]
    print(f'maqra with no juz or no jalad: {orphans} (0 == sound)')
    stray = c.execute(
        'SELECT COUNT(*) FROM hizb h LEFT JOIN juz j ON j.id = h.juz_id '
        'WHERE j.id IS NULL').fetchone()[0]
    per_juz_hizb = c.execute(
        'SELECT COUNT(*) FROM (SELECT juz_id FROM hizb GROUP BY juz_id '
        '                      HAVING COUNT(*) != 2)').fetchone()[0]
    print(f'hizb with no juz: {stray} (0 == sound), '
          f'juz not holding exactly 2 hizb: {per_juz_hizb} (0 == sound)')
    print('\nspot-check surah start pages:')
    for sid in (1, 2, 18, 36, 55, 67, 78, 112, 114):
        row = c.execute(
            'SELECT id, name_en, name_ar, start_page FROM surahs WHERE id=?',
            (sid,)).fetchone()
        print('   surah %3d %-18s start_page=%d' % (row[0], row[1], row[3]))
    print('\nspot-check juz page ranges:')
    for jid in (1, 2, 15, 29, 30):
        row = c.execute('SELECT id, start_page, end_page FROM juz WHERE id=?',
                        (jid,)).fetchone()
        print(f'   juz {row[0]:2d} pages {row[1]}-{row[2]}')
    print('\nthe seven jalad:')
    for row in c.execute(
            'SELECT id, name, start_page, end_page FROM jalad ORDER BY id'
    ).fetchall():
        held = c.execute('SELECT COUNT(*) FROM maqra WHERE jalad_id=?',
                         (row[0],)).fetchone()[0]
        print(f'   jalad {row[0]} {row[1]:<8} pages {row[2]:3d}-{row[3]:3d} '
              f'({held} maqra)')
    print('\njuz a new jalad opens inside:')
    for row in c.execute(
            'SELECT m.juz_id, d.name, MIN(m.id) FROM maqra m '
            'JOIN jalad d ON d.id = m.jalad_id '
            'WHERE m.juz_id IN (SELECT juz_id FROM maqra '
            '                   GROUP BY juz_id HAVING COUNT(DISTINCT jalad_id) > 1) '
            'GROUP BY m.juz_id, m.jalad_id ORDER BY m.juz_id, 3'):
        print(f'   juz {row[0]:2d} -> {row[1]:<8} (from maqra {row[2]})')
    db.close()
    print(f'\nwrote {OUT} ({os.path.getsize(OUT)/1024:.0f} KB)')


main()
