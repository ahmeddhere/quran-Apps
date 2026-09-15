import 'package:flutter/foundation.dart';

import '../domain/mushaf_page_type.dart';
import '../domain/reading_preferences_repository.dart';
import '../domain/scrolling_mode.dart';

/// Holds the reader's display preferences and persists changes.
///
/// A [ChangeNotifier], unlike `AppSettings`, because the reader has to react
/// the moment one of these changes — a highlight appearing, a page's info
/// band showing or hiding — not only the next time it is opened. Seeded with
/// the values read at startup, the same as [ThemeProvider].
class ReadingPreferencesProvider extends ChangeNotifier {
  final ReadingPreferencesRepository _repository;

  ReadingPreferencesProvider(
    this._repository, {
    required MushafPageType initialPageType,
    required bool initialShowPageInfo,
    required bool initialDisplayMarkerPopups,
    required bool initialHighlightBookmarks,
    required bool initialVolumeKeyNavigation,
    required ScrollingMode initialScrollingMode,
  }) : _pageType = initialPageType,
       _showPageInfo = initialShowPageInfo,
       _displayMarkerPopups = initialDisplayMarkerPopups,
       _highlightBookmarks = initialHighlightBookmarks,
       _volumeKeyNavigation = initialVolumeKeyNavigation,
       _scrollingMode = initialScrollingMode;

  MushafPageType _pageType;
  bool _showPageInfo;
  bool _displayMarkerPopups;
  bool _highlightBookmarks;
  bool _volumeKeyNavigation;
  ScrollingMode _scrollingMode;

  MushafPageType get pageType => _pageType;
  bool get showPageInfo => _showPageInfo;
  bool get displayMarkerPopups => _displayMarkerPopups;
  bool get highlightBookmarks => _highlightBookmarks;
  bool get volumeKeyNavigation => _volumeKeyNavigation;

  /// The unit the reader moves through the Mushaf by. The reader watches this
  /// and re-seats itself on the new unit's boundary when it changes — see
  /// `QuranReaderScreen`.
  ScrollingMode get scrollingMode => _scrollingMode;

  Future<void> setPageType(MushafPageType type) async {
    if (type == _pageType) return;
    _pageType = type;
    notifyListeners();
    await _repository.setPageType(type);
  }

  Future<void> setShowPageInfo({required bool value}) async {
    if (value == _showPageInfo) return;
    _showPageInfo = value;
    notifyListeners();
    await _repository.setShowPageInfo(value: value);
  }

  Future<void> setDisplayMarkerPopups({required bool value}) async {
    if (value == _displayMarkerPopups) return;
    _displayMarkerPopups = value;
    notifyListeners();
    await _repository.setDisplayMarkerPopups(value: value);
  }

  Future<void> setHighlightBookmarks({required bool value}) async {
    if (value == _highlightBookmarks) return;
    _highlightBookmarks = value;
    notifyListeners();
    await _repository.setHighlightBookmarks(value: value);
  }

  Future<void> setVolumeKeyNavigation({required bool value}) async {
    if (value == _volumeKeyNavigation) return;
    _volumeKeyNavigation = value;
    notifyListeners();
    await _repository.setVolumeKeyNavigation(value: value);
  }

  Future<void> setScrollingMode(ScrollingMode mode) async {
    if (mode == _scrollingMode) return;
    _scrollingMode = mode;
    notifyListeners();
    await _repository.setScrollingMode(mode);
  }
}
