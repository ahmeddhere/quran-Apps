/// Tracks which of a reciter's per-ayah audio files have actually been
/// written to disk.
///
/// A fast, queryable record alongside the files themselves — not a
/// replacement for checking the files exist. [GappedDownloadStrategy] treats
/// a file as already downloaded when either this repository or the
/// filesystem itself says so, and backfills a row here the moment it finds
/// one on disk with no record of it (an install upgrading from a build that
/// shipped before this repository existed), so the two never drift apart for
/// long.
abstract class AudioDownloadRepository {
  /// The subset of [fileNames] recorded as downloaded for [reciterId].
  Future<Set<String>> downloadedFileNames({
    required int reciterId,
    required Iterable<String> fileNames,
  });

  /// Records [fileName] as downloaded for [reciterId].
  ///
  /// Safe to call again for the same pair — a file already recorded is left
  /// with its original [DateTime], not bumped to now.
  Future<void> recordDownloaded({
    required int reciterId,
    required String fileName,
  });

  /// Every reciter id with at least one file recorded as downloaded — what
  /// the reciter picker uses to sort a reciter into "Qaris with Downloads"
  /// rather than the general catalog.
  Future<Set<int>> reciterIdsWithDownloads();

  /// Removes [fileNames]' records for [reciterId] — the counterpart to
  /// [recordDownloaded], called once the files themselves have been deleted
  /// from disk so the two never drift apart.
  Future<void> forgetDownloaded({
    required int reciterId,
    required Iterable<String> fileNames,
  });
}
