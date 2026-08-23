/// A single Juz' (Para) — one of the 30 equal parts of the Quran.
///
/// A Juz' is subdivided into eight `Maqra`, and cuts across the seven `Jalad`
/// the Mushaf is bound in. See `QuranMetadataRepository.getMaqraForJuz`.
class Juz {
  final int number;

  /// First Mushaf page on which this Juz' begins.
  final int startPage;

  /// Last Mushaf page this Juz' runs to.
  ///
  /// Precomputed with the database rather than derived from the next Juz' at
  /// the call site: a division ends where the next one opens, and whether the
  /// two share that page depends on where on it the boundary verse falls.
  final int endPage;

  /// The verse this Juz' opens with — Surah 2 ayah 142 for Juz' 2.
  final int startSurahId;
  final int startAyahNumber;

  const Juz({
    required this.number,
    required this.startPage,
    required this.endPage,
    required this.startSurahId,
    required this.startAyahNumber,
  });
}
