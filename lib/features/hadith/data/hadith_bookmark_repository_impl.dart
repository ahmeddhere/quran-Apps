import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../domain/hadith_bookmark_repository.dart';
import 'hadith_bookmark_table.dart';

/// SQLite-backed [HadithBookmarkRepository] over the `hadith_bookmarks`
/// table. Translates sqflite's [DatabaseException] into
/// [AppDatabaseException], as `HadithNoteDatabaseDataSource` does.
class HadithBookmarkRepositoryImpl implements HadithBookmarkRepository {
  final Database _db;

  const HadithBookmarkRepositoryImpl(this._db);

  @override
  Future<List<HadithBookmark>> getBookmarks() async {
    final rows = await _guard(
      'read hadith bookmarks',
      () => _db.query(
        HadithBookmarkTable.name,
        orderBy:
            '${HadithBookmarkTable.columnCreatedAt} DESC, '
            '${HadithBookmarkTable.columnId} DESC',
      ),
    );
    // One per hadith, even if a re-pointing ever left two on it.
    final seen = <int>{};
    return [
      for (final row in rows)
        if (seen.add(row[HadithBookmarkTable.columnHadithId] as int))
          HadithBookmark(
            hadithId: row[HadithBookmarkTable.columnHadithId] as int,
            createdAt: DateTime.fromMillisecondsSinceEpoch(
              row[HadithBookmarkTable.columnCreatedAt] as int,
            ),
          ),
    ];
  }

  @override
  Future<void> addBookmark({required int hadithId, String? hadithKey}) {
    return _guard('bookmark hadith $hadithId', () async {
      await _db.transaction((txn) async {
        final existing = await txn.query(
          HadithBookmarkTable.name,
          columns: [HadithBookmarkTable.columnId],
          where: '${HadithBookmarkTable.columnHadithId} = ?',
          whereArgs: [hadithId],
          limit: 1,
        );
        if (existing.isNotEmpty) return;
        await txn.insert(HadithBookmarkTable.name, {
          HadithBookmarkTable.columnHadithId: hadithId,
          HadithBookmarkTable.columnHadithKey: hadithKey,
          HadithBookmarkTable.columnCreatedAt:
              DateTime.now().millisecondsSinceEpoch,
        });
      });
    });
  }

  @override
  Future<bool> removeBookmark(int hadithId) async {
    final removed = await _guard(
      'remove bookmark of hadith $hadithId',
      () => _db.delete(
        HadithBookmarkTable.name,
        where: '${HadithBookmarkTable.columnHadithId} = ?',
        whereArgs: [hadithId],
      ),
    );
    return removed > 0;
  }

  static Future<T> _guard<T>(String what, Future<T> Function() action) async {
    try {
      return await action();
    } on DatabaseException catch (error) {
      throw AppDatabaseException('could not $what', error);
    }
  }
}
