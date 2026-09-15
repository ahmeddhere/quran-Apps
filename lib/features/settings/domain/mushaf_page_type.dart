/// The reading page layout the Mushaf is shown in.
///
/// Marked experimental in the UI: [standard] is the only layout the
/// `quran-image` server renders today (a single Madani/QCF glyph set), so this
/// exists to give the setting a stable place to persist a choice for whenever
/// a second layout is added, not because there is one to switch to yet.
enum MushafPageType {
  standard;

  /// Label shown in the page-type picker.
  String get label => switch (this) {
    MushafPageType.standard => 'Standard',
  };
}
