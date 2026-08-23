import 'package:sqflite/sqflite.dart';

import '../../../core/constants/mushaf.dart';
import '../../../core/database/app_database.dart';
import '../domain/bookmark.dart';
import 'bookmark_table.dart';

/// Reads and writes bookmark rows in the user database.
///
/// Mirrors `QuranDatabaseDataSource`: this layer knows SQL and column names,
/// the repository above it knows the domain. Every method translates sqflite's
/// [DatabaseException] into [AppDatabaseException] so nothing storage-shaped
/// escapes past here.
class BookmarkDatabaseDataSource {
  final Database _db;

  const BookmarkDatabaseDataSource(this._db);

  Future<List<Bookmark>> getAll() async {
    final rows = await _guard(
      'read bookmarks',
      () => _db.query(BookmarkTable.name, orderBy: BookmarkTable.orderByNewest),
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  /// Inserts [bookmark], or refreshes the row already on that page.
  ///
  /// An update-then-insert inside one transaction rather than an upsert: the
  /// `ON CONFLICT ... DO UPDATE` syntax needs SQLite 3.24, which Android
  /// releases before 11 do not ship. This is portable and, unlike
  /// `ConflictAlgorithm.replace`, it keeps the original row — replace would
  /// delete and re-insert, resetting both the id and [Bookmark.createdAt] and
  /// jumping the row to the top of a list the user did not reorder.
  Future<Bookmark> upsert(Bookmark bookmark) async {
    final page = Mushaf.clampPage(bookmark.pageNumber);
    // The column is epoch milliseconds, so a DateTime carrying microseconds
    // does not survive the round trip. Truncating here — and handing the
    // truncated value back below — keeps what the caller holds identical to
    // what the next read returns; without it an optimistically inserted row
    // and its stored self sort differently, and the list jumps when the write
    // lands.
    final createdAtMs = bookmark.createdAt.millisecondsSinceEpoch;
    final updatedAtMs = bookmark.updatedAt.millisecondsSinceEpoch;

    final values = <String, Object?>{
      BookmarkTable.columnPageNumber: page,
      BookmarkTable.columnSurahId: bookmark.surahId,
      BookmarkTable.columnAyahNumber: bookmark.ayahNumber,
      BookmarkTable.columnJuzNumber: bookmark.juzNumber,
      BookmarkTable.columnLabel: bookmark.label,
      BookmarkTable.columnUpdatedAt: updatedAtMs,
    };

    return _guard('save bookmark for page $page', () async {
      return _db.transaction((txn) async {
        final updated = await txn.update(
          BookmarkTable.name,
          values,
          where: '${BookmarkTable.columnPageNumber} = ?',
          whereArgs: [page],
        );

        if (updated == 0) {
          final id = await txn.insert(BookmarkTable.name, {
            ...values,
            BookmarkTable.columnCreatedAt: createdAtMs,
          });
          return bookmark.copyWith(
            id: id,
            pageNumber: page,
            createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMs),
            updatedAt: DateTime.fromMillisecondsSinceEpoch(updatedAtMs),
          );
        }

        // Re-read rather than assume: the surviving row keeps its own id and
        // createdAt, which the caller needs in order to show the list in the
        // order the database will return it in next time.
        final rows = await txn.query(
          BookmarkTable.name,
          where: '${BookmarkTable.columnPageNumber} = ?',
          whereArgs: [page],
          limit: 1,
        );
        return _fromRow(rows.first);
      });
    });
  }

  /// Number of rows removed — 0 when the page held no bookmark.
  Future<int> deleteByPage(int pageNumber) {
    return _guard(
      'remove bookmark for page $pageNumber',
      () => _db.delete(
        BookmarkTable.name,
        where: '${BookmarkTable.columnPageNumber} = ?',
        whereArgs: [Mushaf.clampPage(pageNumber)],
      ),
    );
  }

  Future<int> deleteAll() {
    return _guard('clear bookmarks', () => _db.delete(BookmarkTable.name));
  }

  Future<bool> existsForPage(int pageNumber) async {
    final rows = await _guard(
      'look up bookmark for page $pageNumber',
      () => _db.query(
        BookmarkTable.name,
        columns: [BookmarkTable.columnId],
        where: '${BookmarkTable.columnPageNumber} = ?',
        whereArgs: [Mushaf.clampPage(pageNumber)],
        limit: 1,
      ),
    );
    return rows.isNotEmpty;
  }

  /// Inserts rows that do not already have a page, in one transaction.
  ///
  /// Used by the one-off import of the pre-SQLite store: existing rows win, so
  /// running it twice cannot overwrite something saved since.
  Future<int> insertMissing(Iterable<Bookmark> bookmarks) async {
    if (bookmarks.isEmpty) return 0;

    return _guard('import ${bookmarks.length} bookmarks', () async {
      var inserted = 0;
      await _db.transaction((txn) async {
        for (final bookmark in bookmarks) {
          final id = await txn.insert(BookmarkTable.name, {
            BookmarkTable.columnPageNumber: Mushaf.clampPage(
              bookmark.pageNumber,
            ),
            BookmarkTable.columnSurahId: bookmark.surahId,
            BookmarkTable.columnAyahNumber: bookmark.ayahNumber,
            BookmarkTable.columnJuzNumber: bookmark.juzNumber,
            BookmarkTable.columnLabel: bookmark.label,
            BookmarkTable.columnCreatedAt:
                bookmark.createdAt.millisecondsSinceEpoch,
            BookmarkTable.columnUpdatedAt:
                bookmark.updatedAt.millisecondsSinceEpoch,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
          if (id != 0) inserted++;
        }
      });
      return inserted;
    });
  }

  static Bookmark _fromRow(Map<String, Object?> row) => Bookmark(
    id: row[BookmarkTable.columnId] as int?,
    pageNumber: row[BookmarkTable.columnPageNumber] as int,
    surahId: row[BookmarkTable.columnSurahId] as int,
    ayahNumber: row[BookmarkTable.columnAyahNumber] as int,
    juzNumber: row[BookmarkTable.columnJuzNumber] as int,
    label: row[BookmarkTable.columnLabel] as String?,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      row[BookmarkTable.columnCreatedAt] as int,
    ),
    updatedAt: DateTime.fromMillisecondsSinceEpoch(
      row[BookmarkTable.columnUpdatedAt] as int,
    ),
  );

  /// Runs [action], re-throwing storage failures as [AppDatabaseException].
  static Future<T> _guard<T>(String what, Future<T> Function() action) async {
    try {
      return await action();
    } on DatabaseException catch (error) {
      throw AppDatabaseException('could not $what', error);
    }
  }
}
