import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/settings/data/settings_repository_impl.dart';
import 'package:quran_app/features/translation/domain/reader_content_mode.dart';
import 'package:quran_app/features/translation/domain/translated_ayah.dart';
import 'package:quran_app/features/translation/presentation/translation_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_translation_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  TranslationProvider build(FakeTranslationRepository repo) =>
      TranslationProvider(SettingsRepositoryImpl(prefs), repository: repo);

  test('loadEditions populates the list and picks a default edition', () async {
    final provider = build(FakeTranslationRepository());
    await provider.loadEditions();
    expect(provider.editions, isNotNull);
    expect(provider.selectedEditionKey, 'english_saheeh');
  });

  test('setMode persists', () async {
    final provider = build(FakeTranslationRepository());
    await provider.setMode(ReaderContentMode.translation);
    expect(
      await SettingsRepositoryImpl(prefs).getReaderMode(),
      ReaderContentMode.translation,
    );
  });

  test('ensureSuraLoaded loads once and dedupes', () async {
    final repo = FakeTranslationRepository(
      surahs: {
        1: const [TranslatedAyah(surah: 1, ayah: 1, translation: 'x')],
      },
    );
    final provider = build(repo);
    await provider.loadEditions();

    await Future.wait([
      provider.ensureSuraLoaded(1),
      provider.ensureSuraLoaded(1),
    ]);
    expect(provider.suraTranslations(1), hasLength(1));
  });

  test('selecting a different edition clears loaded surahs', () async {
    final provider = build(FakeTranslationRepository());
    await provider.loadEditions();
    await provider.ensureSuraLoaded(1);
    expect(provider.suraTranslations(1), isNotNull);

    await provider.selectEdition('urdu_junagarhi');
    expect(provider.suraTranslations(1), isNull);
    expect(provider.selectedEdition?.isRtl, isTrue);
  });

  test(
    'toggleEdition keeps several editions loaded and persists them',
    () async {
      final provider = build(FakeTranslationRepository());
      await provider.loadEditions();
      await provider.toggleEdition('urdu_junagarhi');
      expect(provider.selectedKeys, ['english_saheeh', 'urdu_junagarhi']);

      await provider.ensureSuraLoaded(1);
      expect(provider.suraTranslationsFor('english_saheeh', 1), isNotNull);
      expect(provider.suraTranslationsFor('urdu_junagarhi', 1), isNotNull);
      expect(
        await SettingsRepositoryImpl(prefs).getSelectedTranslation(),
        'english_saheeh,urdu_junagarhi',
      );

      await provider.toggleEdition('english_saheeh');
      expect(provider.selectedKeys, ['urdu_junagarhi']);
      expect(provider.suraTranslationsFor('english_saheeh', 1), isNull);
    },
  );

  test('a failed surah load is recorded and retryable', () async {
    final repo = FakeTranslationRepository()..offline = true;
    final provider = build(repo);
    await provider.loadEditions().catchError((_) {});
    // No edition selected because listEditions failed; select manually.
    await provider.selectEdition('english_saheeh');

    await provider.ensureSuraLoaded(2);
    expect(provider.suraFailed(2), isTrue);

    repo.offline = false;
    await provider.ensureSuraLoaded(2, retry: true);
    expect(provider.suraFailed(2), isFalse);
    expect(provider.suraTranslations(2), isNotNull);
  });
}
