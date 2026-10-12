import 'package:shared_preferences/shared_preferences.dart';

import '../domain/mushaf_page_type.dart';
import '../domain/preference_keys.dart';
import '../domain/reading_preferences_repository.dart';
import '../domain/scrolling_mode.dart';

/// Stores the reader's display preferences in [SharedPreferences].
class ReadingPreferencesRepositoryImpl implements ReadingPreferencesRepository {
  static const MushafPageType _defaultPageType = MushafPageType.standard;
  static const ScrollingMode _defaultScrollingMode = ScrollingMode.juz;
  static const int _defaultKhatmaNotifyMinutes = 20 * 60; // 8:00 PM.

  final SharedPreferences _prefs;

  const ReadingPreferencesRepositoryImpl(this._prefs);

  @override
  MushafPageType getPageType() {
    final stored = _prefs.getString(PreferenceKeys.pageType);
    return MushafPageType.values.firstWhere(
      (type) => type.name == stored,
      orElse: () => _defaultPageType,
    );
  }

  @override
  Future<void> setPageType(MushafPageType type) =>
      _prefs.setString(PreferenceKeys.pageType, type.name);

  @override
  bool getShowPageInfo() => _prefs.getBool(PreferenceKeys.showPageInfo) ?? true;

  @override
  Future<void> setShowPageInfo({required bool value}) =>
      _prefs.setBool(PreferenceKeys.showPageInfo, value);

  @override
  bool getDisplayMarkerPopups() =>
      _prefs.getBool(PreferenceKeys.displayMarkerPopups) ?? true;

  @override
  Future<void> setDisplayMarkerPopups({required bool value}) =>
      _prefs.setBool(PreferenceKeys.displayMarkerPopups, value);

  @override
  bool getHighlightBookmarks() =>
      _prefs.getBool(PreferenceKeys.highlightBookmarks) ?? true;

  @override
  Future<void> setHighlightBookmarks({required bool value}) =>
      _prefs.setBool(PreferenceKeys.highlightBookmarks, value);

  @override
  bool getVolumeKeyNavigation() =>
      _prefs.getBool(PreferenceKeys.volumeKeyNavigation) ?? false;

  @override
  Future<void> setVolumeKeyNavigation({required bool value}) =>
      _prefs.setBool(PreferenceKeys.volumeKeyNavigation, value);

  @override
  ScrollingMode getScrollingMode() {
    final stored = _prefs.getString(PreferenceKeys.scrollingMode);
    return ScrollingMode.values.firstWhere(
      (mode) => mode.name == stored,
      orElse: () => _defaultScrollingMode,
    );
  }

  @override
  Future<void> setScrollingMode(ScrollingMode mode) =>
      _prefs.setString(PreferenceKeys.scrollingMode, mode.name);

  @override
  double getAutoScrollSpeed() =>
      _prefs.getDouble(PreferenceKeys.autoScrollSpeed) ?? 1.0;

  @override
  Future<void> setAutoScrollSpeed(double multiplier) =>
      _prefs.setDouble(PreferenceKeys.autoScrollSpeed, multiplier);

  @override
  bool getKhatmaNotify() =>
      _prefs.getBool(PreferenceKeys.khatmaNotify) ?? false;

  @override
  Future<void> setKhatmaNotify({required bool value}) =>
      _prefs.setBool(PreferenceKeys.khatmaNotify, value);

  @override
  int getKhatmaNotifyMinutes() =>
      _prefs.getInt(PreferenceKeys.khatmaNotifyMinutes) ??
      _defaultKhatmaNotifyMinutes;

  @override
  Future<void> setKhatmaNotifyMinutes(int minutes) =>
      _prefs.setInt(PreferenceKeys.khatmaNotifyMinutes, minutes);
}
