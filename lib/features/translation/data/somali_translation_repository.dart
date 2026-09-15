import '../domain/translated_ayah.dart';
import '../domain/translation_edition.dart';
import '../domain/translation_repository.dart';
import 'bundled_somali_translation.dart';

/// Wraps the QuranEnc-backed [TranslationRepository] and makes Somali a
/// first-class, always-offline edition.
///
/// - [listEditions] drops whatever Somali edition QuranEnc advertises and
///   substitutes the bundled Mahmud Muhammad Abduh translation, so the picker
///   only ever shows one Somali choice and it is the same one everywhere. If the
///   edition list cannot be loaded at all, the bundled Somali edition is still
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
    BundledSomaliTranslation? somali,
  }) {
    _inner = inner;
    _somali = somali ?? BundledSomaliTranslation();
  }

  @override
  Future<List<TranslationEdition>> listEditions() async {
    try {
      final editions = await _inner.listEditions();
      return [
        for (final edition in editions)
          if (edition.languageIso.trim().toLowerCase() != 'so') edition,
        BundledSomaliTranslation.edition,
      ];
    } on TranslationUnavailable {
      return const [BundledSomaliTranslation.edition];
    }
  }

  @override
  Future<List<TranslatedAyah>> getSurah(String editionKey, int surah) {
    if (editionKey == BundledSomaliTranslation.editionKey) {
      return _somali.getSurah(surah);
    }
    return _inner.getSurah(editionKey, surah);
  }
}
