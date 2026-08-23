import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../domain/ayah_audio.dart';
import '../domain/download_status.dart';
import 'audio_download_table.dart';

/// Reads and writes `audio_downloads` rows.
///
/// Mirrors `BookmarkDatabaseDataSource`: this layer knows SQL and column
/// names, `AudioRepositoryImpl` above it knows the domain. Every write is an
/// update-then-insert inside one transaction rather than
/// `ConflictAlgorithm.replace` — replace would delete and re-insert the row,
/// which is harmless here (there is no `createdAt` to lose) but update-first
/// keeps the same shape as the rest of the codebase's upserts.
class AudioDatabaseDataSource {
  final Database _db;

  const AudioDatabaseDataSource(this._db);

  Future<bool> isDownloaded(
    String reciterKey,
    int surahNumber,
    int ayahNumber,
  ) async {
    final rows = await _guard(
      'check download for $reciterKey $surahNumber:$ayahNumber',
      () => _db.query(
        AudioDownloadTable.name,
        columns: [AudioDownloadTable.columnId],
        where:
            '${AudioDownloadTable.columnReciterKey} = ? AND '
            '${AudioDownloadTable.columnSurahNumber} = ? AND '
            '${AudioDownloadTable.columnAyahNumber} = ? AND '
            '${AudioDownloadTable.columnStatus} = ?',
        whereArgs: [
          reciterKey,
          surahNumber,
          ayahNumber,
          DownloadStatus.completed.name,
        ],
        limit: 1,
      ),
    );
    return rows.isNotEmpty;
  }

