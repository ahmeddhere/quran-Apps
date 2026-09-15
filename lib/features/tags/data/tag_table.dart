import '../../../core/database/app_database.dart';

/// The `tags` table: its column names and its schema history.
///
/// See `BookmarkTable` for why the feature owns its own DDL. This ships at
/// version 2 — the app's schema was already at version 1 for `bookmarks`
/// before tags existed, so a fresh install runs both steps and an upgrading
/// one runs only this.
class TagTable {
  const TagTable._();

  static const String name = 'tags';

  static const String columnId = 'id';
  static const String columnName = 'name';
  static const String columnCreatedAt = 'created_at';

  /// Alphabetical — the order the tags list and the picker sheet read in.
  static const String orderByName = '$columnName COLLATE NOCASE ASC';

  static const List<SchemaMigration> migrations = [
    SchemaMigration(
      version: 2,
      statements: [
        // COLLATE NOCASE on the column, not just the index: every comparison
        // against it — the unique index below, and the case-insensitive
        // lookup `getOrCreateTag` runs — then treats "Tijabo" and "tijabo"
        // as the same tag without either side having to lower() first.
        '''
        CREATE TABLE $name (
          $columnId INTEGER PRIMARY KEY AUTOINCREMENT,
          $columnName TEXT NOT NULL COLLATE NOCASE,
          $columnCreatedAt INTEGER NOT NULL
        )
        ''',
        // One tag per name. This is the database-level guarantee behind
        // "prevent duplicate tags" — `getOrCreateTag` checks first, but this
        // is what makes a race between two calls fail safely instead of
        // producing two rows.
        '''
        CREATE UNIQUE INDEX idx_${name}_name
          ON $name ($columnName)
        ''',
      ],
    ),
  ];
}
