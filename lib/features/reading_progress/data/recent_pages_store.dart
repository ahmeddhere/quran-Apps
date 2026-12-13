import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/constants/mushaf.dart';
import 'last_page_table.dart';

/// Records the reader's recent pages in [LastPageTable].
///
/// Only the backup reads this list back, so a failed write is logged and
/// dropped: losing one "recent page" must never break saving the last-read
/// page it rides along with.
class RecentPagesStore {
  /// How many pages are kept — the newest win.
  static const int maxPages = 3;

  final Database _db;

  const RecentPagesStore(this._db);

  Future<void> record(int pageNumber, {DateTime? at}) async {
    final page = Mushaf.clampPage(pageNumber);
    final now = (at ?? DateTime.now()).millisecondsSinceEpoch;
    try {
      await _db.transaction((txn) async {
        final updated = await txn.update(
          LastPageTable.name,
          {LastPageTable.columnAddedDate: now},
          where: '${LastPageTable.columnPage} = ?',
          whereArgs: [page],
        );
        if (updated == 0) {
          await txn.insert(LastPageTable.name, {
            LastPageTable.columnPage: page,
            LastPageTable.columnAddedDate: now,
          });
        }
        await txn.rawDelete(
          'DELETE FROM ${LastPageTable.name} WHERE ${LastPageTable.columnId} '
          'NOT IN (SELECT ${LastPageTable.columnId} FROM ${LastPageTable.name} '
          'ORDER BY ${LastPageTable.orderByNewest} LIMIT $maxPages)',
        );
      });
    } on DatabaseException catch (error) {
      debugPrint('RecentPagesStore: could not record page $page: $error');
    }
  }
}
