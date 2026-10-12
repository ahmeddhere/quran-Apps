import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/translation/data/bundled_somali_translation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database quranDb;
  late BundledSomaliTranslation somali;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    quranDb = await databaseFactory.openDatabase(
      File('assets/quran_app.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    somali = BundledSomaliTranslation(quranDb);
  });

  tearDownAll(() => quranDb.close());

  test('the bundled table covers every surah and every ayah', () async {
    var total = 0;
    for (var surah = 1; surah <= 114; surah++) {
      final verses = await somali.getSurah(surah);
      expect(verses, isNotEmpty, reason: 'surah $surah');
      for (var i = 0; i < verses.length; i++) {
        expect(verses[i].surah, surah);
        expect(verses[i].ayah, i + 1);
        expect(
          verses[i].translation.trim(),
          isNotEmpty,
          reason: 'surah $surah ayah ${i + 1}',
        );
        expect(verses[i].footnotes, isNull);
      }
      total += verses.length;
    }
    expect(total, 6236);
  });

  test('verses missing from Quran Uni are present (2:282, 37:25-51)', () async {
    final baqara = await somali.getSurah(2);
    expect(baqara, hasLength(286));
    expect(baqara[281].ayah, 282);
    expect(baqara[281].translation.trim(), isNotEmpty);

    final saffat = await somali.getSurah(37);
    expect(saffat, hasLength(182));
    for (var ayah = 25; ayah <= 51; ayah++) {
      expect(
        saffat[ayah - 1].translation.trim(),
        isNotEmpty,
        reason: '37:$ayah',
      );
    }
  });

  test('spot-checks the Abduh wording', () async {
    final fatiha = await somali.getSurah(1);
    expect(fatiha, hasLength(7));
    expect(
      fatiha.first.translation,
      'Magaca Eebe yaan kubillaabaynaa ee Naxariis guud iyo mid gaaraba '
      'Naxariista.',
    );
  });

  test('the picker edition is Somali, LTR, Abduh', () {
    expect(BundledSomaliTranslation.edition.key, 'somali_abduh');
    expect(BundledSomaliTranslation.edition.languageIso, 'so');
    expect(BundledSomaliTranslation.edition.language, 'Somali');
    expect(BundledSomaliTranslation.edition.isRtl, isFalse);
    expect(BundledSomaliTranslation.edition.name, contains('Abduh'));
  });
}
