import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/translation/domain/translation_edition.dart';
import 'package:quran_app/features/translation/domain/translation_edition_order.dart';

TranslationEdition _e(String key, String iso, String language) =>
    TranslationEdition(
      key: key,
      name: key,
      language: language,
      languageIso: iso,
      direction: 'ltr',
    );

void main() {
  test('Somali first, Arabic second, others after, each group stable', () {
    final input = [
      _e('english_saheeh', 'en', 'English'),
      _e('qcom:91', 'ar', 'Arabic'),
      _e('urdu_junagarhi', 'ur', 'Urdu'),
      _e('somali_abduh', 'so', 'Somali'),
      _e('arabic_mokhtasar', 'ar', 'Arabic'),
      _e('english_hilali', 'en', 'English'),
    ];

    final ordered = orderEditionsByLanguagePriority(input);

    expect(ordered.map((e) => e.key), [
      'somali_abduh',
      'qcom:91',
      'arabic_mokhtasar',
      'english_saheeh',
      'urdu_junagarhi',
      'english_hilali',
    ]);
    expect(ordered.toSet(), input.toSet());
    expect(ordered.length, input.length);
  });

  test('falls back to the language name when the ISO code is missing', () {
    final ordered = orderEditionsByLanguagePriority([
      _e('x', '', 'English'),
      _e('y', '', 'Arabic'),
      _e('z', '', 'Somali'),
    ]);
    expect(ordered.map((e) => e.key), ['z', 'y', 'x']);
  });
}
