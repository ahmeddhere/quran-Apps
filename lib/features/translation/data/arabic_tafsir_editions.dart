import '../domain/translation_edition.dart';

/// Arabic explanations of the Quran's meaning, served by alquran.cloud.
///
/// QuranEnc publishes no Arabic edition, so these are added beside its list.
/// Each [TranslationEdition.key] is `alq:` plus the alquran.cloud identifier;
/// `QuranEncApi.getSurah` routes any such key to alquran.cloud.
class ArabicTafsirEditions {
  const ArabicTafsirEditions._();

  static const String keyPrefix = 'alq:';

  /// Prefix for tafsirs served by quran.com's v4 API (`tafsirs/{id}`).
  static const String quranComPrefix = 'qcom:';

  static bool isArabicKey(String key) => key.startsWith(keyPrefix);

  static bool isQuranComKey(String key) => key.startsWith(quranComPrefix);

  static String identifierOf(String key) => key.substring(keyPrefix.length);

  static String quranComIdOf(String key) =>
      key.substring(quranComPrefix.length);

  static const List<TranslationEdition> all = [
    TranslationEdition(
      key: 'qcom:91',
      name: "Arabic Al-Sa'di Tafseer",
      subtitle: 'تفسير السعدي',
      language: 'Arabic',
      languageIso: 'ar',
      direction: 'rtl',
    ),
    TranslationEdition(
      key: 'qcom:14',
      name: 'Arabic Ibn Kathir Tafseer',
      subtitle: 'تفسير ابن كثير',
      language: 'Arabic',
      languageIso: 'ar',
      direction: 'rtl',
    ),
    TranslationEdition(
      key: 'qcom:15',
      name: 'Arabic Al-Tabari Tafseer',
      subtitle: 'تفسير الطبري',
      language: 'Arabic',
      languageIso: 'ar',
      direction: 'rtl',
    ),
    // quran.com's second Al-Sa'di (id 170) is the Russian rendering.
    TranslationEdition(
      key: 'qcom:170',
      name: "Russian Al-Sa'di Tafseer",
      subtitle: 'Аль-Саади',
      language: 'Russian',
      languageIso: 'ru',
      direction: 'ltr',
    ),
    TranslationEdition(
      key: 'alq:ar.muyassar',
      name: 'Arabic Muyassar Tafseer',
      subtitle: 'التفسير الميسر',
      language: 'Arabic',
      languageIso: 'ar',
      direction: 'rtl',
    ),
    TranslationEdition(
      key: 'alq:ar.jalalayn',
      name: 'Arabic Jalalayn Tafseer',
      subtitle: 'تفسير الجلالين',
      language: 'Arabic',
      languageIso: 'ar',
      direction: 'rtl',
    ),
    TranslationEdition(
      key: 'alq:ar.waseet',
      name: 'Arabic Waseet Tafseer',
      subtitle: 'التفسير الوسيط',
      language: 'Arabic',
      languageIso: 'ar',
      direction: 'rtl',
    ),
    TranslationEdition(
      key: 'alq:ar.qurtubi',
      name: 'Arabic Qurtubi Tafseer',
      subtitle: 'تفسير القرطبي',
      language: 'Arabic',
      languageIso: 'ar',
      direction: 'rtl',
    ),
    TranslationEdition(
      key: 'alq:ar.baghawi',
      name: 'Arabic Baghawy Tafseer',
      subtitle: 'تفسير البغوي',
      language: 'Arabic',
      languageIso: 'ar',
      direction: 'rtl',
    ),
    TranslationEdition(
      key: 'alq:ar.miqbas',
      name: 'Arabic Tanwir al-Miqbas Tafseer',
      subtitle: 'تنوير المقباس من تفسير ابن عباس',
      language: 'Arabic',
      languageIso: 'ar',
      direction: 'rtl',
    ),
  ];
}
