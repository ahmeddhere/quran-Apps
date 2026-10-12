import 'mushaf_page_type.dart';
import 'scrolling_mode.dart';

/// Persists the reader's own display preferences — the "Reading
/// Preferences" section of Settings — as distinct from [SettingsRepository]
/// (theme, translation) and `AppSettings` (audio).
///
/// Every setter writes through immediately, the same as `AppSettings`: these
/// are plain bool/enum values already resolved from `SharedPreferences` in
/// memory, so there is no meaningful I/O wait to hide behind a cache.
abstract class ReadingPreferencesRepository {
  MushafPageType getPageType();

  Future<void> setPageType(MushafPageType type);

  /// Overlay of page number, Surah name and Juz' number while reading.
  /// Defaults to on.
  bool getShowPageInfo();

  Future<void> setShowPageInfo({required bool value});

  /// Popup shown on reaching a Juz' or Maqra' boundary. Defaults to on.
  bool getDisplayMarkerPopups();

  Future<void> setDisplayMarkerPopups({required bool value});

  /// Whether bookmarked ayahs are highlighted on the page. Defaults to on.
  bool getHighlightBookmarks();

  Future<void> setHighlightBookmarks({required bool value});

  /// Whether the device's volume keys turn pages instead of changing media
  /// volume. Defaults to off — the physical buttons keep doing what every
  /// other app has them do until the reader is told otherwise.
  bool getVolumeKeyNavigation();

  Future<void> setVolumeKeyNavigation({required bool value});

  /// The Khatma unit the reader moves through the Mushaf by. Defaults to
  /// [ScrollingMode.juz].
  ScrollingMode getScrollingMode();

  Future<void> setScrollingMode(ScrollingMode mode);

  /// Auto Scroll's pace, as a multiplier of its baseline speed — independent
  /// of recitation's own speed. Defaults to 1.0, Auto Scroll's original,
  /// unadjusted pace.
  double getAutoScrollSpeed();

  Future<void> setAutoScrollSpeed(double multiplier);

  /// Whether the reader is reminded, once a day, that they haven't read their
  /// Khatma yet — independent of [getScrollingMode]/[setScrollingMode]
  /// itself. Defaults to off. See `KhatmaReminderService`.
  bool getKhatmaNotify();

  Future<void> setKhatmaNotify({required bool value});

  /// The reminder's time of day, as minutes since midnight (0..1439).
  /// Defaults to 1200 (8:00 PM).
  int getKhatmaNotifyMinutes();

  Future<void> setKhatmaNotifyMinutes(int minutes);
}
