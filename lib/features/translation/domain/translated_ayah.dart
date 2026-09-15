/// One verse's translated text, as returned by the QuranEnc API.
///
/// The Arabic is deliberately *not* here — Translation Mode reads that from the
/// bundled Quran database (see `QuranMetadataRepository.getSurahAyahs`) so a
/// verse still renders its Arabic with no network and nothing cached. Only the
/// [translation] and [footnotes] come from QuranEnc.
class TranslatedAyah {
  final int surah;
  final int ayah;
  final String translation;

  /// Translator's footnotes for this verse, or null when there are none.
  /// QuranEnc returns an empty string in that case; the repository normalises
  /// it to null.
  final String? footnotes;

  const TranslatedAyah({
    required this.surah,
    required this.ayah,
    required this.translation,
    this.footnotes,
  });

  Map<String, Object?> toJson() => {
    'surah': surah,
    'ayah': ayah,
    'translation': translation,
    if (footnotes != null) 'footnotes': footnotes,
  };

  factory TranslatedAyah.fromJson(Map<String, Object?> json) => TranslatedAyah(
    surah: (json['surah']! as num).toInt(),
    ayah: (json['ayah']! as num).toInt(),
    translation: json['translation']! as String,
    footnotes: json['footnotes'] as String?,
  );
}
