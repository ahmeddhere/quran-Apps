import 'translation_edition.dart';

/// Orders [editions] for the translation pickers: every Somali edition first,
/// then every Arabic one, then all other languages.
///
/// The sort is stable — inside each group the editions keep the order they
/// came in — and nothing is added, dropped or changed.
List<TranslationEdition> orderEditionsByLanguagePriority(
  List<TranslationEdition> editions,
) {
  final somali = <TranslationEdition>[];
  final arabic = <TranslationEdition>[];
  final others = <TranslationEdition>[];
  for (final edition in editions) {
    switch (_priorityOf(edition)) {
      case 0:
        somali.add(edition);
      case 1:
        arabic.add(edition);
      default:
        others.add(edition);
    }
  }
  return [...somali, ...arabic, ...others];
}

int _priorityOf(TranslationEdition edition) {
  final iso = edition.languageIso.trim().toLowerCase();
  final language = edition.language.trim().toLowerCase();
  if (iso == 'so' || iso == 'som' || language == 'somali') return 0;
  if (iso == 'ar' || iso == 'ara' || language == 'arabic') return 1;
  return 2;
}
