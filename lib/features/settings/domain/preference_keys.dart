/// Every `SharedPreferences` key `AppSettings` reads or writes.
///
/// Centralized so a key string is never typed twice — a typo in one spot and
/// not the other is how a setting silently stops persisting.
class PreferenceKeys {
  const PreferenceKeys._();

  static const String streamingEnabled = 'audio_streaming_enabled';
  static const String downloadAmount = 'audio_download_amount';
  static const String lastReciterKey = 'audio_last_reciter_key';
  static const String lastTafsirReciterId = 'tafsir_last_reciter_id';
  static const String tafsirLineup = 'tafsir_lineup';

  /// The Hadith player's speed and per-hadith repeat count, kept so the
  /// next session plays as the last one was left — see
  /// `HadithAudioController`.
  static const String hadithAudioSpeed = 'hadith_audio_speed';
  static const String hadithAudioRepeat = 'hadith_audio_repeat';

  /// Subac (alternating recitation) defaults, set from the Settings screen
  /// and read when the Subac icon starts a session. Stored as
  /// `SubacRangeMode.name`, `SubacStartFrom.name` for the start position and
  /// a bool for the first reader.
  static const String subacRangeMode = 'subac_range_mode';
  static const String subacStartFrom = 'subac_start_from';
  static const String subacReciterStarts = 'subac_reciter_starts';

  static const String pageType = 'reading_page_type';
  static const String showPageInfo = 'reading_show_page_info';
  static const String displayMarkerPopups = 'reading_display_marker_popups';
  static const String highlightBookmarks = 'reading_highlight_bookmarks';
  static const String volumeKeyNavigation = 'reading_volume_key_navigation';

  /// The unit the reader moves through the Mushaf by — stored as
  /// `ScrollingMode.name`. See `ReadingSegments` for where each unit's page
  /// boundaries come from.
  static const String scrollingMode = 'reading_scrolling_mode';

  /// Auto Scroll's pace, as a multiplier (0.5, 1.0, 1.5, …) — independent of
  /// recitation's own speed. See `QuranReaderScreen`'s `_AutoScrollSpeed`.
  static const String autoScrollSpeed = 'reading_auto_scroll_speed';

  /// Whether the reader is reminded, once a day, that they haven't read their
  /// Khatma yet — independent of [scrollingMode] itself. Defaults to on.
  // Not the old 'reading_khatma_notify': that one held an "off" saved back
  // when Notify defaulted to off, which would keep overriding the new default.
  static const String khatmaNotify = 'reading_khatma_notify_v2';

  /// The reminder's time of day, stored as minutes since midnight (0..1439).
  /// See `KhatmaReminderService`.
  static const String khatmaNotifyMinutes = 'reading_khatma_notify_minutes';

  /// Set once the first-launch permission step has been shown and answered
  /// (granted or not), so it is never asked again. See `OnboardingController`.
  static const String permissionsOnboarded = 'onboarding_permissions_done';
}
