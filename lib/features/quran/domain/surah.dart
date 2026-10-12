/// Labelled in the interface language by `RevelationTypeText`
/// (quran_labels.dart).
enum RevelationType { meccan, medinan }

/// A single Surah (chapter) of the Quran.
class Surah {
  final int number;

  /// Arabic name, e.g. الفاتحة
  final String arabicName;

  /// Latin transliteration of the Arabic name, e.g. "Al-Faatiha".
  ///
  /// Note: in the source database this lives in the misleadingly named
  /// `name_translation` column.
  final String transliteration;

  /// English meaning of the name, e.g. "The Opening".
  ///
  /// Stored in the source database's `name_en` column.
  final String meaning;

  final int ayahCount;
  final RevelationType revelationType;

  /// First Mushaf page on which this Surah begins.
  final int startPage;

  const Surah({
    required this.number,
    required this.arabicName,
    required this.transliteration,
    required this.meaning,
    required this.ayahCount,
    required this.revelationType,
    required this.startPage,
  });

  // The "Surah …" display title is UI text: see `SurahText.displayTitle`
  // in quran_labels.dart.
}
