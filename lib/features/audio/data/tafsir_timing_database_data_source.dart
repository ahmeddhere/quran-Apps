import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../domain/ayah_position.dart';
import '../domain/tafsir_reciter.dart';
import '../domain/tafsir_timing.dart';
import 'tafsir_timing_table.dart';

/// Reads and writes `tafsir_reciters`/`tafsir_timings` rows in the user
/// database.
///
/// Mirrors [AudioDownloadDatabaseDataSource]: this layer knows SQL and column
/// names, [TafsirPlaybackController] above it knows playback. Every method
/// funnels sqflite's [DatabaseException] into [AppDatabaseException].
class TafsirTimingDatabaseDataSource {
  final Database _db;

  const TafsirTimingDatabaseDataSource(this._db);

  /// Ensures [id] names [name] in `tafsir_reciters`, without disturbing a row
  /// that is already there.
  ///
  /// `TafsirReciterTable` already seeds Sheekh Abdiqani Cayni in its v12
  /// migration, so on a real device this is a no-op; it exists so the import
  /// does not depend on that having happened, and so a test can open a bare
  /// schema and still have a reciter to hang timings off. `ignore` rather than
  /// `replace` because replacing would delete the row and, with it, cascade
  /// nothing but leave the timings pointing at an id that briefly vanished.
  Future<void> ensureReciter({required int id, required String name}) {
    return _guard(
      'insert tafsir reciter $id',
      () => _db.insert(TafsirReciterTable.name, {
        TafsirReciterTable.columnId: id,
        TafsirReciterTable.columnName: name,
      }, conflictAlgorithm: ConflictAlgorithm.ignore),
    );
  }

  /// Every Tafsiir Sheikh that has at least one timing, in id order — the list
  /// the Tafsiir reciter picker shows. A new Sheikh appears here as soon as
  /// his row and timings are seeded; nothing else needs to change.
  Future<List<TafsirReciter>> reciters() {
    return _guard('read tafsir reciters', () async {
      final rows = await _db.rawQuery(
        'SELECT r.${TafsirReciterTable.columnId} AS id, '
        'r.${TafsirReciterTable.columnName} AS name '
        'FROM ${TafsirReciterTable.name} r '
        'WHERE EXISTS (SELECT 1 FROM ${TafsirTimingTable.name} t '
        'WHERE t.${TafsirTimingTable.columnReciterId} = '
        'r.${TafsirReciterTable.columnId}) '
        'ORDER BY r.${TafsirReciterTable.columnId}',
      );
      return [
        for (final row in rows)
          TafsirReciter(
            id: row['id']! as int,
            name: TafsirReciterTable.nameFor(
              row['id']! as int,
              row['name']! as String,
            ),
          ),
      ];
    });
  }

  /// How many reciters carry [name] — 1 once seeded, and the check behind
  /// "exactly once" after an import has run more than once.
  Future<int> countRecitersNamed(String name) {
    return _guard('count tafsir reciters named $name', () async {
      final rows = await _db.rawQuery(
        'SELECT COUNT(*) AS n FROM ${TafsirReciterTable.name} '
        'WHERE ${TafsirReciterTable.columnName} = ?',
        [name],
      );
      return rows.first['n']! as int;
    });
  }

