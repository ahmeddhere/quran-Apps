import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/translation/data/arabic_tafsir_editions.dart';
import 'package:quran_app/features/translation/data/bundled_somali_translation.dart';
import 'package:quran_app/features/translation/data/somali_translation_repository.dart';
import 'package:quran_app/features/translation/domain/translated_ayah.dart';
import 'package:quran_app/features/translation/domain/translation_edition.dart';
import 'package:quran_app/features/translation/domain/translation_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeInner implements TranslationRepository {
  _FakeInner(this._editions);

  final List<TranslationEdition> _editions;
  bool listThrows = false;
  final List<String> surahCalls = [];

  @override
  Future<List<TranslationEdition>> listEditions() async {
    if (listThrows) throw const TranslationUnavailable('offline');
    return _editions;
  }

  @override
  Future<List<TranslatedAyah>> getSurah(String editionKey, int surah) async {
    surahCalls.add('$editionKey/$surah');
    return [TranslatedAyah(surah: surah, ayah: 1, translation: 'inner')];
  }

  @override
  Future<Map<String, int>> cachedSuraCounts() async => const {};

  @override
  Future<void> downloadEdition(
    String editionKey, {
    void Function(int done, int total)? onProgress,
  }) async {}
}

TranslationEdition _edition(String key, String iso) => TranslationEdition(
  key: key,
  name: key,
  language: iso,
  languageIso: iso,
  direction: 'ltr',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database quranDb;
  late BundledSomaliTranslation somaliTranslation;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    quranDb = await databaseFactory.openDatabase(
      File('assets/quran_app.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    somaliTranslation = BundledSomaliTranslation(quranDb);
  });

  tearDownAll(() => quranDb.close());

  test('listEditions swaps every Somali edition for the bundled one', () async {
    final inner = _FakeInner([
      _edition('english_saheeh', 'en'),
      _edition('somali_yacob', 'so'),
      _edition('another_somali', 'SO'),
      _edition('urdu_junagarhi', 'ur'),
    ]);
    final repo = SomaliTranslationRepository(
      inner: inner,
      somali: somaliTranslation,
    );

    final editions = await repo.listEditions();
    final somali = editions.where((e) => e.languageIso == 'so').toList();

    expect(somali, hasLength(1));
    expect(somali.single.key, BundledSomaliTranslation.editionKey);
    expect(somali.single.name, 'Somali - Mahmud Muhammad Abduh');
    expect(
      editions.map((e) => e.key),
      containsAll(['english_saheeh', 'urdu_junagarhi']),
    );
    expect(editions.map((e) => e.key), isNot(contains('somali_yacob')));
  });

  test(
    'listEditions returns the bundled Somali edition even when offline',
    () async {
      final inner = _FakeInner([])..listThrows = true;
      final repo = SomaliTranslationRepository(
        inner: inner,
        somali: somaliTranslation,
      );

      final editions = await repo.listEditions();

      expect(editions.first, BundledSomaliTranslation.edition);
      expect(editions.skip(1), ArabicTafsirEditions.all);
      expect(editions, hasLength(1 + ArabicTafsirEditions.all.length));
    },
  );

  test(
    'getSurah serves Somali from the bundle and delegates the rest',
    () async {
      final inner = _FakeInner([]);
      final repo = SomaliTranslationRepository(
        inner: inner,
        somali: somaliTranslation,
      );

      final somali = await repo.getSurah(
        BundledSomaliTranslation.editionKey,
        1,
      );
      expect(somali, hasLength(7));
      expect(somali.first.translation, startsWith('Magaca Eebe'));
      expect(inner.surahCalls, isEmpty);

      await repo.getSurah('english_saheeh', 2);
      expect(inner.surahCalls, ['english_saheeh/2']);
    },
  );
}
