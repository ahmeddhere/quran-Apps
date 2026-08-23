import '../../../core/database/app_database.dart';

/// The `audio_downloads` table: its column names and its schema history.
///
/// One row per (reciter, surah, ayah) — see [Reciter] and `DownloadManager`
/// for why the grain is per-ayah rather than per-surah. Lives in
/// [AppDatabase], not the bundled `quran.db`: downloaded audio is exactly the
/// kind of user-created state that database is not safe to keep, since a
/// shipped Quran-data update replaces it wholesale.
class AudioDownloadTable {
  const AudioDownloadTable._();

  static const String name = 'audio_downloads';

  static const String columnId = 'id';
  static const String columnReciterKey = 'reciter_key';
  static const String columnSurahNumber = 'surah_number';
  static const String columnAyahNumber = 'ayah_number';
  static const String columnStatus = 'status';
  static const String columnAudio = 'audio';
  static const String columnByteSize = 'byte_size';
  static const String columnUpdatedAt = 'updated_at';

  static const List<SchemaMigration> migrations = [
    SchemaMigration(
      version: 2,
      statements: [
        '''
        CREATE TABLE $name (
          $columnId INTEGER PRIMARY KEY AUTOINCREMENT,
          $columnReciterKey TEXT NOT NULL,
          $columnSurahNumber INTEGER NOT NULL CHECK ($columnSurahNumber BETWEEN 1 AND 114),
          $columnAyahNumber INTEGER NOT NULL CHECK ($columnAyahNumber >= 1),
          $columnStatus TEXT NOT NULL CHECK (
            $columnStatus IN ('pending', 'downloading', 'completed', 'failed')
          ),
          $columnAudio BLOB,
          $columnByteSize INTEGER,
          $columnUpdatedAt INTEGER NOT NULL
        )
        ''',
        // The "already downloaded" check and the row identity a worker
        // upserts against — one row per ayah per reciter, never a duplicate.
        '''
        CREATE UNIQUE INDEX idx_${name}_identity
          ON $name ($columnReciterKey, $columnSurahNumber, $columnAyahNumber)
        ''',
        // Covers progress/outstanding-worklist queries, which filter by
        // reciter and status together on every call.
        '''
        CREATE INDEX idx_${name}_reciter_status
          ON $name ($columnReciterKey, $columnStatus)
        ''',
      ],
    ),
  ];
}
