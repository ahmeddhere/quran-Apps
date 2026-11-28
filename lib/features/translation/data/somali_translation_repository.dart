import '../domain/translated_ayah.dart';
import '../domain/translation_edition.dart';
import '../domain/translation_repository.dart';
import 'arabic_tafsir_editions.dart';
import 'bundled_somali_translation.dart';

/// Wraps the QuranEnc-backed [TranslationRepository] and makes Somali a
/// first-class, always-offline edition.
///
/// - [listEditions] drops whatever Somali edition QuranEnc advertises and
///   substitutes the bundled Mahmud Muhammad Abduh translation, placed first
///   in the list so Somali always tops the language picker. If the edition
///   list cannot be loaded at all, the bundled Somali edition is still
///   returned on its own — it needs no network.
/// - [getSurah] serves the Somali edition from the bundled asset and delegates
///   every other edition to QuranEnc.
class SomaliTranslationRepository implements TranslationRepository {
  // Assigned in the constructor body: the fields are private and the parameters
  // share their names, which an initializing formal cannot express — same
  // reasoning as `TranslationRepositoryImpl`.
  late final TranslationRepository _inner;
  late final BundledSomaliTranslation _somali;

  SomaliTranslationRepository({
    required TranslationRepository inner,
    required BundledSomaliTranslation somali,
  }) {
    _inner = inner;
    _somali = somali;
  }

  @override
  Future<List<TranslationEdition>> listEditions() async {
    try {
      final editions = await _inner.listEditions();
      return [
        BundledSomaliTranslation.edition,
        for (final edition in editions)
          if (edition.languageIso.trim().toLowerCase() != 'so') edition,
        ...ArabicTafsirEditions.all,
      ];
    } on TranslationUnavailable {
      return const [
        BundledSomaliTranslation.edition,
        ...ArabicTafsirEditions.all,
      ];
    }
  }

  @override
  Future<List<TranslatedAyah>> getSurah(String editionKey, int surah) {
    if (editionKey == BundledSomaliTranslation.editionKey) {
      return _somali.getSurah(surah);
    }
    return _inner.getSurah(editionKey, surah);
  }

  // The bundled Somali edition ships all 114 surahs from a fresh install, so
  // it is always reported as fully downloaded and never needs [downloadEdition].
  @override
  Future<Map<String, int>> cachedSuraCounts() async {
    final counts = await _inner.cachedSuraCounts();
    return {
      ...counts,
      BundledSomaliTranslation.editionKey: kTranslationSurahCount,
    };
  }

  @override
  Future<void> downloadEdition(
    String editionKey, {
    void Function(int done, int total)? onProgress,
  }) {
    if (editionKey == BundledSomaliTranslation.editionKey) {
      onProgress?.call(kTranslationSurahCount, kTranslationSurahCount);
      return Future<void>.value();
    }
    return _inner.downloadEdition(editionKey, onProgress: onProgress);
  }
}
