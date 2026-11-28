"""Adds Kanz al-Raghibin (al-Mahalli's commentary on al-Minhaj) to the
`section` table of assets/quran_app.db, as book '02_kanz_al_raghibin'.

The source is al-Maktaba al-Shamela's HTM export of "Hashiyata Qalyubi wa
'Umayra" (archive.org item 3774Htm). Each printed page there carries Kanz
al-Raghibin on top, then -- after a rule of tatweels -- Qalyubi's gloss and
then 'Umayra's. Only the top part, Kanz itself, is kept: fully vowelled, as
Shamela sets it.

Sections follow the same shape as tool/build_fiqh_db.py: one per كتاب / باب
/ فصل, level 1 for a كتاب and 2 for the rest, body = paragraphs joined by
"\\n" and deflated. A heading's title is the matching chapter title from
al-Minhaj, already in the table, when one fits (Kanz quotes al-Minhaj word
for word); otherwise its opening words.

    python tool/add_kanz_to_db.py <path to the 3774Htm .zip>
"""

import html
import os
import re
import sqlite3
import sys
import zipfile
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DB = os.path.join(ROOT, 'assets', 'quran_app.db')
KEY = '02_kanz_al_raghibin'
MINHAJ = '01_minhaj_al_talibin'

PAGE = '<hr width="95%" color="#000080">'
GLOSS_RULE = 'ـــــــــــــــــــــــــــــ'
PAGE_NUMBER = re.compile(r'<Font color="Blue">.*?</font>', re.S | re.I)
DIACRITICS = re.compile('[ً-ْٰـ]')
HEADING = re.compile(r'^[(\[«]?\s*(كتاب|باب|فصل)(?=[\s):\]]|$)')
STOPS = ('(', ')', ' أي ', ' هو ', ' هي ', '،', '.', ':', '؛', '[', '{', '«')
# A heading the commentary runs on from: "كتاب اللقطة بضم اللام ...",
# "باب شروط الصلاة وهي ما ...". The title ends before these.
RUN_ON = (' بضم', ' بفتح', ' بكسر', ' بالقصر', ' بالمد', ' بالفتح', ' بالكسر',
          ' وهي ', ' وهو ', ' تسن ', ' يسن ')
TITLE_WORDS = 7


def plain(text):
    return DIACRITICS.sub('', text)


def kanz_lines(htm):
    """Kanz al-Raghibin's paragraphs, in order, a page break joined over."""
    lines = []
    pages = [p for p in htm.split(PAGE) if GLOSS_RULE in p]
    for page in pages:
        top = PAGE_NUMBER.sub('', page.split(GLOSS_RULE)[0])
        parts = []
        for raw in re.split(r'<br>|<p>', top):
            text = html.unescape(re.sub(r'<[^>]+>', '', raw))
            text = re.sub(r'\s+', ' ', text).strip()
            if text:
                parts.append(text)
        if not parts:
            continue
        if lines and not HEADING.match(plain(parts[0])):
            # The printed page broke mid-paragraph.
            lines[-1] = lines[-1] + ' ' + parts.pop(0)
        lines.extend(parts)
    return lines


def cut(text):
    for stop in STOPS:
        i = text.find(stop, 1)
        if i > 0:
            text = text[:i]
    words = text.split()
    return ' '.join(words[:TITLE_WORDS]) + ('…' if len(words) > TITLE_WORDS else '')


def title_of(kind, line, minhaj_titles):
    core = plain(line).replace('بالتنوين', ' ')
    core = re.sub(r'[()\[\]«»]', ' ', core)
    core = re.sub(r'\s+', ' ', core).strip()
    if kind == 'فصل':
        rest = core[len('فصل'):].strip(' :')
        return 'فصل: ' + cut(rest) if rest else 'فصل'
    best = ''
    for t in minhaj_titles:
        if t.startswith(kind) and (core == t or core.startswith(t + ' ')) and len(t) > len(best):
            best = t
    if best:
        return best
    for stop in RUN_ON:
        i = core.find(stop)
        if i > 0:
            core = core[:i]
    return cut(core)


def sections_of(lines, minhaj_titles):
    sections = [('مقدمة الشارح', 1, [])]
    for line in lines:
        m = HEADING.match(plain(line))
        if m:
            kind = m.group(1)
            level = 1 if kind == 'كتاب' else 2
            sections.append((title_of(kind, line, minhaj_titles), level, [line]))
        else:
            sections[-1][2].append(line)
    return sections


def main(zip_path):
    with zipfile.ZipFile(zip_path) as z:
        name = next(n for n in z.namelist() if n.endswith('.htm'))
        htm = z.read(name).decode('cp1256')
    db = sqlite3.connect(DB)
    minhaj_titles = {
        plain(t) for (t,) in db.execute(
            'SELECT title FROM section WHERE book = ?', (MINHAJ,))
    }
    sections = sections_of(kanz_lines(htm), minhaj_titles)
    db.execute('DELETE FROM section WHERE book = ?', (KEY,))
    for idx, (title, level, body) in enumerate(sections):
        blob = zlib.compress('\n'.join(body).encode('utf-8'), 9)
        db.execute('INSERT INTO section VALUES (?, ?, ?, ?, ?)',
                   (KEY, idx, title, level, blob))
    db.commit()
    db.execute('VACUUM')
    db.close()
    heads = sum(1 for _, level, _ in sections if level == 1)
    print(f'{KEY}: {heads} books, {len(sections)} sections', file=sys.stderr)


if __name__ == '__main__':
    main(sys.argv[1])
