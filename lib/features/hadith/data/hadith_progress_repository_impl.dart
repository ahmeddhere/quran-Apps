import 'package:shared_preferences/shared_preferences.dart';

import '../domain/hadith_progress_repository.dart';
import '../domain/hadith_reading_position.dart';

/// Stores the last hadith read in [SharedPreferences], the same way
/// `ReadingProgressRepositoryImpl` stores the last Mushaf page. The Hadith
/// database itself is untouched — it ships read-only with the app, and where
/// one reader got to is not part of the corpus.
///
/// All three ids live in **one** string value rather than three int keys, so
/// a position is always written and read whole: a half-updated set of keys
/// would name a hadith in a chapter it isn't in, and restoring would jump
/// somewhere the reader never was. Anything that doesn't parse back into
/// three ids reads as no position at all rather than as a partial one.
class HadithProgressRepositoryImpl implements HadithProgressRepository {
  /// Storage key. Public so tests can assert on what was persisted.
  static const String lastHadithKey = 'hadith_last_read_position';

  final SharedPreferences _prefs;

  const HadithProgressRepositoryImpl(this._prefs);

  @override
  Future<HadithReadingPosition?> getLastPosition() async {
    final stored = _prefs.getString(lastHadithKey);
    if (stored == null) return null;

    // "book:chapter:id", plus ":key" since hadith keys exist. The key
    // itself contains ':' ("bukhari:402b"), so everything after the third
    // separator is the key.
    // A real key always has its own ':' ("slug:ref"), so the keyed form
    // splits into five or more parts — four is a malformed value.
    final parts = stored.split(':');
    if (parts.length != 3 && parts.length < 5) return null;
    final bookId = int.tryParse(parts[0]);
    final chapterId = int.tryParse(parts[1]);
    final hadithId = int.tryParse(parts[2]);
    if (bookId == null || chapterId == null || hadithId == null) return null;

    return HadithReadingPosition(
      bookId: bookId,
      chapterId: chapterId,
      hadithId: hadithId,
      hadithKey: parts.length > 3 ? parts.sublist(3).join(':') : null,
    );
  }

  @override
  Future<void> savePosition(HadithReadingPosition position) => _prefs.setString(
    lastHadithKey,
    [
      position.bookId,
      position.chapterId,
      position.hadithId,
      ?position.hadithKey,
    ].join(':'),
  );

  @override
  Future<void> clearPosition() => _prefs.remove(lastHadithKey);
}
