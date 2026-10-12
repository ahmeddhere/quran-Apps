import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import 'tag_table.dart';

/// The `hadith_tags` table: the many-to-many link between hadiths (rows of
/// the bundled, read-only `assets/hadith.db`) and [TagTable] rows, and its
/// schema history.
///
/// `hadith_id` references a row in `assets/hadith.db` — a separate database
/// connection entirely, so it's a plain `INTEGER` with no `FOREIGN KEY`, the
/// same relationship `HadithNoteTable.columnHadithId` already has. `tag_id`
/// *can* carry a real foreign key: [TagTable] lives in this same user
/// database.
///
/// Ships at version 10, the next free number after `HadithNoteTable`'s 9 —
/// see `SchemaMigration`'s own doc comment for why a shipped step is never
/// edited, only appended to.
class HadithTagTable {
  const HadithTagTable._();

  static const String name = 'hadith_tags';

  static const String columnId = 'id';
  static const String columnTagId = 'tag_id';
  static const String columnHadithId = 'hadith_id';
  static const String columnCreatedAt = 'created_at';

  /// The hadith's stable `hadith_key` (see `Hadith.hadithKey`) — what
  /// `HadithUserDataReconciler` re-points [columnHadithId] by whenever
  /// `assets/hadith.db` renumbers its rows. Null for a row saved before
  /// v14 until the reconciler backfills it.
  static const String columnHadithKey = 'hadith_key';

  static const List<SchemaMigration> migrations = [
    SchemaMigration(
      version: 10,
      statements: [
        '''
        CREATE TABLE $name (
          $columnId INTEGER PRIMARY KEY AUTOINCREMENT,
          $columnTagId INTEGER NOT NULL
            REFERENCES ${TagTable.name} (${TagTable.columnId})
            ON DELETE CASCADE,
          $columnHadithId INTEGER NOT NULL,
          $columnCreatedAt INTEGER NOT NULL
        )
        ''',
        // One row per hadith-per-tag: the same "no duplicate assignment"
        // guarantee `idx_ayah_tags_unique` gives ayah tags.
        '''
        CREATE UNIQUE INDEX idx_${name}_unique
          ON $name ($columnTagId, $columnHadithId)
        ''',
        // Covers "every tag this hadith carries" — the picker sheet's
        // checkbox state.
        '''
        CREATE INDEX idx_${name}_hadith
          ON $name ($columnHadithId)
        ''',
      ],
    ),
    // v14: stable hadith keys — see [columnHadithKey].
    SchemaMigration(
      version: 14,
      statements: [
        'ALTER TABLE $name ADD COLUMN $columnHadithKey TEXT',
        'CREATE INDEX idx_${name}_hadith_key ON $name ($columnHadithKey)',
      ],
    ),
    // v17: databases that were already at v14/v15 before the step above
    // existed never got [columnHadithKey] — add it where it is missing.
    SchemaMigration(version: 17, run: _addMissingHadithKey),
  ];

  static Future<void> _addMissingHadithKey(DatabaseExecutor db) =>
      SchemaMigration.addColumnIfMissing(
        db,
        table: name,
        column: columnHadithKey,
        type: 'TEXT',
      );
}
