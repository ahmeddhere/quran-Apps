import '../../../core/constants/mushaf.dart';
import '../../../core/database/app_database.dart';
import '../domain/reading_session.dart';

/// The `reading_sessions` table: its column names and its schema history.
///
/// The feature owns its own DDL rather than `AppDatabase` holding a list of
/// every table in the app — the database runs whatever migrations it is
/// handed, so adding a feature that stores something means adding a file
/// like this one and nothing else.
class ReadingSessionTable {
  const ReadingSessionTable._();

  static const String name = 'reading_sessions';

  /// Client-generated (see [ReadingSession.id]), so this is TEXT rather than
  /// an autoincrement surrogate key.
  static const String columnId = 'id';
  static const String columnTitle = 'title';
  static const String columnLastSurah = 'last_surah';
  static const String columnLastAyah = 'last_ayah';
  static const String columnLastPage = 'last_page';
  static const String columnReadingMode = 'reading_mode';
  static const String columnCreatedAt = 'created_at';
  static const String columnLastReadAt = 'last_read_at';
  static const String columnIsActive = 'is_active';

  /// Null on a Mushaf session; all three set on a Hadith one — see
  /// [ReadingSession.hadith].
  static const String columnHadithBookId = 'hadith_book_id';
  static const String columnHadithChapterId = 'hadith_chapter_id';
  static const String columnHadithId = 'hadith_id';

  /// The hadith's stable `hadith_key` (see `Hadith.hadithKey`) — what
  /// `HadithUserDataReconciler` re-points [columnHadithId] by whenever
  /// `assets/hadith.db` renumbers its rows. Null for a row saved before
  /// v14 until the reconciler backfills it.
  static const String columnHadithKey = 'hadith_key';

  /// Null on a Mushaf or Hadith session; [columnFiqhBook] and
  /// [columnFiqhEntry] both set on a Fiqh one — see [ReadingSession.fiqh].
  static const String columnFiqhBook = 'fiqh_book';
  static const String columnFiqhEntry = 'fiqh_entry';
  static const String columnFiqhEntryTitle = 'fiqh_entry_title';

  /// SQL selecting the rows of one [SessionKind] — what keeps each reader's
  /// active flag apart from the others'.
  static String whereKind(SessionKind kind) => switch (kind) {
    SessionKind.hadith => '$columnHadithId IS NOT NULL',
    SessionKind.fiqh =>
      '$columnHadithId IS NULL AND $columnFiqhBook IS NOT NULL',
    SessionKind.mushaf => '$columnHadithId IS NULL AND $columnFiqhBook IS NULL',
  };

  /// Most recently read first — the order the list is read in.
  static const String orderByRecent = '$columnLastReadAt DESC';

  /// The whole schema history. Never edit a shipped step; append a new one.
  static const List<SchemaMigration> migrations = [
    SchemaMigration(
      version: 7,
      statements: [
        '''
        CREATE TABLE $name (
          $columnId TEXT PRIMARY KEY,
          $columnTitle TEXT NOT NULL,
          $columnLastSurah INTEGER NOT NULL CHECK ($columnLastSurah BETWEEN 1 AND 114),
          $columnLastAyah INTEGER NOT NULL CHECK ($columnLastAyah >= 1),
          $columnLastPage INTEGER NOT NULL
            CHECK ($columnLastPage BETWEEN ${Mushaf.firstPage} AND ${Mushaf.lastPage}),
          $columnReadingMode TEXT NOT NULL,
          $columnCreatedAt INTEGER NOT NULL,
          $columnLastReadAt INTEGER NOT NULL,
          $columnIsActive INTEGER NOT NULL DEFAULT 0 CHECK ($columnIsActive IN (0, 1))
        )
        ''',
        // Covers the list's ORDER BY, which is every read the app makes.
        '''
        CREATE INDEX idx_${name}_last_read_at
          ON $name ($columnLastReadAt DESC)
        ''',
        // At most one row is ever active; enforcing that a scan of the whole
        // table cannot violate is why [activate] runs inside a transaction
        // rather than this being a unique partial index — sqflite's SQLite
        // build does not reliably ship partial index support.
        '''
        CREATE INDEX idx_${name}_is_active
          ON $name ($columnIsActive)
        ''',
      ],
    ),
    // Hadith sessions share this table rather than getting their own, so
    // the Sessions list stays one query and one sort. Plain added columns —
    // nullable, so every existing row reads back as the Mushaf session it was.
    SchemaMigration(
      version: 13,
      statements: [
        'ALTER TABLE $name ADD COLUMN $columnHadithBookId INTEGER',
        'ALTER TABLE $name ADD COLUMN $columnHadithChapterId INTEGER',
        'ALTER TABLE $name ADD COLUMN $columnHadithId INTEGER',
      ],
    ),
    // v14 and v15 are the shared Hadith-tables steps; databases already at
    // them were created before [columnHadithKey] existed, hence it lands in
    // v16.
    SchemaMigration(version: 14),
    SchemaMigration(version: 15),
    // v16: stable hadith keys — see [columnHadithKey].
    SchemaMigration(
      version: 16,
      statements: [
        'ALTER TABLE $name ADD COLUMN $columnHadithKey TEXT',
        'CREATE INDEX idx_${name}_hadith_key ON $name ($columnHadithKey)',
      ],
    ),
    // v18: Fiqh sessions, in the same table for the same reason as Hadith's.
    SchemaMigration(
      version: 18,
      statements: [
        'ALTER TABLE $name ADD COLUMN $columnFiqhBook TEXT',
        'ALTER TABLE $name ADD COLUMN $columnFiqhEntry INTEGER',
        'ALTER TABLE $name ADD COLUMN $columnFiqhEntryTitle TEXT',
      ],
    ),
  ];
}
