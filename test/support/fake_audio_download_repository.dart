import 'package:quran_app/features/audio/domain/audio_download_repository.dart';

/// In-memory [AudioDownloadRepository] — no database involved.
class FakeAudioDownloadRepository implements AudioDownloadRepository {
  final Set<(int, String)> _recorded = {};

  @override
  Future<Set<String>> downloadedFileNames({
    required int reciterId,
    required Iterable<String> fileNames,
  }) async => {
    for (final name in fileNames)
      if (_recorded.contains((reciterId, name))) name,
  };

  @override
  Future<void> recordDownloaded({
    required int reciterId,
    required String fileName,
  }) async {
    _recorded.add((reciterId, fileName));
  }

  @override
  Future<Set<int>> reciterIdsWithDownloads() async => {
    for (final entry in _recorded) entry.$1,
  };

  @override
  Future<void> forgetDownloaded({
    required int reciterId,
    required Iterable<String> fileNames,
  }) async {
    for (final name in fileNames) {
      _recorded.remove((reciterId, name));
    }
  }
}
