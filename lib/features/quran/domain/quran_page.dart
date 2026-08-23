/// A single Mushaf page as stored in the database.
class QuranPage {
  /// 1-based page number. Also the canonical ordering key.
  final int pageNumber;

  /// Surah this page begins with.
  final int startSurahId;

  /// Ayah number (within [startSurahId]) this page begins with.
  final int startAyahNumber;

  /// Juz' this page belongs to.
  final int juzNumber;

  const QuranPage({
    required this.pageNumber,
    required this.startSurahId,
    required this.startAyahNumber,
    required this.juzNumber,
  });
}
