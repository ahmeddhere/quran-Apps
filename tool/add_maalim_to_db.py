"""Adds Ma'alim as-Sunnah an-Nabawiyyah (Salih Ahmad ash-Shami) as the tenth
hadith book of assets/quran_app.db.

    python tool/add_maalim_to_db.py [--db assets/quran_app.db]

The source is tool/maalim/maalim_vol1.json: volume one of the printed book,
hadith 1-1316, read off the scan. Safe to run again: it replaces the book's
own rows and leaves the Nine Books' alone. Their ids never move, since this
book's come after all of them.

How the print maps onto the tables:
  * a Kitab - or each Fasl of a Kitab that has them - is a chapter; a Baab,
    or a verse heading of Kitab at-Tafsir, is a baab,
  * arabic_text = the hadith, then (the markup's "tail", on its own lines) the
    print's source line "[خ٨، م١٦]" and its other wordings, marked □,
  * hadith_related links each hadith with the narrations that line cites,
  * grade: the print's own verdict. It prints none for a hadith of the
    Sahihayn, only the mark ق / خ / م; that is stored in words.
"""

import argparse
import json
import os
import re
import sqlite3

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, "tool", "maalim", "maalim_vol1.json")
BOOK_ID = 10
MARKS = re.compile("[ً-ْٰـ]")
# An isnad longer than this before the first quotation is a story, not a chain.
MAX_ISNAD = 170


def layout(h):
    """(arabic_text, sanad, markup) - offsets as build_hadith_db_books9.flatten."""
    main = "\n".join(h["text"])
    tail = "\n".join(([h["refs"]] if h["refs"] else []) + h.get("notes", []))
    quote = main.find("«")
    isnad = main[:quote].rstrip() if 0 < quote <= MAX_ISNAD else ""
    start = quote if isnad else 0
    text = main + ("\n" + tail if tail else "")
    spans = [["q", m.start(), m.end()] for m in re.finditer("﴿[^﴿﴾]*﴾", text)]
    return text, isnad or None, {"r": [len(isnad), start, len(main)], "s": spans}


def grades(h, book_name):
    """[(grader, verdict)] as printed, or the Sahihayn's mark in words. Credited to
    the book itself where it doesn't say whose verdict it is."""
    printed = h.get("grades", [])
    refs = h["refs"] + " ".join(h.get("notes", []))
    if not printed:
        if "باب" in refs or "معلق" in refs or "مقدمة" in refs:
            return []
        bukhari = re.search("(?<!م)خ[٠-٩]", refs)
        muslim = re.search("م[٠-٩]", refs)
        if bukhari and muslim:
            return [("البخاري ومسلم", "صحيح، متفق عليه")]
        if bukhari:
            return [("البخاري", "صحيح، رواه البخاري")]
        if muslim and not re.search("حم[٠-٩]", refs):
            return [("مسلم", "صحيح، رواه مسلم")]
        return []
    out = []
    for verdict in printed:
        said = re.match(r"قال (الذهبي)\s*[:،]\s*(.*)", verdict)
        if said:
            out.append((said[1], said[2]))
        elif "(ناصر)" in verdict:
            out.append(("الألباني", verdict.replace("(ناصر)", "").strip()))
        elif "(شعيب)" in verdict:
            out.append(("شعيب الأرنؤوط", verdict.replace("(شعيب)", "").strip()))
        # The author's introduction (p. 21) names whose verdicts he prints.
        elif re.search("(?:د|ت|ن|جه)[٠-٩]", refs):
            out.append(("الألباني", verdict))
        elif re.search("مي[٠-٩]", refs):
            out.append(("حسين أسد", verdict))
        elif re.search("حم[٠-٩]", refs):
            out.append(("شعيب الأرنؤوط", verdict))
        else:
            out.append((book_name, verdict))
    return out


def narrator_of(db, h, text):
    """The Companion, from a cited narration - only if this text names him."""
    opening = MARKS.sub("", text)[:110]
    for key in h["cites"]:
        row = db.execute(
            "SELECT narrator, hadith_type FROM hadith WHERE hadith_key = ?", (key,)
        ).fetchone()
        if row and row[0]:
            names = [w for w in MARKS.sub("", row[0]).split() if len(w) > 3]
            if any(w in opening for w in names):
                return row
    return None, None