  /// Inserts every timing in [timings] for [reciterId] that is not already
  /// stored, and returns how many rows that actually added.
  ///
  /// Idempotent by way of the table's `UNIQUE(reciter_id, file_name,
  /// surah_number, ayah_number)`: a second run conflicts on every row and
  /// `ConflictAlgorithm.ignore` turns each conflict into a skip rather than an
  /// exception. sqflite returns row id 0 for a skipped insert, which is what
  /// makes the inserted count knowable — the same counting `insertMissing` on
  /// `BookmarkDatabaseDataSource` does. One transaction for the whole run, so
  /// an import that fails midway leaves no half-imported file behind.
  Future<int> insertMissing({
    required int reciterId,
    required Iterable<TafsirTiming> timings,
  }) async {
    final records = timings.toList(growable: false);
    if (records.isEmpty) return 0;

    return _guard('import ${records.length} tafsir timings', () async {
      var inserted = 0;
      await _db.transaction((txn) async {
        for (final timing in records) {
          final id = await txn.insert(TafsirTimingTable.name, {
            TafsirTimingTable.columnReciterId: reciterId,
            TafsirTimingTable.columnFileName: timing.fileName,
            TafsirTimingTable.columnSurahNumber: timing.surahNumber,
            TafsirTimingTable.columnAyahNumber: timing.ayahNumber,
            TafsirTimingTable.columnStartMs: timing.startMs,
            TafsirTimingTable.columnEndMs: timing.endMs,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
          if (id != 0) inserted++;
        }
      });
      return inserted;
    });
  }

  /// The version of one audio file's timings: SHA-256 of a fixed text form,
  /// the same one the server publishes (`file_version` in the quran-image
  /// `tafsir_timings.py` and `tool/publish_tafsir_timings.py`). Comparing it
  /// is how [TafsirTimingSync] knows which files this phone already has.
  static String fileVersion(String fileName, Iterable<TafsirTiming> timings) {
    final rows = timings.toList()
      ..sort(
        (a, b) => a.surahNumber != b.surahNumber
            ? a.surahNumber.compareTo(b.surahNumber)
            : a.ayahNumber.compareTo(b.ayahNumber),
      );
    final text = StringBuffer('$fileName\n');
    for (final t in rows) {
      text.write('${t.surahNumber},${t.ayahNumber},${t.startMs},${t.endMs}\n');
    }
    return sha256.convert(utf8.encode(text.toString())).toString();
  }

  /// [fileVersion] of every audio file [reciterId] has timings for.
  Future<Map<String, String>> fileVersionsForReciter(int reciterId) {
    return _guard('read tafsir file versions for reciter $reciterId', () async {
      final rows = await _db.query(
        TafsirTimingTable.name,
        where: '${TafsirTimingTable.columnReciterId} = ?',
        whereArgs: [reciterId],
      );
      final byFile = <String, List<TafsirTiming>>{};
      for (final row in rows) {
        final timing = _fromRow(row);
        (byFile[timing.fileName] ??= []).add(timing);
      }
      return {
        for (final MapEntry(:key, :value) in byFile.entries)
          key: fileVersion(key, value),
      };
    });
  }

  /// Every timing of [reciterId], in Mushaf order.
  Future<List<TafsirTiming>> timingsForReciter(int reciterId) {
    return _guard('read tafsir timings for reciter $reciterId', () async {
      final rows = await _db.query(
        TafsirTimingTable.name,
        where: '${TafsirTimingTable.columnReciterId} = ?',
        whereArgs: [reciterId],
        orderBy: TafsirTimingTable.orderByPosition,
      );
      return rows.map(_fromRow).toList(growable: false);
    });
  }

  /// Replaces the timings of the files in [replace] and drops those of the
  /// files in [remove], leaving [reciterId]'s other files as they are — what
  /// a per-file sync lands as. One transaction: playback reading mid-way sees
  /// either the old timings or the new, and a failure keeps the old.
  Future<void> applyFiles({
    required int reciterId,
    required String name,
    required Map<String, List<TafsirTiming>> replace,
    Set<String> remove = const {},
  }) {
    name = TafsirReciterTable.nameFor(reciterId, name);
    return _guard('update tafsir timing files for reciter $reciterId', () {
      return _db.transaction((txn) async {
        await txn.insert(TafsirReciterTable.name, {
          TafsirReciterTable.columnId: reciterId,
          TafsirReciterTable.columnName: name,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        await txn.update(
          TafsirReciterTable.name,
          {TafsirReciterTable.columnName: name},
          where: '${TafsirReciterTable.columnId} = ?',
          whereArgs: [reciterId],
        );
        final batch = txn.batch();
        for (final file in {...replace.keys, ...remove}) {
          batch.delete(
            TafsirTimingTable.name,
            where:
                '${TafsirTimingTable.columnReciterId} = ? AND '
                '${TafsirTimingTable.columnFileName} = ?',
            whereArgs: [reciterId, file],
          );
        }
        for (final MapEntry(key: file, value: timings) in replace.entries) {
          for (final timing in timings) {
            batch.insert(TafsirTimingTable.name, {
              TafsirTimingTable.columnReciterId: reciterId,
              TafsirTimingTable.columnFileName: file,
              TafsirTimingTable.columnSurahNumber: timing.surahNumber,
              TafsirTimingTable.columnAyahNumber: timing.ayahNumber,
              TafsirTimingTable.columnStartMs: timing.startMs,
              TafsirTimingTable.columnEndMs: timing.endMs,
            }, conflictAlgorithm: ConflictAlgorithm.ignore);
          }
        }
        await batch.commit(noResult: true);
      });
    });
  }

  /// Every audio file [reciterId]'s timings point into — what decides which
  /// downloaded files are still needed (see `TafsirAudioStore.pruneExcept`).
  Future<Set<String>> fileNamesForReciter(int reciterId) {
    return _guard('read tafsir file names for reciter $reciterId', () async {
      final rows = await _db.query(
        TafsirTimingTable.name,
        distinct: true,
        columns: [TafsirTimingTable.columnFileName],
        where: '${TafsirTimingTable.columnReciterId} = ?',
        whereArgs: [reciterId],
      );
      return {
        for (final row in rows)
          row[TafsirTimingTable.columnFileName]! as String,
      };
    });
  }

  /// Every audio file [reciterId]'s timings point into, with the first and
  /// last ayah each one covers, in Mushaf order — what the Tafsiir downloads
  /// list is built from.
  ///
  /// First and last are compared as one `surah * 1000 + ayah` key (no surah
  /// has 1000 ayahs), so SQLite's own MIN/MAX find them in a single pass.
  Future<List<({String fileName, AyahPosition first, AyahPosition last})>>
  fileSpansForReciter(int reciterId) {
    return _guard('read tafsir file spans for reciter $reciterId', () async {
      final rows = await _db.rawQuery(
        'SELECT ${TafsirTimingTable.columnFileName} AS file, '
        'MIN(${TafsirTimingTable.columnSurahNumber} * 1000 + '
        '${TafsirTimingTable.columnAyahNumber}) AS first_key, '
        'MAX(${TafsirTimingTable.columnSurahNumber} * 1000 + '
        '${TafsirTimingTable.columnAyahNumber}) AS last_key '
        'FROM ${TafsirTimingTable.name} '
        'WHERE ${TafsirTimingTable.columnReciterId} = ? '
        'GROUP BY ${TafsirTimingTable.columnFileName} '
        'ORDER BY first_key',
        [reciterId],
      );
      AyahPosition fromKey(Object? key) {
        final value = key! as int;
        return AyahPosition(value ~/ 1000, value % 1000);
      }

      return [
        for (final row in rows)
          (
            fileName: row['file']! as String,
            first: fromKey(row['first_key']),
            last: fromKey(row['last_key']),
          ),
      ];
    });
  }

  /// How many timings are stored for [reciterId] — what tells the importer
  /// whether there is anything left to do.
  Future<int> countForReciter(int reciterId) {
    return _guard('count tafsir timings for reciter $reciterId', () async {
      final rows = await _db.rawQuery(
        'SELECT COUNT(*) AS n FROM ${TafsirTimingTable.name} '
        'WHERE ${TafsirTimingTable.columnReciterId} = ?',
        [reciterId],
      );
      return rows.first['n']! as int;
    });
  }

  /// The timing for one ayah of [reciterId]'s tafsir, or null when none is
  /// stored — the lookup playback itself runs, keyed on reciter plus
  /// surah/ayah alone.
  ///
  /// The imported data holds each ayah exactly once across all of a reciter's
  /// files, so this identifies both the segment and the file that carries it.
  /// Null is never filled in with a guess anywhere above: it is how playback
  /// learns it has reached the end of what this reciter covers.
  Future<TafsirTiming?> timingFor({
    required int reciterId,
    required int surahNumber,
    required int ayahNumber,
  }) async {
    final rows = await _guard(
      'read tafsir timing for $surahNumber:$ayahNumber',
      () => _db.query(
        TafsirTimingTable.name,
        where:
            '${TafsirTimingTable.columnReciterId} = ? AND '
            '${TafsirTimingTable.columnSurahNumber} = ? AND '
            '${TafsirTimingTable.columnAyahNumber} = ? AND '
            '$_playable',
        whereArgs: [reciterId, surahNumber, ayahNumber],
        orderBy: TafsirTimingTable.orderByPosition,
        limit: 1,
      ),
    );
    if (rows.isEmpty) return null;
    return _fromRow(rows.first);
  }

  /// The timing of the ayah immediately before [surahNumber]:[ayahNumber] in
  /// Mushaf order — the previous ayah, or the last ayah with a timing in an
  /// earlier surah — or null when there is none before it.
  ///
  /// What the player's Previous button steps to. Read from the table's own
  /// ordering rather than computed from ayah counts, so it only ever lands on
  /// an ayah that actually has a recorded timing.
  Future<TafsirTiming?> timingBefore({
    required int reciterId,
    required int surahNumber,
    required int ayahNumber,
  }) async {
    final rows = await _guard(
      'read tafsir timing before $surahNumber:$ayahNumber',
      () => _db.query(
        TafsirTimingTable.name,
        where:
            '${TafsirTimingTable.columnReciterId} = ? AND '
            '(${TafsirTimingTable.columnSurahNumber} < ? OR '
            '(${TafsirTimingTable.columnSurahNumber} = ? AND '
            '${TafsirTimingTable.columnAyahNumber} < ?)) AND '
            '$_playable',
        whereArgs: [reciterId, surahNumber, surahNumber, ayahNumber],
        orderBy:
            '${TafsirTimingTable.columnSurahNumber} DESC, '
            '${TafsirTimingTable.columnAyahNumber} DESC',
        limit: 1,
      ),
    );
    if (rows.isEmpty) return null;
    return _fromRow(rows.first);
  }

  /// The single timing for one ayah, or null when none is stored.
  ///
  /// The four arguments are exactly the table's unique key, so this reads at
  /// most one row and uses the index that constraint already created.
  Future<TafsirTiming?> findTiming({
    required int reciterId,
    required String fileName,
    required int surahNumber,
    required int ayahNumber,
  }) async {
    final rows = await _guard(
      'read tafsir timing $surahNumber:$ayahNumber in $fileName',
      () => _db.query(
        TafsirTimingTable.name,
        where:
            '${TafsirTimingTable.columnReciterId} = ? AND '
            '${TafsirTimingTable.columnFileName} = ? AND '
            '${TafsirTimingTable.columnSurahNumber} = ? AND '
            '${TafsirTimingTable.columnAyahNumber} = ?',
        whereArgs: [reciterId, fileName, surahNumber, ayahNumber],
        limit: 1,
      ),
    );
    if (rows.isEmpty) return null;
    return _fromRow(rows.first);
  }

  /// Every timing in one of [reciterId]'s files, in playback order — what a
  /// "follow along" read of a whole tafsir episode needs.
  Future<List<TafsirTiming>> timingsForFile({
    required int reciterId,
    required String fileName,
  }) async {
    final rows = await _guard(
      'read tafsir timings for $fileName',
      () => _db.query(
        TafsirTimingTable.name,
        where:
            '${TafsirTimingTable.columnReciterId} = ? AND '
            '${TafsirTimingTable.columnFileName} = ?',
        whereArgs: [reciterId, fileName],
        orderBy: TafsirTimingTable.orderByPosition,
      ),
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  /// A span playback can actually use: it starts before it ends.
  ///
  /// The timings are stored exactly as they were written, so a source file
  /// could in principle carry a row whose end is before its start. Playback
  /// treats such a row as no timing — the ayah reports it has no tafsir yet,
  /// and continuation stops there — rather than clipping the audio backwards.
  static const String _playable =
      '${TafsirTimingTable.columnStartMs} < ${TafsirTimingTable.columnEndMs}';

  static TafsirTiming _fromRow(Map<String, Object?> row) => TafsirTiming(
    fileName: row[TafsirTimingTable.columnFileName]! as String,
    surahNumber: row[TafsirTimingTable.columnSurahNumber]! as int,
    ayahNumber: row[TafsirTimingTable.columnAyahNumber]! as int,
    startMs: row[TafsirTimingTable.columnStartMs]! as int,
    endMs: row[TafsirTimingTable.columnEndMs]! as int,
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
