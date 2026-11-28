import 'package:flutter/foundation.dart';

/// A hadith the reader has saved, and when.
@immutable
class HadithBookmark {
  final int hadithId;
  final DateTime createdAt;

  const HadithBookmark({required this.hadithId, required this.createdAt});

  @override
  bool operator ==(Object other) =>
      other is HadithBookmark &&
      other.hadithId == hadithId &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(hadithId, createdAt);
}

/// Persists the reader's hadith bookmarks, in the app's writable user
/// database — never the bundled, read-only `assets/hadith.db`.
///
/// Every method may throw `AppDatabaseException`; callers surface that
/// rather than let it escape into the widget tree — see `TagRepository`
/// for the same contract.
abstract class HadithBookmarkRepository {
  /// Every bookmark, newest first.
  Future<List<HadithBookmark>> getBookmarks();

  /// Bookmarks the hadith, or does nothing if it is bookmarked already.
  /// [hadithKey] — the hadith's stable `Hadith.hadithKey` — is stored with
  /// it so the bookmark follows the hadith if `assets/hadith.db` renumbers.
  Future<void> addBookmark({required int hadithId, String? hadithKey});

  /// Removes the hadith's bookmark, if any. Returns whether one was removed.
  Future<bool> removeBookmark(int hadithId);
}
