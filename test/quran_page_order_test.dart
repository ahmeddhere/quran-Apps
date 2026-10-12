// Verifies the shipped SQLite database yields the Mushaf in exact order:
// page 1 -> 2 -> 3 -> ... -> 604. The database carries no page pictures and
// no path to any — pages are rendered on the device, keyed on the page number
// alone — so what is checked here is the ordering and the lookups built on it.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Database db;
  late QuranMetadataRepositoryImpl repository;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // ffi resolves relative paths against its own sandbox, so pass an
    // absolute path to the database that ships in assets/.
    db = await databaseFactory.openDatabase(
      File('assets/quran_app.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    repository = QuranMetadataRepositoryImpl(QuranDatabaseDataSource(db));
    await repository.load();
  });

  tearDownAll(() async => db.close());

  test('database contains exactly one row per Mushaf page', () {
    expect(repository.getPages().length, Mushaf.pageCount);
  });

  test('pages run 1..604 with no gaps, duplicates or reordering', () {
    final pages = repository.getPages();
    for (var i = 0; i < pages.length; i++) {
      expect(
        pages[i].pageNumber,
        i + 1,
        reason: 'page at index $i should be page ${i + 1}',
      );
    }
    expect(pages.first.pageNumber, Mushaf.firstPage);
    expect(pages.last.pageNumber, Mushaf.lastPage);
  });

  test('getPage(n) returns page n across the full range', () {
    for (final n in [1, 2, 3, 100, 293, 440, 603, 604]) {
      expect(repository.getPage(n).pageNumber, n);
    }
  });

  test('getPage clamps out-of-range input to the Mushaf bounds', () {
    expect(repository.getPage(0).pageNumber, Mushaf.firstPage);
    expect(repository.getPage(-5).pageNumber, Mushaf.firstPage);
    expect(repository.getPage(605).pageNumber, Mushaf.lastPage);
    expect(repository.getPage(99999).pageNumber, Mushaf.lastPage);
  });

  test('114 surahs in ascending order with non-decreasing start pages', () {
    final surahs = repository.getSurahs();
    expect(surahs.length, 114);
    for (var i = 0; i < surahs.length; i++) {
      expect(surahs[i].number, i + 1);
    }
    for (var i = 1; i < surahs.length; i++) {
      expect(
        surahs[i].startPage,
        greaterThanOrEqualTo(surahs[i - 1].startPage),
        reason:
            'surah ${surahs[i].number} starts before surah ${surahs[i - 1].number}',
      );
    }
    expect(surahs.first.startPage, Mushaf.firstPage);
    expect(surahs.last.startPage, Mushaf.lastPage);
  });

  test('30 juz in ascending order with non-decreasing start pages', () {
    final juzList = repository.getJuzList();
    expect(juzList.length, 30);
    for (var i = 0; i < juzList.length; i++) {
      expect(juzList[i].number, i + 1);
    }
    for (var i = 1; i < juzList.length; i++) {
      expect(juzList[i].startPage, greaterThan(juzList[i - 1].startPage));
    }
    expect(juzList.first.startPage, Mushaf.firstPage);
  });

  test('every juz holds exactly eight maqra spanning its own page range', () {
    final juzList = repository.getJuzList();
    for (final juz in juzList) {
      final maqraList = repository.getMaqraForJuz(juz.number);
      expect(maqraList.length, 8, reason: 'juz ${juz.number}');
      for (final maqra in maqraList) {
        expect(maqra.juzNumber, juz.number);
      }
      expect(maqraList.first.startPage, juz.startPage);
      expect(maqraList.last.endPage, juz.endPage);
      for (var i = 1; i < maqraList.length; i++) {
        expect(
          maqraList[i].startPage,
          greaterThanOrEqualTo(maqraList[i - 1].startPage),
          reason: 'juz ${juz.number} maqra $i',
        );
      }
    }
    // 30 juz * 8 = every maqra accounted for, none left outside a juz.
    expect(repository.getMaqraList().length, 240);
  });

  test('getMaqraForJuz is empty outside 1..30', () {
    expect(repository.getMaqraForJuz(0), isEmpty);
    expect(repository.getMaqraForJuz(31), isEmpty);
  });

  test('seven jalad in ascending order, each resolvable by number', () {
    final jaladList = repository.getJaladList();
    expect(jaladList.length, 7);
    for (var i = 0; i < jaladList.length; i++) {
      expect(jaladList[i].number, i + 1);
      expect(repository.getJalad(i + 1), same(jaladList[i]));
    }
    for (var i = 1; i < jaladList.length; i++) {
      expect(jaladList[i].startPage, greaterThan(jaladList[i - 1].startPage));
    }
    expect(jaladList.first.startPage, Mushaf.firstPage);
    expect(jaladList.last.endPage, Mushaf.lastPage);
    expect(repository.getJalad(0), isNull);
    expect(repository.getJalad(8), isNull);
  });

  test('every maqra names a jalad that actually holds it', () {
    for (final maqra in repository.getMaqraList()) {
      final jalad = repository.getJalad(maqra.jaladNumber);
      expect(jalad, isNotNull, reason: 'maqra ${maqra.number}');
      expect(maqra.startPage, greaterThanOrEqualTo(jalad!.startPage));
      expect(maqra.startPage, lessThanOrEqualTo(jalad.endPage));
    }
  });

  test('maqraForPage resolves every page to the maqra that holds it', () {
    for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
      final maqra = repository.maqraForPage(page);
      expect(maqra, isNotNull, reason: 'page $page');
      expect(maqra!.containsPage(page), isTrue, reason: 'page $page');
    }
  });

  test('known Mushaf landmarks land on the correct pages', () {
    final surahs = repository.getSurahs();
    expect(surahs[0].startPage, 1, reason: 'Al-Fatihah');
    expect(surahs[1].startPage, 2, reason: 'Al-Baqarah');
    expect(surahs[17].startPage, 293, reason: 'Al-Kahf');
    expect(surahs[35].startPage, 440, reason: 'Ya-Sin');
    expect(surahs[54].startPage, 531, reason: 'Ar-Rahman');
    expect(surahs[66].startPage, 562, reason: 'Al-Mulk');
    expect(surahs[113].startPage, 604, reason: 'An-Nas');

    final juzList = repository.getJuzList();
    expect(juzList[1].startPage, 22, reason: 'Juz 2');
    expect(juzList[29].startPage, 582, reason: 'Juz 30');
  });

  test('surah lookup for a page is consistent with surah start pages', () {
    for (final surah in repository.getSurahs()) {
      final found = repository.getSurahForPage(surah.startPage);
      // The page a surah starts on may host several short surahs; the
      // resolved surah must start on that same page and never after it.
      expect(found.startPage, surah.startPage);
    }
  });

  test('getSurahForPage resolves every page in the Mushaf', () {
    // Guards the binary search: for each page the resolved Surah must start at
    // or before it, and the next Surah must start after it.
    final surahs = repository.getSurahs();
    for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
      final surah = repository.getSurahForPage(page);
      expect(surah.startPage, lessThanOrEqualTo(page), reason: 'page $page');
      if (surah.number < surahs.length) {
        expect(
          surahs[surah.number].startPage,
          greaterThan(page),
          reason: 'page $page resolved to a surah that ends before it',
        );
      }
    }
  });

  test('pageForAyah resolves every verse onto the page that holds it', () {
    // Guards the binary search against the page boundaries it reads from.
    for (final page in repository.getPages()) {
      expect(
        repository.pageForAyah(page.startSurahId, page.startAyahNumber),
        page.pageNumber,
        reason:
            'the verse opening page ${page.pageNumber} '
            '(${page.startSurahId}:${page.startAyahNumber}) '
            'must resolve back to it',
      );
    }
  });

  test('pageForAyah clamps input from outside the Mushaf', () {
    expect(repository.pageForAyah(0, 0), Mushaf.firstPage);
    expect(repository.pageForAyah(1, 1), Mushaf.firstPage);
    expect(repository.pageForAyah(999, 999), Mushaf.lastPage);
  });

  test('juz number recorded on each page is consistent and non-decreasing', () {
    final pages = repository.getPages();
    for (var i = 1; i < pages.length; i++) {
      expect(
        pages[i].juzNumber,
        greaterThanOrEqualTo(pages[i - 1].juzNumber),
        reason: 'juz went backwards at page ${pages[i].pageNumber}',
      );
    }
    expect(pages.first.juzNumber, 1);
    expect(pages.last.juzNumber, 30);
  });
}
