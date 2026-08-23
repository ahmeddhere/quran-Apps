import '../domain/translation_edition.dart';

/// The translations offered in translation settings.
///
/// A fixed list of well-known editions rather than a fetched one: choosing a
/// translation here only records a preference (see `TranslationProvider`) —
/// no translation text is downloaded or displayed yet.
abstract final class TranslationCatalog {
  static const List<TranslationEdition> editions = [
    TranslationEdition(
      key: 'en.sahih',
      name: 'Sahih International',
      language: 'English',
    ),
    TranslationEdition(
      key: 'en.pickthall',
      name: 'Pickthall',
      language: 'English',
    ),
    TranslationEdition(
      key: 'en.yusufali',
      name: 'Abdullah Yusuf Ali',
      language: 'English',
    ),
    TranslationEdition(
      key: 'en.hilali',
      name: 'Hilali & Khan',
      language: 'English',
    ),
    TranslationEdition(key: 'ur.jalandhry', name: 'Jalandhry', language: 'Urdu'),
    TranslationEdition(
      key: 'fr.hamidullah',
      name: 'Muhammad Hamidullah',
      language: 'French',
    ),
    TranslationEdition(
      key: 'es.cortes',
      name: 'Julio Cortes',
      language: 'Spanish',
    ),
    TranslationEdition(
      key: 'id.indonesian',
      name: 'Kementerian Agama',
      language: 'Indonesian',
    ),
    TranslationEdition(key: 'tr.diyanet', name: 'Diyanet İşleri', language: 'Turkish'),
  ];
}
