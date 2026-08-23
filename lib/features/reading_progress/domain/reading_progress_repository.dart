/// Persists the reader's last-read page across app sessions.
abstract class ReadingProgressRepository {
  /// The last page read, or **null** if this device has never read one.
  ///
  /// Null and page 1 are deliberately not the same answer: opening the Mushaf
  /// where it was left is right for someone returning to it, and wrong for
  /// someone who has never opened it at all — they should be met by the index,
  /// not by a page they never chose. See `QuranApp`.
  Future<int?> getLastReadPage();

  /// Stores [pageNumber], clamped to the Mushaf's page range.
  Future<void> saveLastReadPage(int pageNumber);
}
