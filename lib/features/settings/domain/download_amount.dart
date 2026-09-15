/// How much Quran content to keep downloaded ahead of playback, for a
/// reciter whose audio isn't gapless.
enum DownloadAmount {
  page,
  surahs,
  juz;

  /// Label shown in the download-amount picker.
  String get label => switch (this) {
    DownloadAmount.page => 'Page',
    DownloadAmount.surahs => 'Surahs',
    DownloadAmount.juz => "Juz'",
  };
}
