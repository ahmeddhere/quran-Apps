/// Helpers for matching Arabic text typed without full vocalisation.
class ArabicText {
  ArabicText._();

  /// Harakat, Quranic annotation marks and tatweel — all ignorable for search.
  static final RegExp _diacritics = RegExp('[ً-ٰٟۖ-ۭـ]');

  static final RegExp _alef = RegExp('[آأإٱ]');
  static final RegExp _whitespace = RegExp(r'\s+');

  /// Strips diacritics and folds letter variants so a query typed plainly
  /// ("الرحمن") matches the vocalised Mushaf text ("ٱلرَّحْمَٰنِ").
  static String normalize(String input) {
    return input
        .replaceAll(_diacritics, '')
        .replaceAll(_alef, 'ا') // آ أ إ ٱ -> ا
        .replaceAll('ى', 'ي') // ى -> ي
        .replaceAll('ة', 'ه') // ة -> ه
        .replaceAll('ؤ', 'و') // ؤ -> و
        .replaceAll('ئ', 'ي') // ئ -> ي
        .replaceAll(_whitespace, ' ')
        .trim()
        .toLowerCase();
  }
}
