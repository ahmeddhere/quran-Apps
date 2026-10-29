import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import 'recitation_timing_table.dart';

/// One ayah's span inside its surah's audio file, in milliseconds from the
/// start of that file — exactly as the timing source gives it.
typedef RecitationTiming = ({int surah, int ayah, int startMs, int endMs});

/// Reads and writes `recitation_timings` rows in the user database.
///
/// The counterpart of `TafsirTimingDatabaseDataSource` for gapless recitation.
/// A reciter's timings travel as one published file (see
/// `RecitationTimingSync`), so they are replaced as a whole, never per surah.
class RecitationTimingDatabaseDataSource {
  final Database _db;

  const RecitationTimingDatabaseDataSource(this._db);

  /// The name every reciter's single timing file is published under. Part of
  /// [fileVersion]'s input, so the server's publish tool uses the same one.
  static const String fileName = 'ayah_timings';

  /// The version of a reciter's timings: SHA-256 of the same fixed text form
  /// the tafsir timings use (`TafsirTimingDatabaseDataSource.fileVersion`),
  /// which the server publishes alongside them — so one function on the
  /// server serves both.
  static String fileVersion(Iterable<RecitationTiming> timings) {
    final rows = timings.toList()
      ..sort(
        (a, b) => a.surah != b.surah
            ? a.surah.compareTo(b.surah)
            : a.ayah.compareTo(b.ayah),
      );
    final text = StringBuffer('$fileName\n');
    for (final t in rows) {
      text.write('${t.surah},${t.ayah},${t.startMs},${t.endMs}\n');
    }
    return sha256.convert(utf8.encode(text.toString())).toString();
  }

  /// Every stored timing, grouped by reciter id.
  Future<Map<int, List<RecitationTiming>>> readAll() {
    return _guard('read recitation timings', () async {
      final rows = await _db.query(RecitationTimingTable.name);
      final byReciter = <int, List<RecitationTiming>>{};
      for (final row in rows) {
        (byReciter[row[RecitationTimingTable.columnReciterId]! as int] ??= [])
            .add(_fromRow(row));
      }
      return byReciter;
    });
  }

  /// Replaces [reciterId]'s timings with [timings] — or removes them, for an
  /// empty list. One transaction, so a failure keeps the old set whole.
  Future<void> replaceReciter(
    int reciterId,
    Iterable<RecitationTiming> timings,
  ) {
    return _guard('replace recitation timings for reciter $reciterId', () {
      return _db.transaction((txn) async {
        final batch = txn.batch()
          ..delete(
            RecitationTimingTable.name,
            where: '${RecitationTimingTable.columnReciterId} = ?',
            whereArgs: [reciterId],
          );
        for (final t in timings) {
          batch.insert(
            RecitationTimingTable.name,
            {
              RecitationTimingTable.columnReciterId: reciterId,
              RecitationTimingTable.columnSurahNumber: t.surah,
              RecitationTimingTable.columnAyahNumber: t.ayah,
              RecitationTimingTable.columnStartMs: t.startMs,
              RecitationTimingTable.columnEndMs: t.endMs,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        await batch.commit(noResult: true);
      });
    });
  }

  static RecitationTiming _fromRow(Map<String, Object?> row) => (
    surah: row[RecitationTimingTable.columnSurahNumber]! as int,
    ayah: row[RecitationTimingTable.columnAyahNumber]! as int,
    startMs: row[RecitationTimingTable.columnStartMs]! as int,
    endMs: row[RecitationTimingTable.columnEndMs]! as int,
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
