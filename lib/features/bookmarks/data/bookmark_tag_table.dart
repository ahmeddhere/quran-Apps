import '../../../core/database/app_database.dart';
import '../../tags/data/tag_table.dart';
import 'bookmark_table.dart';

/// The `bookmark_tag` table: which tags each bookmark carries.
///
/// Laid out like Quran for Android's table of the same name (`_ID`,
/// `bookmark_id`, `tag_id`, `added_date`), so a backup made there restores
/// here link for link. Both foreign keys cascade: deleting a bookmark or a tag
/// drops its links rather than leaving rows that point at nothing.
class BookmarkTagTable {
  const BookmarkTagTable._();

  static const String name = 'bookmark_tag';

  static const String columnId = '_ID';
  static const String columnBookmarkId = 'bookmark_id';
  static const String columnTagId = 'tag_id';

  /// Epoch milliseconds.
  static const String columnAddedDate = 'added_date';

  static const List<SchemaMigration> migrations = [
    SchemaMigration(
      version: 22,
      statements: [
        '''
        CREATE TABLE $name (
          $columnId INTEGER PRIMARY KEY AUTOINCREMENT,
          $columnBookmarkId INTEGER NOT NULL
            REFERENCES ${BookmarkTable.name} (${BookmarkTable.columnId})
            ON DELETE CASCADE,
          $columnTagId INTEGER NOT NULL
            REFERENCES ${TagTable.name} (${TagTable.columnId})
            ON DELETE CASCADE,
          $columnAddedDate INTEGER NOT NULL,
          UNIQUE ($columnBookmarkId, $columnTagId)
        )
        ''',
        '''
        CREATE INDEX idx_${name}_tag
          ON $name ($columnTagId)
        ''',
      ],
    ),
  ];
}