def remove_book(db):
    own = "SELECT id FROM hadith WHERE book_id = ?"
    for table in ("hadith_grades", "hadith_markup", "hadith_related"):
        db.execute(f"DELETE FROM {table} WHERE hadith_id IN ({own})", (BOOK_ID,))
    db.execute("DELETE FROM hadith WHERE book_id = ?", (BOOK_ID,))
    db.execute(
        "DELETE FROM hadith_baabs WHERE chapter_id IN "
        "(SELECT id FROM hadith_chapters WHERE book_id = ?)",
        (BOOK_ID,),
    )
    db.execute("DELETE FROM hadith_chapters WHERE book_id = ?", (BOOK_ID,))
    db.execute("DELETE FROM hadith_books WHERE id = ?", (BOOK_ID,))


def add_hadith(db, book, chapter_id, baab_id, h):
    key = f"{book['slug']}:{h['n']}"
    text, sanad, markup = layout(h)
    narrator, kind = narrator_of(db, h, text)
    # The same wording as a cited narration: that narration's English fits.
    english = db.execute(
        "SELECT translation_text FROM hadith WHERE hadith_key = ?", (h.get("same_as"),)
    ).fetchone()
    verdicts = grades(h, book["name_ar"])
    hadith_id = db.execute(
        "INSERT INTO hadith (book_id, chapter_id, baab_id, hadith_number, reference, "
        "narrator, arabic_text, translation_text, grade, sanad_text, hadith_key, "
        "volume_page, hadith_type) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)",
        (
            BOOK_ID, chapter_id, baab_id, h["n"], f"{book['name_en']} {h['n']}",
            narrator, text, english[0] if english else None,
            verdicts[0][1] if verdicts else None, sanad, key,
            f"{book['volume']}/{h['page']}", kind,
        ),
    ).lastrowid
    db.execute(
        "INSERT INTO hadith_markup VALUES (?,?)",
        (hadith_id, json.dumps(markup, separators=(",", ":"))),
    )
    for grader, verdict in verdicts:
        db.execute(
            "INSERT INTO hadith_grades (hadith_id, hadith_key, grader, grade, source, raw) "
            "VALUES (?,?,?,?,?,?)",
            (hadith_id, key, grader, verdict, "maalim", verdict),
        )
    db.executemany(
        "INSERT OR IGNORE INTO hadith_related SELECT ?, id, 1 FROM hadith WHERE hadith_key = ?",
        [(hadith_id, cited) for cited in h["cites"]],
    )


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--db", default=os.path.join(ROOT, "assets", "quran_app.db"))
    path = parser.parse_args().db
    with open(DATA, encoding="utf-8") as f:
        book = json.load(f)

    db = sqlite3.connect(path)
    db.execute("PRAGMA journal_mode = DELETE")
    with db:
        remove_book(db)
        db.execute(
            "INSERT INTO hadith_books VALUES (?,?,?,?,?)",
            (BOOK_ID, book["slug"], book["name_ar"], book["name_en"], BOOK_ID),
        )
        for c, chapter in enumerate(book["chapters"], 1):
            chapter_id = db.execute(
                "INSERT INTO hadith_chapters (book_id, chapter_number, source_id, title_ar) "
                "VALUES (?,?,?,?)",
                (BOOK_ID, c, str(c), chapter["title"]),
            ).lastrowid
            for b, baab in enumerate(chapter["baabs"], 1):
                baab_id = db.execute(
                    "INSERT INTO hadith_baabs (chapter_id, baab_number, title_ar) VALUES (?,?,?)",
                    (chapter_id, str(b), baab["title"]),
                ).lastrowid
                for h in baab["hadiths"]:
                    add_hadith(db, book, chapter_id, baab_id, h)

    def count(sql):
        return db.execute(sql, (BOOK_ID,)).fetchone()[0]

    print("chapters", count("SELECT COUNT(*) FROM hadith_chapters WHERE book_id = ?"))
    print("baabs", count(
        "SELECT COUNT(*) FROM hadith_baabs b JOIN hadith_chapters c "
        "ON c.id = b.chapter_id WHERE c.book_id = ?"))
    for label, column in (("hadith", "*"), ("graded", "grade"),
                          ("with narrator", "narrator"), ("with English", "translation_text")):
        print(label, count(f"SELECT COUNT({column}) FROM hadith WHERE book_id = ?"))
    print("integrity", db.execute("PRAGMA quick_check").fetchone()[0])
    db.close()


if __name__ == "__main__":
    main()
