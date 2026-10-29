/// The unit of the Mushaf a reading session moves by — what the reader's
/// position snaps to when this setting changes.
///
/// These are the Khatma (completion) modes offered under Settings' "Khatma
/// (Scrolling)" section. [continuous] reads straight through the Mushaf with
/// no unit to stop at; the rest are units, [juz] the default. The app already carries metadata for [jalad] and
/// [juz] (see `ReadingSegments`, which turns a mode into the actual page
/// boundaries); [thuluth], [sedexJuz], [labaJuz] and [xisbi] are all derived
/// from the Juz'/Maqra' tables:
///
///  * [continuous] — non-stop: no boundary holds a swipe or stops Auto
///    Scroll, so reading runs on from one Juz' or Hizb into the next.
///  * [thuluth]  — the Quran split into three equal parts, ten Juz' each.
///  * [jalad]    — the seven bound volumes, named for the days of the week.
///  * [sedexJuz] — ten groups of three Juz' each.
///  * [labaJuz]  — fifteen groups of two Juz' each.
///  * [juz]      — the thirty Juz'.
///  * [xisbi]    — the sixty Hizb, two to a Juz' (Somali: Xisbi).
enum ScrollingMode {
  continuous,
  thuluth,
  jalad,
  sedexJuz,
  labaJuz,
  juz,
  xisbi;

  // Names, descriptions and the "Next …" label are UI text, in the interface
  // language: see `ScrollingModeText` in settings_labels.dart.

  /// Whether the reader snaps to this unit's boundaries at all. Every Khatma
  /// unit does; [continuous] is the one free-scroll mode, with no boundary
  /// and so no "Next …" offer.
  bool get snapsToBoundaries => this != continuous;

  /// When the daily reminder fires for a reader on this Wird, as minutes
  /// since midnight: ahead of 6:00 PM by about as long as the day's portion
  /// takes to read, so it can be finished by then. A Thuluth — a third of
  /// the Quran a day — is a whole day's reading, so it is reminded at 6:00 AM.
  int get reminderMinutes => switch (this) {
    // No set portion a day; reminded like a Juz' a day, the default.
    continuous => 17 * 60 + 30, // 5:30 PM
    thuluth => 6 * 60, // 6:00 AM
    jalad => 16 * 60, // 4:00 PM — two hours before 6:00 PM.
    sedexJuz => 16 * 60 + 30, // 4:30 PM — an hour and a half before.
    labaJuz => 17 * 60, // 5:00 PM — an hour before.
    juz => 17 * 60 + 30, // 5:30 PM — half an hour before.
    xisbi => 17 * 60 + 45, // 5:45 PM — a quarter of an hour before.
  };
}
