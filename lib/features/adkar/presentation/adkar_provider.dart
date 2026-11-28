import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/adhkar_routine.dart';
import '../domain/adkar.dart';
import '../domain/adkar_repository.dart';

/// One dua match from [AdkarProvider.search], carrying the category it
/// belongs to so a result can be opened straight into the right reader
/// screen, scrolled to the right dua.
class AdkarSearchResult {
  final AdkarCategory category;
  final AdkarDhikr dhikr;

  const AdkarSearchResult({required this.category, required this.dhikr});
}

/// Drives the Adkar (Hisnul Muslim) feature: the category catalog — loaded
/// once at startup, see [AdkarRepository.loadCategories] — plus favorites
/// and per-dua tap-counter progress, both backed by [AdkarRepository].
class AdkarProvider extends ChangeNotifier {
  final AdkarRepository _repository;
  final List<AdkarCategory> categories;

  late final Set<int> _favoriteCategoryIds;
  final Map<String, int> _counts = {};
  late bool _showTranslation;

  /// Told of every counted tap (delta 1) and undo (-1), with whether the
  /// dua is now complete — what feeds the Activity Report's Adkar log.
  final void Function(
    AdkarCategory category,
    AdkarDhikr dhikr,
    int delta, {
    required bool categoryDone,
  })?
  onCounted;

  AdkarProvider(
    this._repository, {
    required this.categories,
    this.onCounted,
  }) {
    _favoriteCategoryIds = _repository.getFavoriteCategoryIds();
    _showTranslation = _repository.getShowTranslation();
  }

  /// Whether the reader shows each dhikr's English translation underneath
  /// its Arabic text — on by default, toggled from the reader screen's menu.
  bool get showTranslation => _showTranslation;

  void toggleShowTranslation() {
    _showTranslation = !_showTranslation;
    notifyListeners();
    unawaited(_repository.setShowTranslation(value: _showTranslation));
  }

  /// The composite handle a dua is addressed by everywhere in this feature
  /// — a dua's own id is only unique within its category. Used for
  /// per-dua counters; favorites are at the category level (see
  /// [isFavoriteCategory]), not this granularity.
  static String keyFor(int categoryId, int dhikrId) => '$categoryId:$dhikrId';

  /// Whether [category] — a whole Dua, the thing "All Dhikr" lists — is
  /// favorited. Favoriting is at this granularity throughout, not the
  /// individual duas inside a category, so a favorited category always
  /// shows as the one row it already is everywhere else in this feature.
  bool isFavoriteCategory(int categoryId) =>
      _favoriteCategoryIds.contains(categoryId);

  void toggleCategoryFavorite(int categoryId) {
    final value = !_favoriteCategoryIds.contains(categoryId);
    if (value) {
      _favoriteCategoryIds.add(categoryId);
    } else {
      _favoriteCategoryIds.remove(categoryId);
    }
    notifyListeners();
    unawaited(_repository.setCategoryFavorite(categoryId, value: value));
  }

  /// Every favorited category, in catalog order — what the Favorites tab
  /// lists, laid out exactly like "All Dhikr" since it's the same rows,
  /// just filtered.
  List<AdkarCategory> get favorites =>
      categories.where((c) => _favoriteCategoryIds.contains(c.id)).toList();

  int getCount(String key) => _counts[key] ?? _repository.getCount(key);

  /// Index, within [category.items], of the first dhikr that isn't done
  /// yet — where the reader's sequential counter resumes from when a
  /// category is reopened. Returns `items.length` once every dhikr in it
  /// is done. A dhikr with no specified target ([AdkarDhikr.count] null —
  /// hisnmuslim.com itself leaves a handful unspecified) counts as done
  /// once tapped at least once, since there's no target to compare
  /// against.
  int firstIncompleteIndex(AdkarCategory category) {
    for (var i = 0; i < category.items.length; i++) {
      final item = category.items[i];
      final count = getCount(keyFor(category.id, item.id));
      final target = item.count;
      final done = target == null ? count >= 1 : count >= target;
      if (!done) return i;
    }
    return category.items.length;
  }

  /// Adds one tap to [dhikr]'s counter. Capped at its own target once it
  /// has one — unlike Tasbih's single counter, this never wraps back to
  /// zero; reaching the target is that dhikr's completion, not a new loop.
  /// A dhikr with no target (see [firstIncompleteIndex]) just counts up
  /// with no ceiling and never reports itself complete, since there's
  /// nothing to complete toward — the reader moves on by swiping instead.
  bool incrementDhikr(AdkarCategory category, AdkarDhikr dhikr) {
    final key = keyFor(category.id, dhikr.id);
    final target = dhikr.count;
    final current = getCount(key);
    if (target != null && current >= target) return true;
    final next = current + 1;
    _counts[key] = next;
    notifyListeners();
    unawaited(_repository.saveCount(key, next));
    onCounted?.call(
      category,
      dhikr,
      1,
      categoryDone: firstIncompleteIndex(category) == category.items.length,
    );
    return target != null && next >= target;
  }

  /// Undoes a misclick — steps one dhikr's count back down, never below
  /// zero. What the reader screen's counter calls on a long-press.
  void decrementDhikr(AdkarCategory category, AdkarDhikr dhikr) {
    final key = keyFor(category.id, dhikr.id);
    final current = getCount(key);
    if (current <= 0) return;
    final next = current - 1;
    _counts[key] = next;
    notifyListeners();
    unawaited(_repository.saveCount(key, next));
    onCounted?.call(category, dhikr, -1, categoryDone: false);
  }

  void resetCategory(AdkarCategory category) {
    for (final dhikr in category.items) {
      _counts[keyFor(category.id, dhikr.id)] = 0;
    }
    notifyListeners();
    unawaited(_repository.resetCategoryCounts(category.id));
  }

  /// Zeroes just [dhikr]'s own count, leaving the rest of the Dua's
  /// progress untouched — the reader screen's per-dhikr reset button, a
  /// finer grain than [resetCategory]'s whole-Dua restart.
  void resetDhikr(AdkarCategory category, AdkarDhikr dhikr) {
    final key = keyFor(category.id, dhikr.id);
    if (getCount(key) == 0) return;
    _counts[key] = 0;
    notifyListeners();
    unawaited(_repository.saveCount(key, 0));
  }

  late final Map<AdhkarRoutine, AdkarCategory?> _routines = {
    for (final routine in AdhkarRoutine.values)
      routine: routine.from(categories),
  };

  /// The morning or evening list, cut from the catalog once (see
  /// [AdhkarRoutine.from]); null when the catalog lacks its chapter.
  AdkarCategory? routine(AdhkarRoutine routine) => _routines[routine];

  /// Duas whose text, or whose category name, contains [query] — a plain
  /// substring match, case-insensitive. Cheap enough to run on every
  /// keystroke: the whole catalog is ~700 short duas already held in memory.
  List<AdkarSearchResult> search(String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return const [];
    final results = <AdkarSearchResult>[];
    for (final category in categories) {
      final categoryMatches = category.name.toLowerCase().contains(needle);
      for (final dhikr in category.items) {
        if (categoryMatches || dhikr.text.toLowerCase().contains(needle)) {
          results.add(AdkarSearchResult(category: category, dhikr: dhikr));
        }
      }
    }
    return results;
  }
}
