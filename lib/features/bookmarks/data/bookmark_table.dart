import '../../../core/constants/mushaf.dart';
import '../../../core/database/app_database.dart';

/// The `bookmarks` table: its column names and its schema history.
///
/// The feature owns its own DDL rather than `AppDatabase` holding a list of
/// every table in the app — the database runs whatever migrations it is handed,
/// so adding a feature that stores something means adding a file like this one
/// and nothing else.
class BookmarkTable {
  const BookmarkTable._();

  static const String name = 'bookmarks';

  static const String columnId = 'id';
  static const String columnPageNumber = 'page_number';
  static const String columnSurahId = 'surah_id';
  static const String columnAyahNumber = 'ayah_number';
  static const String columnJuzNumber = 'juz_number';
  static const String columnLabel = 'label';
  static const String columnCreatedAt = 'created_at';
  static const String columnUpdatedAt = 'updated_at';

  /// Newest first — the order the list is read in, so the index below serves
  /// the query without a sort step.
  static const String orderByNewest = '$columnCreatedAt DESC, $columnId DESC';

  /// The whole schema history. Never edit a shipped step; append a new one.
  static const List<SchemaMigration> migrations = [
    SchemaMigration(
      version: 1,
      statements: [
        // - id is the surrogate primary key: stable across an edit of the
        //   row's page context, and what Dismissible keys the list rows on.
        // - The CHECK constraints are the last line of defence for the Mushaf's
        //   own bounds. Every writer clamps first, so a violation here means a
        //   bug rather than bad user input, and it is better to fail the insert
        //   than to store a page that cannot be opened.
        // - Timestamps are epoch milliseconds (INTEGER), not TEXT: they sort
        //   and compare numerically, which an ISO-8601 string only does by
        //   accident of formatting.
        '''
        CREATE TABLE $name (
          $columnId INTEGER PRIMARY KEY AUTOINCREMENT,
          $columnPageNumber INTEGER NOT NULL
            CHECK ($columnPageNumber BETWEEN ${Mushaf.firstPage} AND ${Mushaf.lastPage}),
          $columnSurahId INTEGER NOT NULL CHECK ($columnSurahId BETWEEN 1 AND 114),
          $columnAyahNumber INTEGER NOT NULL CHECK ($columnAyahNumber >= 1),
          $columnJuzNumber INTEGER NOT NULL CHECK ($columnJuzNumber BETWEEN 1 AND 30),
          $columnLabel TEXT,
          $columnCreatedAt INTEGER NOT NULL,
          $columnUpdatedAt INTEGER NOT NULL
        )
        ''',
        // One bookmark per Mushaf page. This is what makes the reader's
        // top-bar button a toggle rather than a way to pile up duplicates, and
        // it is enforced by the database rather than by whoever writes next.
        '''
        CREATE UNIQUE INDEX idx_${name}_page_number
          ON $name ($columnPageNumber)
        ''',
        // Covers the list's ORDER BY, which is every read the app makes.
        '''
        CREATE INDEX idx_${name}_created_at
          ON $name ($columnCreatedAt DESC)
        ''',
        // For "what have I saved in this Surah / this Juz'" — the grouping the
        // bookmarks list is most likely to grow into.
        '''
        CREATE INDEX idx_${name}_surah_ayah
          ON $name ($columnSurahId, $columnAyahNumber)
        ''',
        '''
        CREATE INDEX idx_${name}_juz_number
          ON $name ($columnJuzNumber)
        ''',
      ],
    ),
  ];
}
