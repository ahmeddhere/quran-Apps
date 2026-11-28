import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../domain/hadith.dart';
import '../domain/hadith_bookmark_repository.dart';
import '../domain/hadith_repository.dart';

/// The reader's hadith bookmarks, held in memory for the reader's bookmark
/// button and the Bookmarks screen, and kept in step with
/// [HadithBookmarkRepository].
class HadithBookmarkProvider extends ChangeNotifier {
  final HadithBookmarkRepository _bookmarks;
  final HadithRepository _hadith;

  HadithBookmarkProvider(this._bookmarks, this._hadith) {
    unawaited(_load());
  }

  /// The provider above [context], or null where none is (a test that does
  /// not set one up) — the bookmark button then just doesn't show. Rebuilds
  /// [context] on changes, like `context.watch`.
  static HadithBookmarkProvider? maybeOf(BuildContext context) {
    try {
      return Provider.of<HadithBookmarkProvider>(context);
    } on ProviderNotFoundException {
      return null;
    }
  }

  List<HadithBookmark> _list = const [];
  Set<int> _ids = const {};
  bool _loaded = false;

  /// Every bookmark, newest first.
  List<HadithBookmark> get bookmarks => _list;

  /// False until the saved bookmarks have been read.
  bool get isLoaded => _loaded;

  bool isBookmarked(int hadithId) => _ids.contains(hadithId);

  Future<void> _load() async {
    try {
      _set(await _bookmarks.getBookmarks());
    } catch (error) {
      debugPrint('HadithBookmarkProvider: could not load ($error)');
    }
    _loaded = true;
    notifyListeners();
  }

  void _set(List<HadithBookmark> list) {
    _list = List.unmodifiable(list);
    _ids = {for (final b in list) b.hadithId};
  }

  /// Bookmarks [hadith], or removes its bookmark. Returns whether it is
  /// bookmarked now. Throws `AppDatabaseException` if it could not be saved;
  /// nothing changes on screen then.
  Future<bool> toggle(Hadith hadith) async {
    if (isBookmarked(hadith.id)) {
      await remove(hadith.id);
      return false;
    }
    await _bookmarks.addBookmark(
      hadithId: hadith.id,
      hadithKey: hadith.hadithKey,
    );
    _set([
      HadithBookmark(hadithId: hadith.id, createdAt: DateTime.now()),
      ..._list,
    ]);
    notifyListeners();
    return true;
  }

  /// Removes the bookmark on [hadithId]. Throws `AppDatabaseException` if it
  /// could not be removed.
  Future<void> remove(int hadithId) async {
    await _bookmarks.removeBookmark(hadithId);
    _set([
      for (final b in _list)
        if (b.hadithId != hadithId) b,
    ]);
    notifyListeners();
  }

  /// Removes every bookmark — the Bookmarks page's Clear all.
  Future<void> clearAll() async {
    for (final b in _list) {
      await _bookmarks.removeBookmark(b.hadithId);
    }
    _set(const []);
    notifyListeners();
  }

  /// Puts back [hadiths] (newest first, as [hadiths] returned them) — the
  /// Undo after Clear all. Saved oldest first, so they keep their order.
  Future<void> restore(List<Hadith> hadiths) async {
    for (final hadith in hadiths.reversed) {
      await _bookmarks.addBookmark(
        hadithId: hadith.id,
        hadithKey: hadith.hadithKey,
      );
    }
    _set(await _bookmarks.getBookmarks());
    notifyListeners();
  }

  /// The bookmarked hadiths, newest first — those the bundled database still
  /// has; one it no longer carries is left out rather than guessed at.
  Future<List<Hadith>> hadiths() async {
    final byId = await _hadith.getHadithsByIds(_list.map((b) => b.hadithId));
    return [for (final b in _list) ?byId[b.hadithId]];
  }
}
