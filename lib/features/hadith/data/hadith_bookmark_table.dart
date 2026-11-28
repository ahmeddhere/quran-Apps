import '../../../core/database/app_database.dart';

/// The `hadith_bookmarks` table: the hadiths a reader has saved to come back
/// to, newest first.
///
/// Laid out like `hadith_notes` (see `HadithNoteTable`): `hadith_id` points
/// into the bundled, read-only `assets/hadith.db` — another database file,
/// so no `FOREIGN KEY` — and `hadith_key` beside it lets
/// `HadithUserDataReconciler` move the bookmark with its hadith if that
/// database renumbers its rows. No `UNIQUE` on `hadith_id` for the same
/// reason: a renumbering re-points rows one by one, and a constraint could
/// stop it half way. One bookmark per hadith is kept by the repository.
///
/// Ships at version 21, the next free number after `TafsirTimingTable`'s 20.
class HadithBookmarkTable {
  const HadithBookmarkTable._();

  static const String name = 'hadith_bookmarks';

  static const String columnId = 'id';
  static const String columnHadithId = 'hadith_id';
  static const String columnHadithKey = 'hadith_key';
  static const String columnCreatedAt = 'created_at';

  static const List<SchemaMigration> migrations = [
    SchemaMigration(
      version: 21,
      statements: [
        '''
        CREATE TABLE $name (
          $columnId INTEGER PRIMARY KEY AUTOINCREMENT,
          $columnHadithId INTEGER NOT NULL,
          $columnHadithKey TEXT,
          $columnCreatedAt INTEGER NOT NULL
        )
        ''',
        'CREATE INDEX idx_${name}_hadith ON $name ($columnHadithId)',
        'CREATE INDEX idx_${name}_hadith_key ON $name ($columnHadithKey)',
      ],
    ),
  ];
}
