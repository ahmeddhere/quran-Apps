import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';

/// The `hadith_notes` table: a reader's private notes on hadiths, and its
/// schema history.
///
/// `hadith_id` references a row in the bundled, read-only `assets/hadith.db`
/// — a separate database connection entirely, so it's a plain `INTEGER`
/// with no `FOREIGN KEY` (SQLite can't enforce one across two database
/// files), the same relationship `bookmarks.page_number` and
/// `word_notes.surah_number`/`ayah_number` already have to `quran.db`'s
/// own content.
///
/// Ships at version 9, the next free number after `AdkarTable`'s 8 — see
/// `SchemaMigration`'s own doc comment for why a shipped step is never
/// edited, only appended to.
class HadithNoteTable {
  const HadithNoteTable._();

  static const String name = 'hadith_notes';

  static const String columnId = 'id';
  static const String columnHadithId = 'hadith_id';
  static const String columnText = 'text';
  static const String columnCreatedAt = 'created_at';
  static const String columnUpdatedAt = 'updated_at';

  /// The hadith's stable `hadith_key` (see `Hadith.hadithKey`) — what
  /// `HadithUserDataReconciler` re-points [columnHadithId] by whenever
  /// `assets/hadith.db` renumbers its rows. Null for a row saved before
  /// v14 until the reconciler backfills it.
  static const String columnHadithKey = 'hadith_key';

  static const List<SchemaMigration> migrations = [
    SchemaMigration(
      version: 9,
      statements: [
        '''
        CREATE TABLE $name (
          $columnId INTEGER PRIMARY KEY AUTOINCREMENT,
          $columnHadithId INTEGER NOT NULL,
          $columnText TEXT NOT NULL,
          $columnCreatedAt INTEGER NOT NULL,
          $columnUpdatedAt INTEGER NOT NULL
        )
        ''',
        // Covers the one query the notes tab runs on every hadith it opens.
        // Not unique: a hadith can carry several notes.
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
