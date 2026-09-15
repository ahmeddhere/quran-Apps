/// A strategy for getting a range of Quran audio onto local storage.
///
/// Kept as a strategy interface rather than one fixed download routine so
/// how the files are laid out (one per ayah vs. one per surah) is a plugged-
/// in decision — see `GappedDownloadStrategy`, the only implementation this
/// app ships so far.
abstract class DownloadStrategy {
  /// How many files a run of [downloadFiles] needs, known up front — the
  /// denominator for a progress indicator before anything has downloaded.
  int fileCount();

  /// Fetches every required file that is not already on disk.
  ///
  /// Returns true once every required file is present locally, whether it
  /// was already there or was just fetched. Returns false, and stops rather
  /// than continuing on to the remaining files, the moment one required
  /// download fails.
  Future<bool> downloadFiles();
}
