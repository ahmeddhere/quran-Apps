import 'hadith_reading_position.dart';

/// Persists the last hadith read across app sessions, the Hadith feature's
/// counterpart to `ReadingProgressRepository` for the Mushaf.
abstract class HadithProgressRepository {
  /// The last position read, or **null** on a device that has never opened a
  /// hadith.
  ///
  /// Null is deliberately not "the first hadith of the first book": a reader
  /// who has never opened anything should be met by the normal flow — the
  /// Nine Books, then the Fahras — not dropped into a hadith they never
  /// chose. See `HadithBaabListScreen.openChapter`.
  Future<HadithReadingPosition?> getLastPosition();

  /// Stores [position] as the last hadith read, replacing any earlier one.
  Future<void> savePosition(HadithReadingPosition position);

  /// Forgets the last hadith read — the reader's explicit "start from the
  /// beginning": the Hadith tab opens on the Nine Books again until another
  /// hadith is read.
  Future<void> clearPosition();
}