  Future<void> seedMissing(
    String reciterKey,
    List<(int surahNumber, int ayahNumber)> allAyahs,
  ) {
    if (allAyahs.isEmpty) return Future.value();

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    return _guard('seed downloads for $reciterKey', () async {
      final batch = _db.batch();
      for (final (surahNumber, ayahNumber) in allAyahs) {
        batch.insert(AudioDownloadTable.name, {
          AudioDownloadTable.columnReciterKey: reciterKey,
          AudioDownloadTable.columnSurahNumber: surahNumber,
          AudioDownloadTable.columnAyahNumber: ayahNumber,
          AudioDownloadTable.columnStatus: DownloadStatus.pending.name,
          AudioDownloadTable.columnUpdatedAt: nowMs,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> markDownloading(
    String reciterKey,
    int surahNumber,
    int ayahNumber,
  ) => _upsert(
    reciterKey,
    surahNumber,
    ayahNumber,
    status: DownloadStatus.downloading,
  );

  Future<void> saveAudio(
    String reciterKey,
    int surahNumber,
    int ayahNumber,
    Uint8List bytes,
  ) => _upsert(
    reciterKey,
    surahNumber,
    ayahNumber,
    status: DownloadStatus.completed,
    audio: bytes,
  );

  Future<void> markFailed(
    String reciterKey,
    int surahNumber,
    int ayahNumber,
  ) => _upsert(
    reciterKey,
    surahNumber,
    ayahNumber,
    status: DownloadStatus.failed,
  );

  Future<void> resetStuckDownloads(String reciterKey) {
    return _guard(
      'reset stuck downloads for $reciterKey',
      () => _db.update(
        AudioDownloadTable.name,
        {
          AudioDownloadTable.columnStatus: DownloadStatus.pending.name,
          AudioDownloadTable.columnUpdatedAt: DateTime.now().millisecondsSinceEpoch,
        },
        where:
            '${AudioDownloadTable.columnReciterKey} = ? AND ${AudioDownloadTable.columnStatus} = ?',
        whereArgs: [reciterKey, DownloadStatus.downloading.name],
      ),
    );
  }

  Future<List<AyahAudio>> getOutstanding(String reciterKey) async {
    final rows = await _guard(
      'read outstanding downloads for $reciterKey',
      () => _db.query(
        AudioDownloadTable.name,
        columns: [
          AudioDownloadTable.columnId,
          AudioDownloadTable.columnReciterKey,
          AudioDownloadTable.columnSurahNumber,
          AudioDownloadTable.columnAyahNumber,
          AudioDownloadTable.columnStatus,
          AudioDownloadTable.columnByteSize,
          AudioDownloadTable.columnUpdatedAt,
        ],
        where:
            '${AudioDownloadTable.columnReciterKey} = ? AND ${AudioDownloadTable.columnStatus} IN (?, ?)',
        whereArgs: [
          reciterKey,
          DownloadStatus.pending.name,
          DownloadStatus.failed.name,
        ],
        orderBy:
            '${AudioDownloadTable.columnSurahNumber}, ${AudioDownloadTable.columnAyahNumber}',
      ),
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  Future<({int completed, int failed})> statusCounts(String reciterKey) async {
    final rows = await _guard(
      'count downloads for $reciterKey',
      () => _db.rawQuery(
        '''
        SELECT ${AudioDownloadTable.columnStatus} AS status, COUNT(*) AS n
        FROM ${AudioDownloadTable.name}
        WHERE ${AudioDownloadTable.columnReciterKey} = ?
        GROUP BY ${AudioDownloadTable.columnStatus}
        ''',
        [reciterKey],
      ),
    );
    var completed = 0;
    var failed = 0;
    for (final row in rows) {
      final status = row['status'] as String;
      final count = row['n'] as int;
      if (status == DownloadStatus.completed.name) completed = count;
      if (status == DownloadStatus.failed.name) failed = count;
    }
    return (completed: completed, failed: failed);
  }

  Future<Uint8List?> getAudioBytes(
    String reciterKey,
    int surahNumber,
    int ayahNumber,
  ) async {
    final rows = await _guard(
      'read audio for $reciterKey $surahNumber:$ayahNumber',
      () => _db.query(
        AudioDownloadTable.name,
        columns: [AudioDownloadTable.columnAudio],
        where:
            '${AudioDownloadTable.columnReciterKey} = ? AND '
            '${AudioDownloadTable.columnSurahNumber} = ? AND '
            '${AudioDownloadTable.columnAyahNumber} = ? AND '
            '${AudioDownloadTable.columnStatus} = ?',
        whereArgs: [
          reciterKey,
          surahNumber,
          ayahNumber,
          DownloadStatus.completed.name,
        ],
        limit: 1,
      ),
    );
    if (rows.isEmpty) return null;
    final blob = rows.first[AudioDownloadTable.columnAudio];
    return blob == null ? null : Uint8List.fromList(blob as List<int>);
  }

  Future<void> _upsert(
    String reciterKey,
    int surahNumber,
    int ayahNumber, {
    required DownloadStatus status,
    Uint8List? audio,
  }) {
    final updatedAtMs = DateTime.now().millisecondsSinceEpoch;
    final values = <String, Object?>{
      AudioDownloadTable.columnStatus: status.name,
      AudioDownloadTable.columnUpdatedAt: updatedAtMs,
    };
    if (audio != null) {
      values[AudioDownloadTable.columnAudio] = audio;
      values[AudioDownloadTable.columnByteSize] = audio.length;
    }

    return _guard('save download for $reciterKey $surahNumber:$ayahNumber', () {
      return _db.transaction((txn) async {
        final updated = await txn.update(
          AudioDownloadTable.name,
          values,
          where:
              '${AudioDownloadTable.columnReciterKey} = ? AND '
              '${AudioDownloadTable.columnSurahNumber} = ? AND '
              '${AudioDownloadTable.columnAyahNumber} = ?',
          whereArgs: [reciterKey, surahNumber, ayahNumber],
        );
        if (updated > 0) return;

        await txn.insert(AudioDownloadTable.name, {
          AudioDownloadTable.columnReciterKey: reciterKey,
          AudioDownloadTable.columnSurahNumber: surahNumber,
          AudioDownloadTable.columnAyahNumber: ayahNumber,
          ...values,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      });
    });
  }

  static AyahAudio _fromRow(Map<String, Object?> row) => AyahAudio(
    id: row[AudioDownloadTable.columnId] as int?,
    reciterKey: row[AudioDownloadTable.columnReciterKey] as String,
    surahNumber: row[AudioDownloadTable.columnSurahNumber] as int,
    ayahNumber: row[AudioDownloadTable.columnAyahNumber] as int,
    status: DownloadStatus.fromWire(row[AudioDownloadTable.columnStatus] as String),
    byteSize: row[AudioDownloadTable.columnByteSize] as int?,
    updatedAt: DateTime.fromMillisecondsSinceEpoch(
      row[AudioDownloadTable.columnUpdatedAt] as int,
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
