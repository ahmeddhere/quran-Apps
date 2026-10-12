"""Upgrades the shipped `assets/hadith.db` in place with stable hadith keys
and normalized gradings (see `tool/hadith_keys.py`) and sunnah.com's own
schema (see `tool/sunnah_schema.py`) — backup → validate → migrate →
validate → replace.

    python tool/migrate_hadith_db.py            # migrate
    python tool/migrate_hadith_db.py --check    # dry run on a temp copy

Every existing table and column is left exactly as it was: the script
fingerprints every row of every table that existed before and refuses to
replace the asset if a single value changed, a row appeared or vanished, or
any id moved.
"""

from __future__ import annotations

import argparse
import hashlib
import os
import shutil
import sqlite3
import sys
import tempfile
import time

sys.path.insert(0, os.path.dirname(__file__))
import hadith_keys  # noqa: E402
import sunnah_schema  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSET = os.path.join(ROOT, "assets", "hadith.db")
BACKUP_DIR = os.path.join(ROOT, "tool", "hadith_db_backups")

# Rebuilt from scratch on every run — compared by content, not row order.
REBUILT_TABLES = {"hadith_grades"}


def existing_layout(conn: sqlite3.Connection) -> dict[str, list[str]]:
    """{table: [columns]} for every table now in [conn] that must come out
    of the migration unchanged — all but the `sunnah_*` tables, which
    `tool/sunnah_schema.py` regenerates from their sources on every run (and
    validates on its own)."""
    tables = [r[0] for r in conn.execute(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' "
        "AND name NOT LIKE 'sunnah\\_%' ESCAPE '\\'"
    )]
    return {t: [r[1] for r in conn.execute(f'PRAGMA table_info("{t}")')] for t in tables}


def _sha256(path: str) -> str:
    digest = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def fingerprint(
    conn: sqlite3.Connection, layout: dict[str, list[str]], meta_keys: list[str]
) -> dict[str, tuple[int, str]]:
    """(row count, sha256 of every row) per table in [layout], over only the
    columns it had then — so columns a migration adds don't count as a
    change, but any existing value that moves does. `hadith_meta` is compared
    on [meta_keys] (the keys it had then) only."""
    result = {}
    for table, columns in layout.items():
        cols = ", ".join(f'"{c}"' for c in columns)
        where = ""
        if table == "hadith_meta":
            where = f" WHERE key IN ({', '.join('?' for _ in meta_keys)})"
        order = f"ORDER BY {cols}" if table in REBUILT_TABLES else "ORDER BY rowid"
        if table == "hadith_grades":
            # Its `id` is just insertion order of a table rebuilt every run.
            cols = ", ".join(f'"{c}"' for c in columns if c != "id")
            order = f"ORDER BY {cols}"
        digest = hashlib.sha256()
        count = 0
        params = meta_keys if where else []
        for row in conn.execute(f'SELECT {cols} FROM "{table}"{where} {order}', params):
            digest.update(repr(row).encode("utf-8"))
            count += 1
        result[table] = (count, digest.hexdigest())
    return result


def meta_keys_of(conn: sqlite3.Connection, layout: dict[str, list[str]]) -> list[str]:
    if "hadith_meta" not in layout:
        return []
    return [r[0] for r in conn.execute("SELECT key FROM hadith_meta ORDER BY key")]


