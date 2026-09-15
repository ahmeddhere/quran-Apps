import '../../../core/constants/mushaf.dart';
import '../../../core/database/app_database.dart';
import 'tag_table.dart';

/// The `ayah_tags` table: the many-to-many link between ayahs and [TagTable]
/// rows, and its schema history.
///
/// Ships in the same version as [TagTable] — the two only ever make sense
/// together, so there is no version where one exists without the other.
class AyahTagTable {
  const AyahTagTable._();

  static const String name = 'ayah_tags';

  static const String columnId = 'id';
  static const String columnTagId = 'tag_id';
  static const String columnSurahId = 'surah_id';
  static const String columnAyahNumber = 'ayah_number';
  static const String columnPageNumber = 'page_number';
  static const String columnCreatedAt = 'created_at';

  /// Mushaf page order — 1 → 604 — the order a tag's ayah list reads in, so
  /// page 1 is always at the top and page 604 always at the bottom regardless
  /// of when each ayah was tagged. Ties (several ayahs tagged on one page)
  /// fall back to surah, then ayah, then insertion order, so the sequence is
  /// fully determined and stable across refreshes.
  static const String orderByPage =
      '$columnPageNumber ASC, $columnSurahId ASC, '
      '$columnAyahNumber ASC, $columnId ASC';

  static const List<SchemaMigration> migrations = [
    SchemaMigration(
      version: 2,
      statements: [
        '''
        CREATE TABLE $name (
          $columnId INTEGER PRIMARY KEY AUTOINCREMENT,
          $columnTagId INTEGER NOT NULL
            REFERENCES ${TagTable.name} (${TagTable.columnId})
            ON DELETE CASCADE,
          $columnSurahId INTEGER NOT NULL CHECK ($columnSurahId BETWEEN 1 AND 114),
          $columnAyahNumber INTEGER NOT NULL CHECK ($columnAyahNumber >= 1),
          $columnPageNumber INTEGER NOT NULL
            CHECK ($columnPageNumber BETWEEN ${Mushaf.firstPage} AND ${Mushaf.lastPage}),
          $columnCreatedAt INTEGER NOT NULL
        )
        ''',
        // One row per ayah-per-tag: this is what "prevent duplicate ayah
        // assignments" means at the database level — tagging the same ayah
        // with the same tag twice cannot produce two rows.
        '''
        CREATE UNIQUE INDEX idx_${name}_unique
          ON $name ($columnTagId, $columnSurahId, $columnAyahNumber)
        ''',
        // Covers "every ayah under this tag". The list is re-sorted by page on
        // read (see [orderByPage]); these lists are per-tag and small, so the
        // sort is not worth its own index.
        '''
        CREATE INDEX idx_${name}_tag
          ON $name ($columnTagId, $columnCreatedAt DESC)
        ''',
        // Covers "every tag this ayah carries" — the picker sheet's checkbox
        // state.
        '''
        CREATE INDEX idx_${name}_ayah
          ON $name ($columnSurahId, $columnAyahNumber)
        ''',
      ],
    ),
  ];
}
