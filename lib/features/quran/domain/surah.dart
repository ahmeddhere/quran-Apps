enum RevelationType {
  meccan,
  medinan;

  /// Label as used in the Mushaf.
  String get label => switch (this) {
    RevelationType.meccan => 'Makki',
    RevelationType.medinan => 'Madani',
  };
}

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

  /// Display title used in lists, e.g. "Surah Al-Faatiha".
  String get displayTitle => 'Surah $transliteration';
}
