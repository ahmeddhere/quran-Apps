/// The unit of the Mushaf a reading session moves by — what the reader's
/// position snaps to when this setting changes.
///
/// The units are the ones the Mushaf itself is divided in, and the app already
/// carries metadata for all but one of them (see `ReadingSegments`, which
/// turns a mode into the actual page boundaries):
///
///  * [jalad]  — the seven bound volumes, named for the days of the week.
///  * [juz]    — the thirty Juz'.
///  * [hizb]   — the sixty Hizb, two to a Juz'.
///  * [maqra]  — the 240 reading portions, eight to a Juz'.
///  * [surah]  — the 114 Surahs.
///  * [continuous] — no unit at all: free scroll across the whole Mushaf.
///
/// Note on [jalad]: in this Mushaf a Jalad is a *bound volume* (1..7, see
/// `Jalad`), not a quarter of a Hizb — the quarter-of-a-Hizb portion is what
/// this app calls a [maqra] (240 of them, four to a Hizb).
enum ScrollingMode {
  jalad,
  juz,
  hizb,
  maqra,
  surah,
  continuous;

  /// Name shown in the picker.
  String get label => switch (this) {
    ScrollingMode.jalad => 'Jalad',
    ScrollingMode.juz => "Juz'",
    ScrollingMode.hizb => 'Hizb',
    ScrollingMode.maqra => "Maqra'",
    ScrollingMode.surah => 'Surah',
    ScrollingMode.continuous => 'Continuous',
  };

  /// What the unit is, for the picker row's second line.
  String get description => switch (this) {
    ScrollingMode.jalad => 'Seven bound volumes, one for each day of the week',
    ScrollingMode.juz => 'Thirty equal parts of the Quran',
    ScrollingMode.hizb => "Sixty parts, two to a Juz'",
    ScrollingMode.maqra => "Reading portions, eight to a Juz'",
    ScrollingMode.surah => 'Chapter boundaries',
    ScrollingMode.continuous => 'Free scroll, with no segment breaks',
  };

  /// The button that carries the reader out of the unit Auto Scroll has just
  /// finished and into the next one — see `QuranReaderScreen`. Never shown for
  /// [continuous], which has no next unit to reach.
  String get nextLabel => 'Next $label';

  /// Whether the reader snaps to this unit's boundaries at all.
  ///
  /// False only for [continuous], which is the absence of a unit rather than
  /// one more of them — the whole Mushaf is a single stretch.
  bool get snapsToBoundaries => this != ScrollingMode.continuous;
}
