// The hadith search index the phone builds from assets/quran_app.db must hold
// exactly what ArabicText.normalize makes of each hadith — queries are
// normalized in Dart and matched against it as plain substrings.
// The search index is built once per run (~20 s), so the suite gets time.
@Timeout(Duration(minutes: 5))
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/utils/arabic_text.dart';
import 'package:quran_app/features/hadith/data/hadith_search_index.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Database content;
  late Database index;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    content = await databaseFactory.openDatabase(
      File('assets/quran_app.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    index = await HadithSearchIndex(content).database();
  });

  tearDownAll(() async => content.close());

  test('the bundled database ships without hadith_search', () async {
    final rows = await content.rawQuery(
      "SELECT 1 FROM sqlite_master WHERE name = 'hadith_search'",
    );
    expect(rows, isEmpty);
  });

  test('every hadith gets a row', () async {
    final a = await content.rawQuery('SELECT count(*) AS n FROM hadith');
    final b = await index.rawQuery('SELECT count(*) AS n FROM hadith_search');
    expect(b.first['n'], a.first['n']);
  });

  test('rows match ArabicText.normalize on a spread of hadiths', () async {
    final hadiths = await content.rawQuery(
      'SELECT id, arabic_text, translation_text, narrator, sanad_text '
      'FROM hadith WHERE id % 97 = 0',
    );
    expect(hadiths.length, greaterThan(500));
    for (final h in hadiths) {
      final id = h['id']! as int;
      final arabic = h['arabic_text']! as String;
      final sanad = h['sanad_text'] as String?;
      final row = (await index.rawQuery(
        'SELECT text, chain FROM hadith_search WHERE hadith_id = ?',
        [id],
      )).single;
      expect(
        row['text'],
        ArabicText.normalize('$arabic ${h['translation_text'] ?? ''}'),
        reason: 'text of hadith $id',
      );
      expect(
        row['chain'],
        ArabicText.normalize(
          '${h['narrator'] ?? ''} ${sanad == null || sanad.isEmpty ? arabic : sanad}',
        ),
        reason: 'chain of hadith $id',
      );
    }
  });
}
