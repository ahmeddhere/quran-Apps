import 'package:quran_app/features/translation/domain/translated_ayah.dart';
import 'package:quran_app/features/translation/domain/translation_edition.dart';
import 'package:quran_app/features/translation/domain/translation_repository.dart';

/// [TranslationRepository] backed by fixed, caller-supplied data.
///
/// [offline] flips every call to throw [TranslationUnavailable], for exercising
/// the graceful degrade paths. [surahs] maps a surah number to its verses;
/// an absent surah with [offline] false yields a single placeholder verse.
class FakeTranslationRepository implements TranslationRepository {
  final List<TranslationEdition> editions;
  final Map<int, List<TranslatedAyah>> surahs;
  bool offline;

  FakeTranslationRepository({
    this.editions = const [
      TranslationEdition(
        key: 'english_saheeh',
        name: 'English - Saheeh International',
        language: 'English',
        languageIso: 'en',
        direction: 'ltr',
      ),
      TranslationEdition(
        key: 'urdu_junagarhi',
        name: 'Urdu - Junagarhi',
        language: 'Urdu',
        languageIso: 'ur',
        direction: 'rtl',
      ),
    ],
    this.surahs = const {},
    this.offline = false,
  });

  @override
  Future<List<TranslationEdition>> listEditions() async {
    if (offline) {
      throw const TranslationUnavailable('offline');
    }
    return editions;
  }

  @override
  Future<List<TranslatedAyah>> getSurah(String editionKey, int surah) async {
    if (offline) {
      throw const TranslationUnavailable('offline');
    }
    return surahs[surah] ??
        [
          TranslatedAyah(
            surah: surah,
            ayah: 1,
            translation: 'Translation of $surah:1 ($editionKey)',
          ),
        ];
  }

  @override
  Future<Map<String, int>> cachedSuraCounts() async => const {};

  @override
  Future<void> downloadEdition(
    String editionKey, {
    void Function(int done, int total)? onProgress,
  }) async {
    if (offline) {
      throw const TranslationUnavailable('offline');
    }
    for (var surah = 1; surah <= kTranslationSurahCount; surah++) {
      onProgress?.call(surah, kTranslationSurahCount);
    }
  }
}