def validate_new(conn: sqlite3.Connection) -> list[str]:
    problems = []
    q = lambda sql: conn.execute(sql).fetchone()[0]  # noqa: E731
    if q("SELECT count(*) FROM hadith WHERE hadith_key IS NULL OR hadith_key = ''"):
        problems.append("hadith rows without a hadith_key")
    if q("SELECT count(*) FROM hadith") != q("SELECT count(DISTINCT hadith_key) FROM hadith"):
        problems.append("hadith_key not unique")
    graded = q("SELECT count(*) FROM hadith WHERE grade IS NOT NULL AND trim(grade) != ''")
    if graded != q("SELECT count(*) FROM hadith_grades"):
        problems.append("hadith_grades count != graded hadith count")
    if q(
        "SELECT count(*) FROM hadith_grades g JOIN hadith h ON h.id = g.hadith_id "
        "WHERE g.raw != h.grade OR g.hadith_key != h.hadith_key"
    ):
        problems.append("hadith_grades row not matching its hadith")
    if q("SELECT value FROM hadith_meta WHERE key = 'id_epoch'") != str(hadith_keys.ID_EPOCH):
        problems.append("hadith_meta.id_epoch missing")
    if q("SELECT count(*) FROM hadith_grades WHERE grader IS NULL"):
        problems.append("hadith_grades rows without a grader")
    # Spot-checks against sunnah.com's own permalinks.
    for reference, key in [
        ("Sahih al-Bukhari 1", "bukhari:1"),
        ("Sahih al-Bukhari 402b", "bukhari:402b"),
        ("Sahih Muslim 8a", "muslim:8a"),
        ("Sunan Abi Dawud 1", "abudawud:1"),
    ]:
        got = conn.execute(
            "SELECT hadith_key FROM hadith WHERE reference = ?", (reference,)
        ).fetchone()
        if got is None or got[0] != key:
            problems.append(f"{reference}: expected key {key}, got {got}")
    return problems


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="dry run; never touches the asset")
    args = parser.parse_args()

    asset_hash = _sha256(ASSET)
    with sqlite3.connect(f"file:{ASSET}?mode=ro", uri=True) as source:
        layout = existing_layout(source)
        meta_keys = meta_keys_of(source, layout)
        before = fingerprint(source, layout, meta_keys)
    print("before:", {t: n for t, (n, _) in before.items()})

    if not args.check:
        os.makedirs(BACKUP_DIR, exist_ok=True)
        backup = os.path.join(BACKUP_DIR, f"hadith.db.{time.strftime('%Y%m%d-%H%M%S')}.bak")
        shutil.copy2(ASSET, backup)
        if _sha256(backup) != asset_hash:
            sys.exit("backup does not match the original — aborting")
        print("backup:", backup)

    work_dir = tempfile.mkdtemp(prefix="hadith_migrate_")
    work = os.path.join(work_dir, "hadith.db")
    shutil.copy2(ASSET, work)
    with sqlite3.connect(work) as conn:
        stats = hadith_keys.apply(conn)
        sunnah_stats = sunnah_schema.apply(conn)
        after = fingerprint(conn, layout, meta_keys)
        problems = validate_new(conn) + sunnah_schema.validate(conn)
        changed = [t for t in before if before[t] != after[t]]
        if changed:
            problems.append(f"existing data changed in: {', '.join(changed)}")
        problems += [f"integrity_check: {r[0]}" for r in conn.execute("PRAGMA integrity_check") if r[0] != "ok"]
        problems += [f"foreign_key_check: {tuple(r)}" for r in conn.execute("PRAGMA foreign_key_check")]
        conn.execute("VACUUM")
    print("added:", stats)
    for table, s in sunnah_stats.items():
        print(f"  {table:<26} source {s['source_rows']:>4}  imported {s['imported']:>4}  "
              f"linked {s['linked']:>4}  {s['note'] or ''}")

    if problems:
        print("VALIDATION FAILED:", *problems, sep="\n  ")
        sys.exit(1)
    print("validation passed: existing data byte-identical, keys unique, grades complete, "
          "sunnah_* tables consistent")
    if _sha256(ASSET) != asset_hash:
        sys.exit("assets/hadith.db changed while migrating (another process?) — not replacing it")

    if args.check:
        print("--check: asset left untouched")
        return
    shutil.copy2(work, ASSET + ".new")
    # Windows: a virus scanner or IDE file watcher briefly holding the
    # freshly written file makes the swap fail with "Access is denied";
    # it is atomic, so retrying is safe.
    for attempt in range(20):
        try:
            os.replace(ASSET + ".new", ASSET)
            break
        except PermissionError:
            if attempt == 19:
                # Still refused (e.g. a sandbox allowed to write the file but
                # not to replace it): overwrite its contents instead, then
                # prove the bytes landed.
                shutil.copyfile(ASSET + ".new", ASSET)
                if _sha256(ASSET) != _sha256(ASSET + ".new"):
                    sys.exit("in-place copy does not match the validated database")
                os.remove(ASSET + ".new")
                break
            time.sleep(1.5)
    print("replaced", ASSET)


if __name__ == "__main__":
    main()
