/// A single Hizb (Xisbi) — one of the 60 halves of a Juz'.
class Hizb {
  /// Position in the Mushaf, 1..60.
  final int number;

  /// The Juz' this Hizb belongs to, 1..30.
  final int juzNumber;

  final int startPage;
  final int endPage;

  /// The verse this Hizb opens with.
  final int startSurahId;
  final int startAyahNumber;

  const Hizb({
    required this.number,
    required this.juzNumber,
    required this.startPage,
    required this.endPage,
    required this.startSurahId,
    required this.startAyahNumber,
  });
}
