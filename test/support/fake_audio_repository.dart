import 'dart:typed_data';

import 'package:quran_app/features/audio/domain/audio_repository.dart';
import 'package:quran_app/features/audio/domain/ayah_audio.dart';
import 'package:quran_app/features/audio/domain/download_status.dart';

/// In-memory [AudioRepository] for widget tests.
///
/// The real repository talks to sqflite; this stands in wherever a test only
/// needs `AppDependencies` to be constructible and never exercises a
/// download. The storage layer itself is covered against a real database
/// separately.
class FakeAudioRepository implements AudioRepository {
  final Map<String, AyahAudio> _rows = {};

  String _key(String reciterKey, int surah, int ayah) => '$reciterKey/$surah:$ayah';

  @override
  Future<bool> isDownloaded(String reciterKey, int surahNumber, int ayahNumber) async =>
      _rows[_key(reciterKey, surahNumber, ayahNumber)]?.status ==
      DownloadStatus.completed;

  @override
  Future<void> seedMissing(
    String reciterKey,
    List<(int surahNumber, int ayahNumber)> allAyahs,
  ) async {
    for (final (surah, ayah) in allAyahs) {
      _rows.putIfAbsent(
        _key(reciterKey, surah, ayah),
        () => AyahAudio(
          reciterKey: reciterKey,
          surahNumber: surah,
          ayahNumber: ayah,
          status: DownloadStatus.pending,
          updatedAt: DateTime.now(),
        ),
      );
    }
  }

  @override
  Future<void> markDownloading(String reciterKey, int surahNumber, int ayahNumber) async {
    _rows[_key(reciterKey, surahNumber, ayahNumber)] = AyahAudio(
      reciterKey: reciterKey,
      surahNumber: surahNumber,
      ayahNumber: ayahNumber,
      status: DownloadStatus.downloading,
      updatedAt: DateTime.now(),
    );
  }

  @override
  Future<void> saveAudio(
    String reciterKey,
    int surahNumber,
    int ayahNumber,
    Uint8List bytes,
  ) async {
    _rows[_key(reciterKey, surahNumber, ayahNumber)] = AyahAudio(
      reciterKey: reciterKey,
      surahNumber: surahNumber,
      ayahNumber: ayahNumber,
      status: DownloadStatus.completed,
      byteSize: bytes.length,
      updatedAt: DateTime.now(),
    );
  }

  @override
  Future<void> markFailed(String reciterKey, int surahNumber, int ayahNumber) async {
    _rows[_key(reciterKey, surahNumber, ayahNumber)] = AyahAudio(
      reciterKey: reciterKey,
      surahNumber: surahNumber,
      ayahNumber: ayahNumber,
      status: DownloadStatus.failed,
      updatedAt: DateTime.now(),
    );
  }

  @override
  Future<void> resetStuckDownloads(String reciterKey) async {
    _rows.updateAll(
      (key, row) => row.reciterKey != reciterKey || row.status != DownloadStatus.downloading
          ? row
          : AyahAudio(
              reciterKey: row.reciterKey,
              surahNumber: row.surahNumber,
              ayahNumber: row.ayahNumber,
              status: DownloadStatus.pending,
              updatedAt: DateTime.now(),
            ),
    );
  }

  @override
  Future<List<AyahAudio>> getOutstanding(String reciterKey) async => _rows.values
      .where(
        (row) =>
            row.reciterKey == reciterKey &&
            (row.status == DownloadStatus.pending || row.status == DownloadStatus.failed),
      )
      .toList(growable: false);

  @override
  Future<DownloadProgress> progressFor(String reciterKey, int totalAyahCount) async {
    final rows = _rows.values.where((row) => row.reciterKey == reciterKey);
    return DownloadProgress(
      total: totalAyahCount,
      completed: rows.where((row) => row.status == DownloadStatus.completed).length,
      failed: rows.where((row) => row.status == DownloadStatus.failed).length,
    );
  }

  @override
  Future<Uint8List?> getAudioBytes(
    String reciterKey,
    int surahNumber,
    int ayahNumber,
  ) async => null;
}
