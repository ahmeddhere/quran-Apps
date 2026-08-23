import 'package:flutter/foundation.dart';

import '../domain/bookmark.dart';
import '../domain/bookmark_repository.dart';

/// Exposes the user's bookmarks to the UI and keeps them in sync with storage.
///
/// Seeded with [initialBookmarks] read during startup, so the list is never in
/// a loading state on the first frame.
///
/// Every mutation is applied to the in-memory list *first* and persisted after.
/// A bookmark toggle changes one glyph in the reader's top bar, and waiting on
/// a disk write to show it would put a visible delay on the one piece of
/// feedback the tap produces — the page itself does not move. If the write
/// fails the change is rolled back and [errorMessage] is set, so the list can
/// never claim something was saved that was not.
class BookmarkProvider extends ChangeNotifier {
  final BookmarkRepository _repository;

  BookmarkProvider(
    this._repository, {
    List<Bookmark> initialBookmarks = const [],
  }) : _bookmarks = _sorted(initialBookmarks) {
    _pages = {for (final bookmark in _bookmarks) bookmark.pageNumber};
  }

  List<Bookmark> _bookmarks;

  /// Bookmarked page numbers, kept alongside the list purely for lookups: the
  /// reader asks "is this page bookmarked?" on every page turn, and a set
  /// answers in constant time where scanning the list does not.
  late Set<int> _pages;

  String? _errorMessage;

  /// Saved bookmarks, newest first.
  List<Bookmark> get bookmarks => List.unmodifiable(_bookmarks);

  bool get isEmpty => _bookmarks.isEmpty;

  int get count => _bookmarks.length;

  /// Set when a write failed and the change was rolled back. The UI shows it
  /// once and calls [clearError].
  String? get errorMessage => _errorMessage;

  bool isBookmarked(int pageNumber) => _pages.contains(pageNumber);

  /// The bookmark saved on [pageNumber], or null.
  Bookmark? bookmarkFor(int pageNumber) {
    for (final bookmark in _bookmarks) {
      if (bookmark.pageNumber == pageNumber) return bookmark;
    }
    return null;
  }

  /// Adds [bookmark] if its page is not saved, removes it if it is.
  ///
  /// Returns whether the page is bookmarked after the call, so the caller can
  /// word its confirmation without re-reading the list.
  Future<bool> toggle(Bookmark bookmark) async {
    if (isBookmarked(bookmark.pageNumber)) {
      await remove(bookmark.pageNumber);
      return false;
    }
    await add(bookmark);
    return true;
  }

  Future<void> add(Bookmark bookmark) async {
    final previous = _snapshot();
    _apply([bookmark, ..._bookmarks.where((b) => b != bookmark)]);

    await _persist(
      () async {
        // Swap the optimistic row for the stored one, which carries the
        // database id the list rows are keyed on.
        final saved = await _repository.saveBookmark(bookmark);
        _apply([saved, ..._bookmarks.where((b) => b != saved)]);
      },
      onFailure: previous,
      what: 'save this bookmark',
    );
  }

  Future<void> remove(int pageNumber) async {
    final previous = _snapshot();
    _apply(_bookmarks.where((b) => b.pageNumber != pageNumber));

    await _persist(
      () => _repository.removeBookmark(pageNumber),
      onFailure: previous,
      what: 'remove this bookmark',
    );
  }

  /// Puts a removed bookmark back exactly as it was — the Undo path.
  ///
  /// Distinct from [add] only in intent, but naming it separately keeps the
  /// call sites readable: the snackbar restores, the top bar adds.
  Future<void> restore(Bookmark bookmark) => add(bookmark);

  Future<void> clearAll() async {
    if (_bookmarks.isEmpty) return;
    final previous = _snapshot();
    _apply(const []);

    await _persist(
      () => _repository.clearBookmarks(),
      onFailure: previous,
      what: 'clear your bookmarks',
    );
  }

  /// Puts every bookmark back after a cleared list is undone.
  Future<void> restoreAll(List<Bookmark> bookmarks) async {
    final previous = _snapshot();
    _apply(bookmarks);

    await _persist(
      () async {
        for (final bookmark in bookmarks) {
          await _repository.saveBookmark(bookmark);
        }
        _apply(await _repository.getBookmarks());
      },
      onFailure: previous,
      what: 'restore your bookmarks',
    );
  }

  /// Re-reads the list from storage. Not needed in normal use — the provider
  /// is the only writer — but it is how the import that runs at startup and any
  /// future external change are picked up.
  Future<void> refresh() async {
    try {
      _apply(await _repository.getBookmarks());
    } catch (error) {
      _fail('load your bookmarks', error);
    }
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  // ---- internals ----------------------------------------------------------

  List<Bookmark> _snapshot() => List.of(_bookmarks);

  /// Replaces the list, re-derives the lookup set and repaints.
  void _apply(Iterable<Bookmark> bookmarks) {
    _bookmarks = _sorted(bookmarks);
    _pages = {for (final bookmark in _bookmarks) bookmark.pageNumber};
    notifyListeners();
  }

  /// Runs a write, rolling the in-memory list back to [onFailure] if it throws.
  Future<void> _persist(
    Future<void> Function() write, {
    required List<Bookmark> onFailure,
    required String what,
  }) async {
    try {
      await write();
      if (_errorMessage != null) clearError();
    } catch (error) {
      _apply(onFailure);
      _fail(what, error);
    }
  }

  void _fail(String what, Object error) {
    debugPrint('BookmarkProvider: failed to $what — $error');
    _errorMessage = "Couldn't $what. Please try again.";
    notifyListeners();
  }

  /// Newest first, so the list reads as a history. Ties break on page number
  /// rather than being left to the sort's stability, which a list rebuilt from
  /// an optimistic insert and one rebuilt from the database would not agree on.
  static List<Bookmark> _sorted(Iterable<Bookmark> bookmarks) {
    return [...bookmarks]..sort((a, b) {
      final byTime = b.createdAt.compareTo(a.createdAt);
      return byTime != 0 ? byTime : a.pageNumber.compareTo(b.pageNumber);
    });
  }
}
