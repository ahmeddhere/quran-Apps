/// Every `SharedPreferences` key `AppSettings` reads or writes.
///
/// Centralized so a key string is never typed twice — a typo in one spot and
/// not the other is how a setting silently stops persisting.
class PreferenceKeys {
  const PreferenceKeys._();

  static const String streamingEnabled = 'audio_streaming_enabled';
  static const String downloadAmount = 'audio_download_amount';
  static const String lastReciterKey = 'audio_last_reciter_key';

  /// Subac (alternating recitation) defaults, set from the Settings screen
  /// and read when the Subac icon starts a session. Stored as
  /// `SubacRangeMode.name`, `SubacStartFrom.name` for the start position, a
  /// bool for the first reader, and `SubacReviewMode.name` for the
  /// after-your-turn review window.
  static const String subacRangeMode = 'subac_range_mode';
  static const String subacStartFrom = 'subac_start_from';
  static const String subacReciterStarts = 'subac_reciter_starts';
  static const String subacReviewMode = 'subac_review_mode';

  /// The `asset_version` for which every one of the 604 Mushaf pages has been
  /// downloaded and cached on this device. When it matches the server's
  /// current version the initial-download screen is skipped; a version change
  /// (new fonts / layout) means the pages must be pulled again. See
  /// `MushafDownloadController`.
  static const String mushafDownloadedVersion = 'mushaf_downloaded_version';

  static const String pageType = 'reading_page_type';
  static const String showPageInfo = 'reading_show_page_info';
  static const String displayMarkerPopups = 'reading_display_marker_popups';
  static const String highlightBookmarks = 'reading_highlight_bookmarks';
  static const String volumeKeyNavigation = 'reading_volume_key_navigation';

  /// The unit the reader moves through the Mushaf by — stored as
  /// `ScrollingMode.name`. See `ReadingSegments` for where each unit's page
  /// boundaries come from.
  static const String scrollingMode = 'reading_scrolling_mode';
}
