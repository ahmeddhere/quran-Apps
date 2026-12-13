// The tenth hadith book, Ma'alim as-Sunnah (volume one), added to the bundled
// database by tool/add_maalim_to_db.py — read through the same repository the
// screens use.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/hadith/data/hadith_database_data_source.dart';
import 'package:quran_app/features/hadith/data/hadith_repository_impl.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Database db;
  late HadithRepositoryImpl repository;
  late HadithBook maalim;
  late List<Hadith> hadiths;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = await openDatabase(
      File('assets/quran_app.db').absolute.path,
      readOnly: true,
    );
    repository = HadithRepositoryImpl(HadithDatabaseDataSource(db));
    maalim = (await repository.getBooks()).last;
    hadiths = await repository.getHadithsForBook(maalim.id);
  });

  tearDownAll(() async => db.close());

  test('is the tenth book', () {
    expect(maalim.slug, 'maalim');
    expect(maalim.sortOrder, 10);
    expect(maalim.nameAr, 'معالم السنة النبوية');
  });

  test('holds hadith 1 to 1316, in order, each under a Baab', () async {
    expect(
      hadiths.map((h) => h.hadithNumber),
      List.generate(1316, (i) => i + 1),
    );
    var read = 0;
    for (final chapter in await repository.getChapters(maalim.id)) {
      final baabs = await repository.getBaabs(chapter.id);
      final inChapter = await repository.getHadiths(chapter.id);
      expect(
        baabs.map((b) => b.id),
        containsAll(inChapter.map((h) => h.baabId).toSet()),
      );
      read += inChapter.length;
    }
    expect(read, 1316);
  });

  test('every text has markup that fits it, and balanced quotation', () async {
    for (final h in hadiths) {
      final markup = await repository.getMarkup(h);
      expect(markup, isNotNull, reason: h.hadithKey);
      expect(markup!.hasText(markup.matn), isTrue, reason: h.hadithKey);
      for (final (open, close) in [('«', '»'), ('﴿', '﴾')]) {
        expect(
          open.allMatches(h.arabicText).length,
          close.allMatches(h.arabicText).length,
          reason: '${h.hadithKey} $open$close',
        );
      }
    }
  });

  test(
    'carries the print\'s source line, verdict and cited narration',
    () async {
      final h = hadiths[170]; // 171
      expect(h.arabicText, contains('[د٤٧٣٩/ ت٢٤٣٥]'));
      final grade = (await repository.getGrades(h)).single;
      expect(grade.grade, 'صحيح');
      expect(grade.grader, 'الألباني');
      expect(
        (await repository.getRelatedHadiths(h)).map((n) => n.reference),
        contains('Sunan Abi Dawud 4739'),
      );
    },
  );

  test('is found by search', () async {
    final hits = await repository.searchByNumber(1316);
    expect(hits.map((h) => h.hadithKey), contains('maalim:1316'));
  });
}
