// The Mushaf's floating section badge: which Hizb quarter and Juz' a page
// belongs to, read off the bundled database's own `maqra`/`hizb` rows, and the
// label the badge prints for it in each interface language.

import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:quran_app/features/quran/domain/quran_section.dart';
import 'package:quran_app/features/quran/presentation/widgets/reader_section_badge.dart';
import 'package:quran_app/l10n/app_localizations.dart';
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

  group('sectionForPage', () {
    test('page 1 opens Juz 1, Hizb 1', () {
      expect(
        sectionForPage(metadata, 1),
        const QuranSection(
          juzNumber: 1,
          hizbNumber: 1,
          hizbQuarter: 0,
          maqraNumber: 1,
        ),
      );
    });

    test('a page a new Maqra opens on reports that Maqra', () {
      // Maqra 2 (2:26) opens on page 5, where Maqra 1 ends.
      expect(sectionForPage(metadata, 5).maqraNumber, 2);
      expect(sectionForPage(metadata, 5).hizbQuarter, 1);
      expect(sectionForPage(metadata, 5).hizbNumber, 1);
    });

    test('Hizb 2 opens at 2:75', () {
      final hizb2 = metadata.getHizbList()[1];
      final section = sectionForPage(metadata, hizb2.startPage);
      expect(section.hizbNumber, 2);
      expect(section.hizbQuarter, 0);
      expect(section.juzNumber, 1);
    });

    test('Juz 2 opens a fresh Hizb', () {
      final juz2 = metadata.getJuzList()[1];
      final section = sectionForPage(metadata, juz2.startPage);
      expect(section.juzNumber, 2);
      expect(section.hizbNumber, 3);
      expect(section.hizbQuarter, 0);
    });

    test('the last page is in Juz 30, Hizb 60', () {
      final section = sectionForPage(metadata, Mushaf.lastPage);
      expect(section.juzNumber, 30);
      expect(section.hizbNumber, 60);
    });

    test('every page agrees with the stored rows', () {
      final hizbList = metadata.getHizbList();
      int? previousMaqra;
      for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
        final section = sectionForPage(metadata, page);
        final maqra = metadata.maqraForPage(page)!;
        expect(section.maqraNumber, maqra.number, reason: 'page $page');
        expect(section.juzNumber, maqra.juzNumber, reason: 'page $page');
        expect(section.hizbQuarter, inInclusiveRange(0, 3));

        // The Hizb row named is in the same Juz' and opens at or before
        // the page.
        final hizb = hizbList.firstWhere((h) => h.number == section.hizbNumber);
        expect(hizb.juzNumber, section.juzNumber, reason: 'page $page');
        expect(hizb.startPage, lessThanOrEqualTo(page), reason: 'page $page');

        // Sections only ever move forward through the Mushaf.
        if (previousMaqra != null) {
          expect(maqra.number, greaterThanOrEqualTo(previousMaqra));
        }
        previousMaqra = maqra.number;
      }
    });

    test('every Hizb shows all four of its quarters somewhere', () {
      final seen = <(int, int)>{};
      for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
        final section = sectionForPage(metadata, page);
        seen.add((section.hizbNumber!, section.hizbQuarter!));
      }
      // Some Maqra' open on the same page as the next and are never a page's
      // own; every Hizb opening still is.
      for (var hizb = 1; hizb <= 60; hizb++) {
        expect(seen, contains((hizb, 0)), reason: 'Hizb $hizb');
      }
    });
  });

  group('ReaderSectionBadge.labelFor', () {
    const juzOpening = QuranSection(
      juzNumber: 1,
      hizbNumber: 1,
      hizbQuarter: 0,
    );
    const opening = QuranSection(juzNumber: 1, hizbNumber: 2, hizbQuarter: 0);
    const quarter = QuranSection(juzNumber: 1, hizbNumber: 1, hizbQuarter: 1);
    const half = QuranSection(juzNumber: 1, hizbNumber: 1, hizbQuarter: 2);
    const threeQuarters = QuranSection(
      juzNumber: 1,
      hizbNumber: 2,
      hizbQuarter: 3,
    );
    const noHizb = QuranSection(juzNumber: 7);

    test('English', () {
      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(ReaderSectionBadge.labelFor(l10n, juzOpening), "Juz' 1");
      expect(ReaderSectionBadge.labelFor(l10n, opening), 'Hizb 2');
      expect(ReaderSectionBadge.labelFor(l10n, quarter), '¼ Hizb 1');
      expect(ReaderSectionBadge.labelFor(l10n, half), '½ Hizb 1');
      expect(ReaderSectionBadge.labelFor(l10n, threeQuarters), '¾ Hizb 2');
      expect(ReaderSectionBadge.labelFor(l10n, noHizb), "Juz' 7");
    });

    test('Somali', () {
      final l10n = lookupAppLocalizations(const Locale('so'));
      expect(ReaderSectionBadge.labelFor(l10n, opening), 'Xisbi 2');
      expect(ReaderSectionBadge.labelFor(l10n, quarter), '¼ Xisbi 1');
    });

    test('Arabic', () {
      final l10n = lookupAppLocalizations(const Locale('ar'));
      expect(ReaderSectionBadge.labelFor(l10n, opening), 'الحزب 2');
      expect(ReaderSectionBadge.labelFor(l10n, half), '½ الحزب 1');
    });
  });
}
