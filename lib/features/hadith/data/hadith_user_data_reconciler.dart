import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../../sessions/data/reading_session_table.dart';
import '../../tags/data/hadith_tag_table.dart';
import '../domain/hadith_progress_repository.dart';
import '../domain/hadith_reading_position.dart';
import '../domain/hadith_repository.dart';
import 'hadith_bookmark_table.dart';
import 'hadith_note_table.dart';

/// What one [HadithUserDataReconciler.run] did, per store.
@immutable
class HadithReconcileReport {
  /// Rows given their `hadith_key` from their saved id.
  final Map<String, int> backfilled;

  /// Rows moved to the id their key now resolves to.
  final Map<String, int> repointed;

  /// Rows left exactly as they were because their hadith could not be
  /// resolved — never deleted, never guessed.
  final Map<String, int> unmapped;

  const HadithReconcileReport({
    required this.backfilled,
    required this.repointed,
    required this.unmapped,
  });

  int get totalUnmapped => unmapped.values.fold(0, (a, b) => a + b);

  @override
  String toString() =>
      'HadithReconcileReport(backfilled: $backfilled, '
      'repointed: $repointed, unmapped: $unmapped)';
}

/// Keeps the reader's hadith notes, tags, sessions and last position pointing
/// at the right hadith, whatever `assets/hadith.db`'s row ids do.
///
/// Every one of those stores keeps `hadith_id` — the bundled database's row
/// id, i.e. its insertion order — and, since user database v14, the
/// hadith's stable `hadith_key` beside it. Run once at startup, before
/// anything reads them:
///
/// 1. **Backfill.** A row saved before v14 has only an id. That id is
///    meaningful only in the numbering it was saved under — epoch
///    [HadithRepository.legacyIdEpoch], which every release before keys
///    shipped — so it is resolved to a key only while the bundled database
///    is still in that numbering. Otherwise it is left as is and reported
///    unmapped rather than attached to whatever hadith now has that id.
/// 2. **Re-point.** A row with a key is moved to the id (and, for a session
///    or the last position, the book/chapter) that key has in the bundled
///    database now — a no-op until a rebuild renumbers rows, then exactly
///    what keeps a note on its hadith.
///
/// Nothing is ever deleted: a key or id the database no longer has is left
/// untouched and counted in [HadithReconcileReport.unmapped].
class HadithUserDataReconciler {
  final Database _userDb;
  final HadithRepository _hadith;
  final HadithProgressRepository? _progress;

  const HadithUserDataReconciler({
    required Database userDb,
    required HadithRepository hadith,
    HadithProgressRepository? progress,
  }) : _userDb = userDb,
       _hadith = hadith,
       _progress = progress;

  static const String progressStore = 'last_position';

  Future<HadithReconcileReport> run() async {
    final epoch = await _hadith.getIdEpoch();
    final trustIds = epoch == HadithRepository.legacyIdEpoch;

    final backfilled = <String, int>{};
    final repointed = <String, int>{};
    final unmapped = <String, int>{};

    final tables = [
      (HadithNoteTable.name, false),
      (HadithTagTable.name, false),
      (HadithBookmarkTable.name, false),
      (ReadingSessionTable.name, true),
    ];
    for (final (table, isSession) in tables) {
      final result = await _reconcileTable(
        table,
        isSession: isSession,
        trustIds: trustIds,
      );
      backfilled[table] = result.$1;
      repointed[table] = result.$2;
      unmapped[table] = result.$3;
    }

    final progress = await _reconcileProgress(trustIds: trustIds);
    backfilled[progressStore] = progress.$1;
    repointed[progressStore] = progress.$2;
    unmapped[progressStore] = progress.$3;

    return HadithReconcileReport(
      backfilled: backfilled,
      repointed: repointed,
      unmapped: unmapped,
    );
  }

