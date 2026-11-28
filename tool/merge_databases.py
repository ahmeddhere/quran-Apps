"""Merge assets/quran.db, hadith.db and fiqh_books.db into one SQLite file.

Usage: python tool/merge_databases.py <src_dir> <out_file>

Table and index names are unique across the three sources, so the schema is
copied verbatim and the rows inserted as-is.
"""
import os
import sqlite3
import sys

SOURCES = ["quran", "hadith", "fiqh_books"]

# Derived tables the app rebuilds on the phone, so the APK leaves them out:
# hadith_search (normalized search text) — see hadith_search_index.dart.
SKIP_TABLES = {"hadith_search"}


def main(src_dir: str, out: str) -> None:
    if os.path.exists(out):
        os.remove(out)
    db = sqlite3.connect(out)
    for name in SOURCES:
        db.execute(f"ATTACH DATABASE ? AS src", (os.path.join(src_dir, f"{name}.db"),))
        objs = db.execute(
            "SELECT type, name, sql FROM src.sqlite_master "
            "WHERE sql IS NOT NULL AND name NOT LIKE 'sqlite_%'"
        ).fetchall()
        objs = [o for o in objs if o[1] not in SKIP_TABLES]
        for typ, _, sql in (o for o in objs if o[0] == "table"):
            db.execute(sql)
        for _, tname, _ in (o for o in objs if o[0] == "table"):
            db.execute(f'INSERT INTO main."{tname}" SELECT * FROM src."{tname}"')
        for typ, _, sql in (o for o in objs if o[0] != "table"):
            db.execute(sql)
        db.commit()
        db.execute("DETACH DATABASE src")
    db.execute("VACUUM")
    db.close()


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
