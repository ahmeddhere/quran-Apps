/// The printed Mushaf the reader's pages come from.
///
/// [classic] is the set every install downloads on first run, line by line;
/// [madani] is the Madani 1441 print, one image per page, downloaded only
/// when the reader picks it (see `MushafEditionDownloader`). Stored by name;
/// a value from before these existed ("standard") reads as [classic].
enum MushafPageType {
  classic,
  madani,
  // Labels are UI text: see `MushafPageTypeText` in settings_labels.dart.
}
