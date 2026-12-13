import '../../../core/constants/mushaf.dart';
import '../../../core/database/app_database.dart';

/// The `last_pages` table: the Mushaf pages read most recently.
///
/// Quran for Android's layout (`_ID`, `page` UNIQUE, `added_date`), so its
/// backup's `recentPages` restore here as-is. One row per page; re-reading a
/// page moves its [columnAddedDate] forward instead of adding a row.
class LastPageTable {
  const LastPageTable._();

  static const String name = 'last_pages';

  static const String columnId = '_ID';
  static const String columnPage = 'page';

  /// Epoch milliseconds.
  static const String columnAddedDate = 'added_date';

  static const String orderByNewest = '$columnAddedDate DESC, $columnId DESC';

  static const List<SchemaMigration> migrations = [
    SchemaMigration(
      version: 22,
      statements: [
        '''
        CREATE TABLE $name (
          $columnId INTEGER PRIMARY KEY AUTOINCREMENT,
          $columnPage INTEGER NOT NULL UNIQUE
            CHECK ($columnPage BETWEEN ${Mushaf.firstPage} AND ${Mushaf.lastPage}),
          $columnAddedDate INTEGER NOT NULL
        )
        ''',
      ],
    ),
  ];
}
