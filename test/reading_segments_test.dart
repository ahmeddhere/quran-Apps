// The Mushaf cut into the unit a ScrollingMode reads by, over the real
// assets/quran_app.db — the boundary counts, the Xisbi rows, and
// the "snap back, never forward" rule the reader re-seats itself with.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:quran_app/features/quran/domain/reading_segments.dart';
import 'package:quran_app/features/settings/domain/scrolling_mode.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranMetadataRepositoryImpl metadata;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = await databaseFactory.openDatabase(
      File('assets/quran_app.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    metadata = QuranMetadataRepositoryImpl(QuranDatabaseDataSource(db));
    await metadata.load();
  });

  tearDownAll(() async => db.close());

  ReadingSegments segmentsFor(ScrollingMode mode) =>
      ReadingSegments.forMode(metadata, mode);

  test('each unit yields the number of segments the Mushaf is divided in', () {
    expect(segmentsFor(ScrollingMode.thuluth).segments, hasLength(3));
    expect(segmentsFor(ScrollingMode.jalad).segments, hasLength(7));
    expect(segmentsFor(ScrollingMode.sedexJuz).segments, hasLength(10));
    expect(segmentsFor(ScrollingMode.labaJuz).segments, hasLength(15));
    expect(segmentsFor(ScrollingMode.juz).segments, hasLength(30));
    expect(segmentsFor(ScrollingMode.xisbi).segments, hasLength(60));
  });

  test('Non-stop has no boundaries at all', () {
    expect(segmentsFor(ScrollingMode.continuous).segments, isEmpty);
    expect(ScrollingMode.continuous.snapsToBoundaries, isFalse);
  });

  test('every unit opens on page 1 and runs in ascending page order', () {
    for (final mode in ScrollingMode.values) {
      if (!mode.snapsToBoundaries) continue;
      final segments = segmentsFor(mode).segments;
      expect(segments.first.startPage, Mushaf.firstPage, reason: mode.name);
      for (var i = 1; i < segments.length; i++) {
        expect(
          segments[i].startPage,
          greaterThanOrEqualTo(segments[i - 1].startPage),
          reason: '${mode.name} segment ${segments[i].number}',
        );
      }
    }
  });

  test('Xisbi segments come straight from the hizb table', () {
    final xisbi = segmentsFor(ScrollingMode.xisbi).segments;
    final hizb = metadata.getHizbList();

    expect(xisbi, hasLength(hizb.length));
    for (var i = 0; i < xisbi.length; i++) {
      expect(xisbi[i].number, hizb[i].number);
      expect(xisbi[i].startPage, hizb[i].startPage);
      expect(xisbi[i].endPage, hizb[i].endPage);
    }
    // Two Xisbi to a Juz': every Juz' boundary is also a Xisbi boundary.
    final juzStarts = {for (final juz in metadata.getJuzList()) juz.startPage};
    expect(
      xisbi.map((h) => h.startPage).toSet().containsAll(juzStarts),
      isTrue,
    );
  });

  test('Sedex Juz and Laba Juz group consecutive Juz\' boundaries', () {
    final juz = segmentsFor(ScrollingMode.juz).segments;
    final sedexJuz = segmentsFor(ScrollingMode.sedexJuz).segments;
    final labaJuz = segmentsFor(ScrollingMode.labaJuz).segments;

    expect(sedexJuz.first.startPage, juz[0].startPage);
    expect(sedexJuz[1].startPage, juz[3].startPage);
    expect(labaJuz.first.startPage, juz[0].startPage);
    expect(labaJuz[1].startPage, juz[2].startPage);
  });

  test('a position resolves to the unit it is being read inside', () {
    // Juz' 2 runs pages 22-41.
    final juz = segmentsFor(ScrollingMode.juz);
    expect(juz.containing(30)!.number, 2);
    expect(juz.containing(30)!.label, "Juz' 2");
    expect(juz.containing(Mushaf.firstPage)!.number, 1);
    expect(juz.containing(Mushaf.lastPage)!.number, 30);
  });

  test('a shared page belongs to whichever unit opened last on it', () {
    // Jalad Jumca ends on page 88 and Jalad Sabti opens on it.
    final jalad = segmentsFor(ScrollingMode.jalad);
    expect(jalad.containing(88)!.number, 2);
    expect(jalad.containing(87)!.number, 1);
  });

  test(
    'snapping goes back to the boundary passed, never ahead to the next',
    () {
      final juz = segmentsFor(ScrollingMode.juz);
      // Page 41 is the last page of Juz' 2 — the *nearer* boundary by raw page
      // distance is Juz' 3's page 42, but snapping there would skip a page the
      // reader has not read.
      expect(juz.boundaryPageFor(41), 22);
      expect(juz.boundaryPageFor(30), 22);
    },
  );

  test('a position already on a boundary has nothing to snap to', () {
    final juz = segmentsFor(ScrollingMode.juz);
    expect(juz.boundaryPageFor(22), isNull);
    expect(juz.boundaryPageFor(Mushaf.firstPage), isNull);
  });
}
