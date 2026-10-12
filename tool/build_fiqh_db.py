"""Builds assets/fiqh_books.db from the raw book dumps in assets/fiqh/*.txt.

Each dump becomes a list of sections — one per "كتاب" / "باب" / "فصل"
heading, in reading order — so the app can open one section at a time
instead of parsing a 60 MB file. A section's body is its paragraphs (one per
line, joined by "\\n") deflated with zlib; the app inflates it when the
section is opened.

Every section has a level: 1 for a book-level heading (a "كتاب", or the
chapters al-Muqaddima al-Hadramiyya calls "باب"), 2 for everything under it.
The app's contents list shows the level-1 headings, and each opens the list
of the level-2 sections under it.

Text before a book's first heading (publisher metadata, the author's
preamble) is dropped, as is any heading with no text under it — except a
level-1 heading, which is kept (empty) as the group its parts belong to.

    python tool/build_fiqh_db.py

Safinat al-Najaa is not here: its hand-set text is stored whole in the
`fiqh_text` table of assets/quran_app.db by tool/add_safinah_to_db.py (see
FiqhText).
"""

import glob
import os
import re
import sqlite3
import sys
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'assets', 'fiqh')
OUT = os.path.join(ROOT, 'assets', 'fiqh_books.db')

PAGE_MARK = re.compile(r'\[ص:\s*[\d٠-٩]+\]')
SEPARATOR = re.compile(r'^[\s*=_\-]+$')
DIACRITICS = re.compile(r'[ً-ْٰـ]')
FOOTNOTE = re.compile(r'\(\s*[\d٠-٩]+\s*\)?')
# "[كتاب أحكام الطهارة]", "(باب الوضوء)", "= كتاب الزكاة =", "{فصل} في ..."
LEAD = ' \t[({«"ـ=-*'
TRAIL = ' \t])}»".:=*'
# "كتاب X" / "باب X" / "فصل X", also as `"فصل" X` or `(باب X)`.
HEADING = re.compile(r'^(كتاب|باب|فصل)["”»)\]}]?(\s|$)')
MAX_HEADING = 100
# A line opening "كتاب" with more words than this is a sentence that merely
# starts with the word ("كتاب عمرو بن حزم فإن الصحابة ...").
MAX_KITAB_WORDS = 10
TITLE_WORDS = 8

# Al-Muqaddima al-Hadramiyya sets its chapters inside running lines, between
# two "- صلى الله عليه وسلم -" markers: "... - ﷺ - بَاب الصَّلَاة - ﷺ - ...".
MUQADDIMA_INLINE = re.compile(r'^=\s*(كتاب[^=]+?)\s*=\s*(.*)$')


def loose(text):
    """A pattern for [text] whatever harakat sit on its letters, in any order."""
    return ''.join(
        re.escape(c) + '[ً-ْ]*' if c != ' ' else r'\s+' for c in text
    )


_SALLA = r'-\s*' + loose('صلى الله عليه وسلم') + r'\s*[ً-ْ]?\s*-'
MUQADDIMA_BAAB = re.compile(_SALLA + r'\s*(' + loose('باب') + r'[^-]{2,40}?)\s*' + _SALLA)
# ... of which these are book-level, like a "كتاب"; the rest are parts.
MUQADDIMA_BOOK_LEVEL = {'باب الصلاة', 'باب الجنائز'}


def plain(text):
    return DIACRITICS.sub('', text)


def clean_lines(text, key):
    for raw in text.split('\n'):
        line = PAGE_MARK.sub('', raw).strip()
        if not line or SEPARATOR.match(line):
            continue
        if key.endswith('muqaddima_hadramiyya'):
            # Break the inline chapter markers out onto lines of their own.
            parts = MUQADDIMA_BAAB.split(line)
            for i, part in enumerate(parts):
                part = part.strip()
                if part:
                    yield plain(part) if i % 2 else part
        else:
            yield line


def balance(title, opening, closing):
    """Drops a bracket pair's characters when they don't pair up."""
    if title.count(opening) != title.count(closing):
        title = title.replace(opening, '').replace(closing, '')
    return title


def tidy(title):
    title = FOOTNOTE.sub('', title).replace('*', '')
    title = title.replace('"', '').replace('”', '').replace('{', '').replace('}', '')
    for opening, closing in ('()', '[]'):
        title = balance(title, opening, closing)
    return re.sub(r'\s+', ' ', title).strip(' :،.-')


def opening_words(text):
    """A faṣl's title: its opening words. The matn a commentary quotes in
    brackets — "(وفرائض الغسل ثلاثة أشياء) : أحدها ..." — is the title when
    the text opens with it; otherwise cut at the first full stop."""
    text = FOOTNOTE.sub('', text).replace('*', '').strip()
    for opening, closing in ('()', '[]'):
        if text.startswith(opening) and closing in text:
            return tidy(text[1:text.index(closing)])
    if ')' in text[:120] and '(' not in text[:text.index(')')]:
        # The dump's own "(فصل ... )" bracket, opened before "فصل".
        text = text[:text.index(')')]
    for stop in ('. ', '؛', ' - ', ' : '):
        text = text.split(stop)[0]
    words = tidy(text).split()
    return ' '.join(words[:TITLE_WORDS]) + ('…' if len(words) > TITLE_WORDS else '')


