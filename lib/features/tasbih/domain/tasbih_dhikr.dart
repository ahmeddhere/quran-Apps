/// A single dhikr phrase the counter can be set to — a built-in preset
/// (SubhanAllah, Alhamdulillah, ...) or one the reader typed in themselves.
class TasbihDhikr {
  final String id;
  final String arabicText;
  final String transliteration;
  final String translation;
  final int defaultTarget;
  final bool isCustom;

  const TasbihDhikr({
    required this.id,
    required this.arabicText,
    required this.transliteration,
    required this.translation,
    required this.defaultTarget,
    this.isCustom = false,
  });

  Map<String, Object?> toJson() => {
    'id': id,
    'arabicText': arabicText,
    'transliteration': transliteration,
    'translation': translation,
    'defaultTarget': defaultTarget,
  };

  factory TasbihDhikr.fromJson(Map<String, Object?> json) => TasbihDhikr(
    id: json['id'] as String,
    arabicText: json['arabicText'] as String? ?? '',
    transliteration: json['transliteration'] as String,
    translation: json['translation'] as String? ?? '',
    defaultTarget: (json['defaultTarget'] as num?)?.toInt() ?? 33,
    isCustom: true,
  );
}

/// The dhikr every reader sees before adding any of their own — the standard
/// post-prayer set plus a few of the most commonly recited phrases.
class TasbihPresets {
  const TasbihPresets._();

  static const List<TasbihDhikr> all = [
    TasbihDhikr(
      id: 'subhanallah',
      arabicText: 'سُبْحَانَ اللَّهِ',
      transliteration: 'SubhanAllah',
      translation: 'Glory be to Allah',
      defaultTarget: 33,
    ),
    TasbihDhikr(
      id: 'alhamdulillah',
      arabicText: 'الْحَمْدُ لِلَّهِ',
      transliteration: 'Alhamdulillah',
      translation: 'All praise is due to Allah',
      defaultTarget: 33,
    ),
    TasbihDhikr(
      id: 'allahu_akbar',
      arabicText: 'اللَّهُ أَكْبَرُ',
      transliteration: 'Allahu Akbar',
      translation: 'Allah is the Greatest',
      defaultTarget: 34,
    ),
    TasbihDhikr(
      id: 'la_ilaha_illallah',
      arabicText: 'لَا إِلَهَ إِلَّا اللَّهُ',
      transliteration: 'La ilaha illallah',
      translation: 'There is no god but Allah',
      defaultTarget: 100,
    ),
    TasbihDhikr(
      id: 'astaghfirullah',
      arabicText: 'أَسْتَغْفِرُ اللَّهَ',
      transliteration: 'Astaghfirullah',
      translation: 'I seek forgiveness from Allah',
      defaultTarget: 100,
    ),
    TasbihDhikr(
      id: 'la_hawla',
      arabicText: 'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ',
      transliteration: 'La hawla wala quwwata illa billah',
      translation: 'There is no power nor strength except with Allah',
      defaultTarget: 100,
    ),
    TasbihDhikr(
      id: 'salawat',
      arabicText: 'اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ',
      transliteration: 'Salawat',
      translation: 'O Allah, send blessings upon Muhammad',
      defaultTarget: 100,
    ),
  ];
}
