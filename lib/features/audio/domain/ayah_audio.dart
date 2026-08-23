import 'download_status.dart';

/// One ayah's download record for one reciter.
///
/// Deliberately carries no audio bytes — every place this type is used
/// (progress counts, worklists, status checks) only needs to know *whether*
/// and *how* a row is stored, not the BLOB itself. Reading the audio is a
/// separate, explicit call ([AudioRepository.getAudioBytes]), so listing or
/// scanning downloads never pulls megabytes of audio into memory.
class AyahAudio {
  final int? id;
  final String reciterKey;
  final int surahNumber;
  final int ayahNumber;
  final DownloadStatus status;
  final int? byteSize;
  final DateTime updatedAt;

  const AyahAudio({
    this.id,
    required this.reciterKey,
    required this.surahNumber,
    required this.ayahNumber,
    required this.status,
    required this.updatedAt,
    this.byteSize,
  });
}

/// Download progress for one reciter, aggregated from the database.
class DownloadProgress {
  final int total;
  final int completed;
  final int failed;

  const DownloadProgress({
    required this.total,
    required this.completed,
    required this.failed,
  });

  static const DownloadProgress zero = DownloadProgress(
    total: 0,
    completed: 0,
    failed: 0,
  );

  bool get isComplete => total > 0 && completed == total;

  double get fraction => total == 0 ? 0 : completed / total;
}