def heading_of(line):
    """(title, paragraph) when [line] opens a section, else None.

    A short line that starts with كتاب, باب or فصل (brackets and rules
    stripped) is a heading on its own. A long line that starts with فصل is a
    paragraph that opens a faṣl — "فصل وجلود الميتة تطهر ..." — so it stays as
    the section's first paragraph and its first words become the title.
    """
    core = line.strip(LEAD)
    m = HEADING.match(core)
    if not m:
        return None
    kind = m.group(1)
    if len(core) <= MAX_HEADING:
        if kind == 'كتاب' and len(core.split()) > MAX_KITAB_WORDS:
            return None
        # Al-Majmu' runs the author's name on after the title: "باب X * قال".
        title = core.split(' * ')[0].strip(TRAIL).strip()
        if kind == 'فصل' and title != 'فصل':
            return 'فصل: ' + opening_words(title[4:].lstrip('"”}) ')), None
        return tidy(title), None
    if kind == 'باب':
        # Al-Majmu' runs the text on after a bracketed title:
        # "* باب (نية الوضوء) (الطهارة ضربان ...".
        named = re.match(r'^باب\s*[(\[]?\s*([^()\[\]\.،:]{2,80}?)\s*[)\]]', core)
        if named:
            return tidy('باب ' + named.group(1)), line
        return None
    if kind != 'فصل':
        return None
    return 'فصل: ' + opening_words(core[3:].lstrip('"”}) ')), line


def split_headings(lines, inline=None):
    """[(title, [paragraph, ...])] — text before the first heading dropped."""
    sections = []
    for line in lines:
        if inline and (m := inline.match(line)):
            head = (tidy(m.group(1)), m.group(2).strip() or None)
        else:
            head = heading_of(line)
        if head:
            title, first = head
            sections.append((title, [first] if first else []))
        elif sections:
            sections[-1][1].append(line)
    return sections


def split_yaqut(lines):
    """Al-Yaqut al-Nafis marks no chapters: a chapter title is a short bare
    line whose definition ("... لغة: ...") opens the next two lines."""
    bare = re.compile(r'^[^\d٠-٩\(\)\[\]\*:،؛\.\-]{2,30}$')
    sections = []
    for i, line in enumerate(lines):
        nxt = ' '.join(lines[i + 1:i + 3])[:200]
        if bare.match(line) and 'لغة' in nxt:
            sections.append((line, []))
        elif sections:
            sections[-1][1].append(line)
    return sections


def name_bare_headings(sections):
    """Al-Minhaj and al-Rawda mark a faṣl with a lone "فصل" line and no title:
    name it after the opening words of the text that follows. A lone "باب" or
    "كتاب" line is followed by its title on the next line: join the two."""
    named = []
    for title, body in sections:
        if body and title == 'فصل':
            title = 'فصل: ' + opening_words(body[0])
        elif body and title in ('باب', 'كتاب'):
            title, body = tidy(f'{title} {body[0]}'), body[1:]
        named.append((title, body))
    return named


def level_of(key, title):
    if title.startswith('كتاب'):
        return 1
    if key.endswith('muqaddima_hadramiyya') and plain(title) in MUQADDIMA_BOOK_LEVEL:
        return 1
    return 2


def sections_of(key, text):
    """[(title, level, [paragraph, ...])] for one book."""
    lines = list(clean_lines(text, key))
    if key.endswith('al_yaqut_al_nafis'):
        # No "كتاب" anywhere: every chapter is a row of its own.
        return [(t, 1, b) for t, b in split_yaqut(lines) if b]
    inline = MUQADDIMA_INLINE if key.endswith('muqaddima_hadramiyya') else None
    raw = [
        (t, level_of(key, t), b)
        for t, b in name_bare_headings(split_headings(lines, inline))
    ]

    sections = []
    for title, level, body in raw:
        prev = sections[-1] if sections else None
        if prev and prev[1] == 1 and not prev[2] and level == 1:
            # An empty book heading straight before another: the dump set the
            # title twice ("كتاب أحكام البيوع وغيرها ..." then "كتاب أحكام
            # البيوع"). Keep the first, fuller title over the second's text.
            sections[-1] = (prev[0], 1, body)
        elif body or level == 1:
            sections.append((title, level, body))

    # Al-Majmu' opens straight on its first باب, under no heading: that book
    # is always Tahara.
    if sections and sections[0][1] != 1:
        sections.insert(0, ('كتاب الطهارة', 1, []))
    return sections


def main():
    if os.path.exists(OUT):
        os.remove(OUT)
    db = sqlite3.connect(OUT)
    db.execute(
        'CREATE TABLE section (book TEXT NOT NULL, idx INTEGER NOT NULL, '
        'title TEXT NOT NULL, level INTEGER NOT NULL, body BLOB NOT NULL, '
        'PRIMARY KEY (book, idx))'
    )
    for path in sorted(glob.glob(os.path.join(SRC, '*.txt'))):
        key = os.path.splitext(os.path.basename(path))[0]
        if key.startswith('safinat'):
            continue
        with open(path, encoding='utf-8') as f:
            sections = sections_of(key, f.read())
        for idx, (title, level, body) in enumerate(sections):
            blob = zlib.compress('\n'.join(body).encode('utf-8'), 9)
            db.execute(
                'INSERT INTO section VALUES (?, ?, ?, ?, ?)',
                (key, idx, title, level, blob),
            )
        heads = sum(1 for _, level, _ in sections if level == 1)
        print(f'{key}: {heads} books, {len(sections)} sections', file=sys.stderr)
    db.commit()
    db.execute('VACUUM')
    db.close()
    print(f'{OUT}: {os.path.getsize(OUT) // 1024} KB', file=sys.stderr)


if __name__ == '__main__':
    main()