  /// (backfilled, repointed, unmapped) row counts for [table].
  Future<(int, int, int)> _reconcileTable(
    String table, {
    required bool isSession,
    required bool trustIds,
  }) async {
    // The column names are the same in every one of these tables.
    const id = 'hadith_id';
    const key = 'hadith_key';
    final hasHadith = isSession ? ' AND $id IS NOT NULL' : '';

    // 1. Backfill keys for rows saved before v14.
    final unkeyedIds = [
      for (final row in await _userDb.rawQuery(
        'SELECT DISTINCT $id FROM $table WHERE $key IS NULL$hasHadith',
      ))
        row[id]! as int,
    ];
    var backfilled = 0;
    var unmapped = 0;
    if (unkeyedIds.isNotEmpty) {
      final byId = trustIds
          ? await _hadith.getHadithsByIds(unkeyedIds)
          : const <int, Never>{};
      await _userDb.transaction((txn) async {
        for (final hadithId in unkeyedIds) {
          final hadith = byId[hadithId];
          if (hadith?.hadithKey case final hadithKey?) {
            backfilled += await txn.rawUpdate(
              'UPDATE $table SET $key = ? WHERE $id = ? AND $key IS NULL',
              [hadithKey, hadithId],
            );
          } else {
            unmapped +=
                Sqflite.firstIntValue(
                  await txn.rawQuery(
                    'SELECT count(*) FROM $table WHERE $id = ? AND $key IS NULL',
                    [hadithId],
                  ),
                ) ??
                0;
          }
        }
      });
    }

    // 2. Re-point keyed rows to their hadith's current id.
    final keys = [
      for (final row in await _userDb.rawQuery(
        'SELECT DISTINCT $key FROM $table WHERE $key IS NOT NULL',
      ))
        row[key]! as String,
    ];
    var repointed = 0;
    if (keys.isNotEmpty) {
      final byKey = await _hadith.getHadithsByKeys(keys);
      await _userDb.transaction((txn) async {
        for (final hadithKey in keys) {
          final hadith = byKey[hadithKey];
          if (hadith == null) {
            unmapped +=
                Sqflite.firstIntValue(
                  await txn.rawQuery(
                    'SELECT count(*) FROM $table WHERE $key = ?',
                    [hadithKey],
                  ),
                ) ??
                0;
            continue;
          }
          if (isSession) {
            repointed += await txn.rawUpdate(
              'UPDATE $table SET $id = ?, '
              '${ReadingSessionTable.columnHadithBookId} = ?, '
              '${ReadingSessionTable.columnHadithChapterId} = ? '
              'WHERE $key = ? AND ($id IS NOT ? OR '
              '${ReadingSessionTable.columnHadithBookId} IS NOT ? OR '
              '${ReadingSessionTable.columnHadithChapterId} IS NOT ?)',
              [
                hadith.id,
                hadith.bookId,
                hadith.chapterId,
                hadithKey,
                hadith.id,
                hadith.bookId,
                hadith.chapterId,
              ],
            );
          } else {
            // OR IGNORE: hadith_tags' unique (tag, hadith) index — a link
            // that already exists under the new id stays the one link.
            repointed += await txn.rawUpdate(
              'UPDATE OR IGNORE $table SET $id = ? WHERE $key = ? AND $id != ?',
              [hadith.id, hadithKey, hadith.id],
            );
          }
        }
      });
    }
    return (backfilled, repointed, unmapped);
  }

  Future<(int, int, int)> _reconcileProgress({required bool trustIds}) async {
    final progress = _progress;
    final position = await progress?.getLastPosition();
    if (progress == null || position == null) return (0, 0, 0);

    final key = position.hadithKey;
    if (key == null) {
      if (!trustIds) return (0, 0, 1);
      final hadith = (await _hadith.getHadithsByIds([
        position.hadithId,
      ]))[position.hadithId];
      if (hadith?.hadithKey == null) return (0, 0, 1);
      await progress.savePosition(
        HadithReadingPosition(
          bookId: hadith!.bookId,
          chapterId: hadith.chapterId,
          hadithId: hadith.id,
          hadithKey: hadith.hadithKey,
        ),
      );
      return (1, 0, 0);
    }

    final hadith = (await _hadith.getHadithsByKeys([key]))[key];
    if (hadith == null) return (0, 0, 1);
    final current = HadithReadingPosition(
      bookId: hadith.bookId,
      chapterId: hadith.chapterId,
      hadithId: hadith.id,
      hadithKey: key,
    );
    if (current == position) return (0, 0, 0);
    await progress.savePosition(current);
    return (0, 1, 0);
  }
}
