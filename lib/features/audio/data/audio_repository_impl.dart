import 'dart:typed_data';

import '../domain/audio_repository.dart';
import '../domain/ayah_audio.dart';
import 'audio_database_data_source.dart';

/// SQLite-backed [AudioRepository].
///
/// A thin pass-through to [AudioDatabaseDataSource] — unlike bookmarks, there
/// are no domain-level rules here (no timestamps to stamp, nothing to
/// migrate), so this layer exists only to keep the abstraction the download
/// manager depends on separate from the concrete storage underneath it.
class AudioRepositoryImpl implements AudioRepository {
  final AudioDatabaseDataSource _dataSource;

  const AudioRepositoryImpl(this._dataSource);

  @override
  Future<bool> isDownloaded(String reciterKey, int surahNumber, int ayahNumber) =>
      _dataSource.isDownloaded(reciterKey, surahNumber, ayahNumber);

  @override
  Future<void> seedMissing(
    String reciterKey,
    List<(int surahNumber, int ayahNumber)> allAyahs,
  ) => _dataSource.seedMissing(reciterKey, allAyahs);

  @override
  Future<void> markDownloading(String reciterKey, int surahNumber, int ayahNumber) =>
      _dataSource.markDownloading(reciterKey, surahNumber, ayahNumber);

  @override
  Future<void> saveAudio(
    String reciterKey,
    int surahNumber,
    int ayahNumber,
    Uint8List bytes,
  ) => _dataSource.saveAudio(reciterKey, surahNumber, ayahNumber, bytes);

  @override
  Future<void> markFailed(String reciterKey, int surahNumber, int ayahNumber) =>
      _dataSource.markFailed(reciterKey, surahNumber, ayahNumber);

  @override
  Future<void> resetStuckDownloads(String reciterKey) =>
      _dataSource.resetStuckDownloads(reciterKey);

  @override
  Future<List<AyahAudio>> getOutstanding(String reciterKey) =>
      _dataSource.getOutstanding(reciterKey);

  @override
  Future<DownloadProgress> progressFor(String reciterKey, int totalAyahCount) async {
    final counts = await _dataSource.statusCounts(reciterKey);
    return DownloadProgress(
      total: totalAyahCount,
      completed: counts.completed,
      failed: counts.failed,
    );
  }

  @override
  Future<Uint8List?> getAudioBytes(
    String reciterKey,
    int surahNumber,
    int ayahNumber,
  ) => _dataSource.getAudioBytes(reciterKey, surahNumber, ayahNumber);
}
