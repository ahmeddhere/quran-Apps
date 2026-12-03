import 'dart:convert';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import 'recitation_timing_table.dart';

/// One ayah's span inside its surah's audio file, in milliseconds from the
/// start of that file — exactly as the timing source gives it.
typedef RecitationTiming = ({int surah, int ayah, int startMs, int endMs});

/// One surah of one reciter as SQLite packs it: every ayah's
/// `ayah,startMs,endMs`, joined by `;`.
typedef PackedSurahTimings = ({int reciterId, int surah, String ayahs});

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
  Future<Map<int, List<RecitationTiming>>> readAll() async {
    final packed = await readPacked();
    return Isolate.run(() => unpack(packed));
  }

  /// The [fileVersion] of every reciter's stored timings, by reciter id.
  /// Hashed on another isolate: 13 reciters are 81k lines of text.
  Future<Map<int, String>> versions() async {
    final packed = await readPacked();
    return Isolate.run(
      () => {
        for (final MapEntry(:key, :value) in unpack(packed).entries)
          key: fileVersion(value),
      },
    );
  }

  /// The reciters that have any stored timings.
  Future<Set<int>> reciterIds() {
    return _guard('list recitation timing reciters', () async {
      final rows = await _db.rawQuery(
        'SELECT DISTINCT ${RecitationTimingTable.columnReciterId} AS id '
        'FROM ${RecitationTimingTable.name}',
      );
      return {for (final row in rows) row['id']! as int};
    });
  }

  /// Every stored timing — or only [reciterId]'s — a surah to a row.
  ///
  /// The table holds 6,236 rows a reciter, and each row sqflite returns is a
  /// map decoded on the UI thread: reading it plainly cost ~700 ms of every
  /// launch. Packed, a reciter is 114 rows, and [unpack] can run elsewhere.
  Future<List<PackedSurahTimings>> readPacked({int? reciterId}) {
    return _guard('read recitation timings', () async {
      final rows = await _db.rawQuery(
        'SELECT ${RecitationTimingTable.columnReciterId} AS r, '
        '${RecitationTimingTable.columnSurahNumber} AS s, '
        "group_concat(${RecitationTimingTable.columnAyahNumber} || ',' || "
        "${RecitationTimingTable.columnStartMs} || ',' || "
        "${RecitationTimingTable.columnEndMs}, ';') AS a "
        'FROM ${RecitationTimingTable.name} '
        '${reciterId == null ? '' : 'WHERE ${RecitationTimingTable.columnReciterId} = ? '}'
        'GROUP BY r, s',
        [?reciterId],
      );
      return [
        for (final row in rows)
          (
            reciterId: row['r']! as int,
            surah: row['s']! as int,
            ayahs: row['a']! as String,
          ),
      ];
    });
  }

  /// [packed] as timings, grouped by reciter id.
  static Map<int, List<RecitationTiming>> unpack(
    List<PackedSurahTimings> packed,
  ) {
    final byReciter = <int, List<RecitationTiming>>{};
    for (final row in packed) {
      final timings = byReciter[row.reciterId] ??= [];
      for (final ayah in row.ayahs.split(';')) {
        final [number, start, end] = ayah.split(',');
        timings.add((
          surah: row.surah,
          ayah: int.parse(number),
          startMs: int.parse(start),
          endMs: int.parse(end),
        ));
      }
    }
    return byReciter;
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

  /// Runs [action], re-throwing storage failures as [AppDatabaseException].
  static Future<T> _guard<T>(String what, Future<T> Function() action) async {
    try {
      return await action();
    } on DatabaseException catch (error) {
      throw AppDatabaseException('could not $what', error);
    }
  }
}
