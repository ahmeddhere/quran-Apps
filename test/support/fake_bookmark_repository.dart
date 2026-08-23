import 'package:quran_app/features/bookmarks/domain/bookmark.dart';
import 'package:quran_app/features/bookmarks/domain/bookmark_repository.dart';

/// In-memory [BookmarkRepository] for widget tests.
///
/// The real repository talks to sqflite, and sqflite's I/O never completes
/// inside a widget test's FakeAsync zone — the same reason the Quran metadata
/// cache is loaded in `setUpAll` rather than inside `testWidgets`. This stands
/// in for it so widget tests exercise the UI deterministically; the storage
/// layer itself is covered against a real database in
/// `bookmark_repository_test.dart`.
class FakeBookmarkRepository implements BookmarkRepository {
  final List<Bookmark> rows = [];

  int _nextId = 1;

  /// When set, every write throws this instead of succeeding — for exercising
  /// the provider's rollback path.
  Object? failWith;

  @override
  Future<List<Bookmark>> getBookmarks() async =>
      [...rows]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  @override
  Future<Bookmark> saveBookmark(Bookmark bookmark) async {
    _throwIfFailing();
    final existing = rows.indexWhere(
      (r) => r.pageNumber == bookmark.pageNumber,
    );
    if (existing >= 0) {
      // Matches the real upsert: the stored row keeps its id and createdAt.
      final stored = rows[existing].copyWith(
        surahId: bookmark.surahId,
        ayahNumber: bookmark.ayahNumber,
        juzNumber: bookmark.juzNumber,
        label: bookmark.label,
        updatedAt: DateTime.now(),
      );
      rows[existing] = stored;
      return stored;
    }
    final stored = bookmark.copyWith(id: _nextId++);
    rows.add(stored);
    return stored;
  }

  @override
  Future<bool> removeBookmark(int pageNumber) async {
    _throwIfFailing();
    final before = rows.length;
    rows.removeWhere((row) => row.pageNumber == pageNumber);
    return rows.length != before;
  }

  @override
  Future<int> clearBookmarks() async {
    _throwIfFailing();
    final removed = rows.length;
    rows.clear();
    return removed;
  }

  @override
  Future<bool> isBookmarked(int pageNumber) async =>
      rows.any((row) => row.pageNumber == pageNumber);

  void _throwIfFailing() {
    final failure = failWith;
    if (failure != null) throw failure;
  }
}
