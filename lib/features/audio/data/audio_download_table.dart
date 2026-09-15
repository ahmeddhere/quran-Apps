import '../../../core/database/app_database.dart';

/// The `audio_downloads` table: which reciter/file pairs have actually been
/// written to disk, and its schema history.
///
/// See `BookmarkTable` for why the feature owns its own DDL. This ships at
/// version 3 — the app's schema was already at version 2 for `tags`/
/// `ayah_tags` before this table existed, so a fresh install runs every step
/// and an upgrading one runs only this.
class AudioDownloadTable {
  const AudioDownloadTable._();

  static const String name = 'audio_downloads';

  static const String columnId = 'id';
  static const String columnReciterId = 'reciter_id';
  static const String columnFileName = 'file_name';
  static const String columnDownloadedAt = 'downloaded_at';

  static const List<SchemaMigration> migrations = [
    SchemaMigration(
      version: 3,
      statements: [
        '''
        CREATE TABLE $name (
          $columnId INTEGER PRIMARY KEY AUTOINCREMENT,
          $columnReciterId INTEGER NOT NULL,
          $columnFileName TEXT NOT NULL,
          $columnDownloadedAt INTEGER NOT NULL
        )
        ''',
        // One row per reciter/file pair — what makes recording the same
        // download twice a no-op at the database level rather than
        // something every caller has to check for first.
        '''
        CREATE UNIQUE INDEX idx_${name}_reciter_file
          ON $name ($columnReciterId, $columnFileName)
        ''',
      ],
    ),
  ];
}
