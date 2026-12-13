import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/mushaf.dart';
import '../domain/reading_progress_repository.dart';
import 'recent_pages_store.dart';

/// Stores the last-read page as a single int in [SharedPreferences].
///
/// The range is enforced on both sides: a page outside the Mushaf is clamped
/// on write, and a stored value that is somehow still out of range (an older
/// build, a hand-edited preference) reads as no progress at all rather than as
/// a page — a nonsense value is not evidence that anything was ever read.
class ReadingProgressRepositoryImpl implements ReadingProgressRepository {
  /// Storage key. Public so tests can assert on what was persisted.
  static const String lastReadPageKey = 'last_read_page';

  final SharedPreferences _prefs;

  /// Also told of every saved page, for the backup's `recentPages`.
  final RecentPagesStore? _recentPages;

  const ReadingProgressRepositoryImpl(
    this._prefs, {
    RecentPagesStore? recentPages,
  }) : _recentPages = recentPages;

  @override
  Future<int?> getLastReadPage() async {
    final stored = _prefs.getInt(lastReadPageKey);
    if (stored == null || !Mushaf.containsPage(stored)) return null;
    return stored;
  }

  @override
  Future<void> saveLastReadPage(int pageNumber) async {
    await _prefs.setInt(lastReadPageKey, Mushaf.clampPage(pageNumber));
    await _recentPages?.record(pageNumber);
  }
}
