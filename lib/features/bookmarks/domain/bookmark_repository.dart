import 'bookmark.dart';

/// Persists user bookmarks across app sessions.
///
/// Every method may throw [AppDatabaseException]; callers are expected to
/// surface that rather than let it escape into the widget tree. There is no
/// `toggle` here on purpose — toggling is a decision made against state the UI
/// already holds, and the provider makes it so the icon can flip on the frame
/// the reader taps rather than after a disk write.
abstract class BookmarkRepository {
  /// Saved bookmarks, newest first.
  Future<List<Bookmark>> getBookmarks();

  /// Inserts [bookmark], or refreshes the context of the one already on that
  /// page. Returns the stored row, with its database id.
  Future<Bookmark> saveBookmark(Bookmark bookmark);

  /// Removes the bookmark on [pageNumber], if any. Returns whether one went.
  Future<bool> removeBookmark(int pageNumber);

  /// Removes every bookmark. Returns how many were deleted.
  Future<int> clearBookmarks();

  /// Whether [pageNumber] currently holds a bookmark.
  Future<bool> isBookmarked(int pageNumber);
}
