/// The unit of the Mushaf a reading session moves by — what the reader's
/// position snaps to when this setting changes.
///
/// These are the Khatma (completion) units offered under Settings' "Khatma
/// (Scrolling)" section. The app already carries metadata for [jalad] and
/// [juz] (see `ReadingSegments`, which turns a mode into the actual page
/// boundaries); [thuluth], [sedexJuz], [labaJuz] and [xisbi] are all derived
/// from the Juz'/Maqra' tables:
///
///  * [thuluth]  — the Quran split into three equal parts, ten Juz' each.
///  * [jalad]    — the seven bound volumes, named for the days of the week.
///  * [sedexJuz] — ten groups of three Juz' each.
///  * [labaJuz]  — fifteen groups of two Juz' each.
///  * [juz]      — the thirty Juz'.
///  * [xisbi]    — the sixty Hizb, two to a Juz' (Somali: Xisbi).
enum ScrollingMode {
  thuluth,
  jalad,
  sedexJuz,
  labaJuz,
  juz,
  xisbi;

  // Names, descriptions and the "Next …" label are UI text, in the interface
  // language: see `ScrollingModeText` in settings_labels.dart.

  /// Whether the reader snaps to this unit's boundaries at all. Every Khatma
  /// unit does — there is no free-scroll mode among them.
  bool get snapsToBoundaries => true;
}
