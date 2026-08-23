// The word boxes the reader hit-tests a long press against.
//
// They are no longer a table in assets/quran.db measured off a scanned page:
// mushaf_render reports one pixel box per word as a by-product of laying a
// page out, at the width that page is actually rendered at. This checks that
// what it reports covers the Mushaf — every page, every ayah of every surah,
// each page opening on the surah/ayah the index says it does — and that every
// box falls inside the page it belongs to.
//
// Reads mushaf_render's own database directly rather than through
// MushafPageStore: the store needs an app support directory to copy that
// database into, which is a platform channel `flutter test` has no answer for.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf_render/mushaf_render.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  /// A representative render width. Layout is resolution-*dependent* — point
  /// size and line advance both derive from it — so the boxes below are the
  /// boxes for this width and no other; what is being checked is that the
  /// engine covers the Mushaf, which holds at every width.
  const double renderWidth = 1080;

  late Database db;
  late QuranMetadataRepositoryImpl repository;
  late QuranReferenceDb referenceDb;
  late List<PageLayout> layouts;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = await databaseFactory.openDatabase(
      File('assets/quran.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    repository = QuranMetadataRepositoryImpl(QuranDatabaseDataSource(db));
    await repository.load();

    referenceDb = QuranReferenceDb(
      sqlite.sqlite3.open(
        File('mushaf_render/assets/db/quran_render.sqlite').absolute.path,
        mode: sqlite.OpenMode.readOnly,
      ),
    );
    final engine = PageLayoutEngine(referenceDb);
    // Laid out once for the whole suite: the Mushaf is 604 pages of glyph
    // arithmetic, and every test below reads the same result.
    layouts = [
      for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++)
        engine.layout(page, renderWidth),
    ];
  });

  tearDownAll(() async {
    referenceDb.close();
    await db.close();
  });

  List<WordBbox> boxesOf(int pageNumber) =>
      layouts[pageNumber - Mushaf.firstPage].wordBboxes;

  test('every page of the Mushaf has at least one word box', () {
    final empty = <int>[];
    for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
      if (boxesOf(page).isEmpty) empty.add(page);
    }
    expect(empty, isEmpty, reason: 'pages with no word boxes: $empty');
  });

  test('every ayah of every surah is covered by a word box', () {
    final bySurah = <int, Set<int>>{};
    for (final layout in layouts) {
      for (final box in layout.wordBboxes) {
        (bySurah[box.suraNumber] ??= <int>{}).add(box.ayahNumber);
      }
    }

    for (final surah in repository.getSurahs()) {
      final got = bySurah[surah.number] ?? const <int>{};
      expect(
        got,
        equals({for (var a = 1; a <= surah.ayahCount; a++) a}),
        reason: 'surah ${surah.number} (${surah.transliteration})',
      );
    }
  });

  test('a page opens on the same surah/ayah the index says it does', () {
    for (final page in repository.getPages()) {
      final boxes = boxesOf(page.pageNumber);
      // Reading order on an RTL line runs right to left, so a page's opening
      // word is the right-most box on its first line of ayah text.
      final firstLine = boxes
          .map((b) => b.lineNumber)
          .reduce((a, b) => a < b ? a : b);
      final onFirstLine = boxes.where((b) => b.lineNumber == firstLine);
      final rightmost = onFirstLine.reduce((a, b) => a.minX > b.minX ? a : b);
      expect(
        rightmost.suraNumber,
        page.startSurahId,
        reason: 'page ${page.pageNumber}',
      );
      expect(
        rightmost.ayahNumber,
        page.startAyahNumber,
        reason: 'page ${page.pageNumber}',
      );
    }
  });

  test('every box sits inside the page it was measured on', () {
    final bad = <String>[];
    for (final layout in layouts) {
      for (final box in layout.wordBboxes) {
        // >= rather than a strict >: the narrowest glyphs — a single
        // connecting stroke — round to a zero-width or zero-height box, which
        // is degenerate rather than invalid.
        final valid =
            box.minX >= 0 &&
            box.minY >= 0 &&
            box.maxX >= box.minX &&
            box.maxY >= box.minY &&
            box.maxX <= layout.width &&
            box.maxY <= layout.height;
        if (!valid) {
          bad.add(
            'page ${layout.pageNumber} '
            'surah ${box.suraNumber}:${box.ayahNumber} '
            'word ${box.wordPosition} (${box.minX},${box.minY})-'
            '(${box.maxX},${box.maxY}) on ${layout.width}x${layout.height}',
          );
        }
      }
    }
    expect(bad, isEmpty, reason: bad.take(10).join('\n'));
  });

  test('a page is laid out to the width it was asked for, and no shorter', () {
    for (final layout in layouts) {
      expect(layout.width, renderWidth, reason: 'page ${layout.pageNumber}');
      // The engine starts from a golden-ratio canvas and grows it to fit
      // whatever the content needs, so a page is this tall or taller — never
      // shorter, which would mean its last line had been cropped off.
      expect(
        layout.height,
        greaterThanOrEqualTo(renderWidth / Mushaf.naturalPageAspectRatio - 1),
        reason: 'page ${layout.pageNumber}',
      );
    }
  });

  test('known landmarks carry the expected word count', () {
    // Each ayah's boxes are its words *plus* the roundel carrying its number,
    // which is a glyph of the ayah rather than a word of it — it has no
    // position within the recitation, and pressing it selects the ayah it
    // closes, which is what a reader aiming at it expects.
    expect(
      boxesOf(1).where((b) => b.suraNumber == 1 && b.ayahNumber == 1).length,
      5,
      reason: 'Al-Fatihah 1:1, four words of the Bismillah and its roundel',
    );
    expect(
      boxesOf(
        604,
      ).where((b) => b.suraNumber == 112 && b.ayahNumber == 3).length,
      5,
      reason: 'Al-Ikhlas 112:3, four words and its roundel',
    );
    expect(
      boxesOf(1).where(
        (b) => b.suraNumber == 1 && b.ayahNumber == 1 && b.wordPosition == 0,
      ),
      hasLength(1),
      reason: 'the roundel is the one box with no word position',
    );
  });
}
