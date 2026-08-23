/// A single Maqra' — one of the eight reading portions a Juz' is divided into,
/// 240 across the Mushaf.
///
/// Where a Juz' is a thirtieth of the Quran and a `Jalad` is a bound volume of
/// it, a Maqra' is the portion actually read in one sitting. It is the unit
/// that carries both: [juzNumber] says which thirtieth it belongs to,
/// [jaladNumber] which volume it is printed in.
class Maqra {
  /// Position in the Mushaf, 1..240. Its place within its own Juz' is its
  /// index in [QuranMetadataRepository.getMaqraForJuz], not this number.
  final int number;

  final int juzNumber;

  /// The volume this Maqra' *opens* in.
  ///
  /// A volume boundary can fall inside a Maqra' — Maqra' 35 runs pages 87–89
  /// while Jalad Sabti opens on page 88 — so a Maqra' is filed under the
  /// volume the reader reaches for to begin it.
  final int jaladNumber;

  final int startPage;
  final int endPage;

  /// The verse this Maqra' opens with.
  final int startSurahId;
  final int startAyahNumber;

  const Maqra({
    required this.number,
    required this.juzNumber,
    required this.jaladNumber,
    required this.startPage,
    required this.endPage,
    required this.startSurahId,
    required this.startAyahNumber,
  });

  /// True when [page] falls inside this Maqra'.
  bool containsPage(int page) => page >= startPage && page <= endPage;
}
