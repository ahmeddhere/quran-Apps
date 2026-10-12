# sunnah.com schema dumps

Verbatim copies of the SQL dumps sunnah.com publishes in its open-source
repositories. `tool/sunnah_schema.py` mirrors them into `assets/hadith.db` as
the `sunnah_*` tables.

| File | Repository | Path | Commit |
|---|---|---|---|
| `website/00-samplegitdb.sql` | sunnah-com/website | `db/00-samplegitdb.sql` | 44ebc40373890c62002195c407be6e8d588f4f27 |
| `website/01-hadithTable.sql` | sunnah-com/website | `db/01-hadithTable.sql` | 44ebc40373890c62002195c407be6e8d588f4f27 |
| `website/02-collections.sql` | sunnah-com/website | `db/02-collections.sql` | 44ebc40373890c62002195c407be6e8d588f4f27 |
| `website/03-bookdata.sql` | sunnah-com/website | `db/03-bookdata.sql` | 44ebc40373890c62002195c407be6e8d588f4f27 |
| `api/00-samplegitdb.sql` | sunnah-com/api | `db/00-samplegitdb.sql` | e650dc5acff2e57e0bea45d3bce9ab1cdc57b12f |

SHA-256:

    a390fc8445eba7332503b5e60886ecbd120f94e252691a5a1f527ee62aba636b  website/00-samplegitdb.sql
    f42a18f7e6224cb63b4ccacd522080db29b05a0205333fb9ec57db0f100486e3  website/01-hadithTable.sql
    f083a0b01fe07fe2903b0f64a45572e54fa3b337c83ba45757fcc3fcc7366452  website/02-collections.sql
    260770cba5dcf3ffa2ad5cad01a84db7a1d608b883f001597a71ed2723bee684  website/03-bookdata.sql
    e2e3138f7fe7eb71cd21d10bc82c864976e8949e92e298734a80bef22ad7aab5  api/00-samplegitdb.sql

These are **samples**: hadith rows for Sahih al-Bukhari Kitabs 1–11 only, plus
the collection list. sunnah.com's full data, and its `Narrators`,
`narrator_ahadith` and `clusters` tables, are in no published dump — its
developers page says an offline dump is "not available yet" and the API needs
a key (requested via a GitHub issue). Neither repository carries a license,
and sunnah.com/about §8 does not permit scraping or mass reproduction.

To load a fuller dump later: put its files here under the same names and run
`python tool/migrate_hadith_db.py`.
