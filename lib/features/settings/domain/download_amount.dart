/// How much Quran content to keep downloaded ahead of playback, for a
/// reciter whose audio isn't gapless.
enum DownloadAmount {
  page,
  surahs,
  juz,
  // Labels are UI text: see `DownloadAmountText` in settings_labels.dart.
}
