import 'dart:typed_data';

import 'ayah_audio.dart';

/// Persists downloaded ayah audio and download status.
///
/// Every method may throw `AppDatabaseException`; [DownloadManager] is the
/// only caller and is expected to turn a failure into a `failed` row rather
/// than let it escape into the UI.
abstract class AudioRepository {
  /// Whether a `completed` row already exists — the "skip existing" check.
  Future<bool> isDownloaded(String reciterKey, int surahNumber, int ayahNumber);

  /// Inserts a `pending` row for every `(surahNumber, ayahNumber)` in
  /// [allAyahs] that [reciterKey] does not already have a row for.
  ///
  /// Existing rows — whatever their status — are left untouched (the insert
  /// is `OR IGNORE` against the table's unique index), so this is safe to
  /// call at the start of every run, not just the first: a fresh reciter gets
  /// every ayah queued as `pending`, a resumed one gets only what's missing.
  Future<void> seedMissing(
    String reciterKey,
    List<(int surahNumber, int ayahNumber)> allAyahs,
  );

  /// Marks one ayah as being fetched right now.
  Future<void> markDownloading(String reciterKey, int surahNumber, int ayahNumber);

  /// Stores the fetched audio and marks the row `completed`.
  Future<void> saveAudio(
    String reciterKey,
    int surahNumber,
    int ayahNumber,
    Uint8List bytes,
  );

  /// Marks one ayah `failed`, keeping the row for a later retry.
  Future<void> markFailed(String reciterKey, int surahNumber, int ayahNumber);

  /// Resets every `downloading` row for [reciterKey] back to `pending`.
  ///
  /// Called at the start of every download run, before anything else — see
  /// `DownloadManager.start`.
  Future<void> resetStuckDownloads(String reciterKey);

  /// Every ayah currently `pending` or `failed` for [reciterKey], in Mushaf
  /// order — the worklist a run actually has to fetch.
  Future<List<AyahAudio>> getOutstanding(String reciterKey);

  /// Aggregate counts for [reciterKey], against [totalAyahCount] (6,236).
  Future<DownloadProgress> progressFor(String reciterKey, int totalAyahCount);

  /// The stored audio bytes for one ayah, or null if not downloaded.
  Future<Uint8List?> getAudioBytes(
    String reciterKey,
    int surahNumber,
    int ayahNumber,
  );
}
