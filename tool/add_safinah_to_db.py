"""Stores Safinat al-Najaa's hand-set text inside assets/quran_app.db.

Safinat is the one fiqh book that is not split into `section` rows by
tool/build_fiqh_db.py: its text is hand-set markdown-ish ("## heading",
"**bold**" lines) that the app parses whole with FiqhText, so it keeps that
exact text, in the `fiqh_text` table (one row per book, the file's contents
as TEXT). FiqhBookTexts reads it from there.

    python tool/add_safinah_to_db.py path/to/safinat_al_naja.txt

Safe to run again: the row is replaced. The database is opened in place, so
make sure the app is not running against it.
"""

import os
import sqlite3
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DB = os.path.join(ROOT, 'assets', 'quran_app.db')
BOOK = 'safinat_al_naja'


def main(source):
    with open(source, encoding='utf-8', newline='') as f:
        text = f.read()
    con = sqlite3.connect(DB)
    try:
        con.execute(
            'CREATE TABLE IF NOT EXISTS fiqh_text ('
            'book TEXT PRIMARY KEY, body TEXT NOT NULL)'
        )
        con.execute(
            'INSERT OR REPLACE INTO fiqh_text (book, body) VALUES (?, ?)',
            (BOOK, text),
        )
        con.commit()
        stored = con.execute(
            'SELECT body FROM fiqh_text WHERE book = ?', (BOOK,)
        ).fetchone()[0]
    finally:
        con.close()
    assert stored == text, 'stored text differs from the source file'
    print(f'{BOOK}: {len(text.encode("utf-8"))} bytes stored in {DB}')


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
