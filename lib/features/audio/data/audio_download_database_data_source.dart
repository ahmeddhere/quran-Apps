import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import 'audio_download_table.dart';

/// Reads and writes `audio_downloads` rows in the user database.
///
/// Mirrors `BookmarkDatabaseDataSource`: this layer knows SQL and column
/// names, `AudioDownloadRepositoryImpl` above it knows the domain.
class AudioDownloadDatabaseDataSource {
  /// SQLite's own default cap on host parameters in one statement
  /// (`SQLITE_MAX_VARIABLE_NUMBER` on the Android/iOS builds this app ships
  /// against) is 999; queries here stay comfortably under it in one batch,
  /// running more than one only for a range wide enough to need it.
  static const int _maxBatchSize = 500;

  final Database _db;

  const AudioDownloadDatabaseDataSource(this._db);

  /// The subset of [fileNames] already recorded as downloaded for
  /// [reciterId].
  Future<Set<String>> downloadedFileNames({
    required int reciterId,
    required Iterable<String> fileNames,
  }) async {
    final names = fileNames.toList(growable: false);
    if (names.isEmpty) return const {};

    return _guard('read downloaded files for reciter $reciterId', () async {
      final found = <String>{};
      for (var start = 0; start < names.length; start += _maxBatchSize) {
        final batch = names.sublist(
          start,
          (start + _maxBatchSize).clamp(0, names.length),
        );
        final placeholders = List.filled(batch.length, '?').join(', ');
        final rows = await _db.query(
          AudioDownloadTable.name,
          columns: [AudioDownloadTable.columnFileName],
          where:
              '${AudioDownloadTable.columnReciterId} = ? AND '
              '${AudioDownloadTable.columnFileName} IN ($placeholders)',
          whereArgs: [reciterId, ...batch],
        );
        found.addAll(
          rows.map((row) => row[AudioDownloadTable.columnFileName] as String),
        );
      }
      return found;
    });
  }

  /// Records [fileName] as downloaded for [reciterId] — a no-op, not a
  /// second row, when it is already recorded.
  Future<void> recordDownloaded({
    required int reciterId,
    required String fileName,
  }) {
    return _guard(
      'record download of $fileName for reciter $reciterId',
      () => _db.insert(AudioDownloadTable.name, {
        AudioDownloadTable.columnReciterId: reciterId,
        AudioDownloadTable.columnFileName: fileName,
        AudioDownloadTable.columnDownloadedAt:
            DateTime.now().millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.ignore),
    );
  }

  /// Every reciter id with at least one row in the table — one `DISTINCT`
  /// query rather than a per-reciter existence check, so the reciter picker
  /// can sort the whole catalog in one round trip.
  Future<Set<int>> reciterIdsWithDownloads() {
    return _guard('read reciter ids with downloads', () async {
      final rows = await _db.query(
        AudioDownloadTable.name,
        distinct: true,
        columns: [AudioDownloadTable.columnReciterId],
      );
      return rows
          .map((row) => row[AudioDownloadTable.columnReciterId] as int)
          .toSet();
    });
  }

  /// Deletes [fileNames]' rows for [reciterId] — the counterpart to
  /// [recordDownloaded], run once those files are gone from disk.
  Future<void> forgetDownloaded({
    required int reciterId,
    required Iterable<String> fileNames,
  }) async {
    final names = fileNames.toList(growable: false);
    if (names.isEmpty) return;

    return _guard('forget downloaded files for reciter $reciterId', () async {
      for (var start = 0; start < names.length; start += _maxBatchSize) {
        final batch = names.sublist(
          start,
          (start + _maxBatchSize).clamp(0, names.length),
        );
        final placeholders = List.filled(batch.length, '?').join(', ');
        await _db.delete(
          AudioDownloadTable.name,
          where:
              '${AudioDownloadTable.columnReciterId} = ? AND '
              '${AudioDownloadTable.columnFileName} IN ($placeholders)',
          whereArgs: [reciterId, ...batch],
        );
      }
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
