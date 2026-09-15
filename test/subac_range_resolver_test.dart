// SubacRangeResolver turns a range choice plus the reader's page into the
// concrete inclusive ayah range a session runs over. These tests cover the
// pieces the reader's Subac icon leans on: reading the current page, walking
// to the end of that page's Juz', and building a Juz'-span range.

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/quran/domain/juz.dart';
import 'package:quran_app/features/quran/domain/quran_page.dart';
import 'package:quran_app/features/quran/domain/surah.dart';
import 'package:quran_app/features/subac/domain/subac_range_resolver.dart';
import 'package:quran_app/features/subac/domain/subac_setup.dart';

import 'support/fake_quran_metadata_repository.dart';

Surah _surah(int number, int ayahCount) => Surah(
  number: number,
  arabicName: 'surah $number',
  transliteration: 'Surah $number',
  meaning: 'Surah $number',
  ayahCount: ayahCount,
  revelationType: RevelationType.meccan,
  startPage: number,
);

QuranPage _page(int number, int surah, int ayah, int juz) => QuranPage(
  pageNumber: number,
  startSurahId: surah,
  startAyahNumber: ayah,
  juzNumber: juz,
);

Juz _juz(int number, int startPage, int surah, int ayah) => Juz(
  number: number,
  startPage: startPage,
  endPage: startPage + 19,
  startSurahId: surah,
  startAyahNumber: ayah,
);

void main() {
  // Surah 4 is the last one, so "end of the Mushaf" resolves to 4:176.
  final surahs = [_surah(1, 7), _surah(2, 286), _surah(3, 200), _surah(4, 176)];
  final juzList = [
    _juz(1, 1, 1, 1),
    _juz(2, 22, 2, 142),
    _juz(3, 42, 3, 1), // opens on the first ayah of a Surah
    _juz(4, 62, 3, 93),
  ];
  final pages = [
    _page(1, 1, 1, 1),
    _page(10, 2, 50, 1),
    _page(15, 2, 100, 1), // still Juz' 1 — page ends well before the Juz' does
    _page(22, 2, 142, 2),
    _page(45, 3, 20, 3),
    _page(62, 3, 93, 4),
  ];

  final resolver = SubacRangeResolver(
    FakeQuranMetadataRepository(surahs, pages: pages, juzList: juzList),
  );

  group('wholeCurrentPage', () {
    test(
      'runs from the page\'s first ayah to the ayah before the next page',
      () {
        final bounds = resolver.wholeCurrentPage(10);

        expect(bounds, isNotNull);
        // Page 10 opens at 2:50; page 15 opens at 2:100.
        expect(bounds!.start, const AyahPosition(2, 50));
        expect(bounds.end, const AyahPosition(2, 99));
      },
    );

    test('stops at the page boundary, not the end of the Juz', () {
      // Page 10 sits in Juz' 1, which runs on to 2:141 — but the range must
      // end where page 10 does, at 2:99 (page 15 opens at 2:100).
      final bounds = resolver.wholeCurrentPage(10);

      expect(bounds!.end, const AyahPosition(2, 99));
      expect(bounds.end, isNot(const AyahPosition(2, 141)));
    });

    test('ends at the final ayah of the Mushaf on the last page', () {
      final bounds = resolver.wholeCurrentPage(62);

      expect(bounds!.start, const AyahPosition(3, 93));
      expect(bounds.end, const AyahPosition(4, 176));
    });

    test('is null when there is no Surah metadata', () {
      final bare = SubacRangeResolver(
        FakeQuranMetadataRepository(const [], pages: pages),
      );
      expect(bare.wholeCurrentPage(1), isNull);
    });
  });

  group('juzEndPosition', () {
    test('steps back into the previous Surah when the next Juz opens at ayah '
        '1', () {
      // Juz' 3 opens at 3:1, so Juz' 2 ends at the last ayah of Surah 2.
      expect(resolver.juzEndPosition(2), const AyahPosition(2, 286));
    });

    test('falls back to the final ayah of the Mushaf for the last Juz', () {
      // No Juz' 5 in the metadata.
      expect(resolver.juzEndPosition(4), const AyahPosition(4, 176));
    });

    test('Juz 30 always ends at the final ayah of the Mushaf', () {
      expect(resolver.juzEndPosition(30), const AyahPosition(4, 176));
    });

    test('is null without Surah or Juz metadata', () {
      expect(
        SubacRangeResolver(
          FakeQuranMetadataRepository(const []),
        ).juzEndPosition(1),
        isNull,
      );
    });
  });

  group('forStart — start from the current page', () {
    const startFrom = SubacStartFrom.currentPage;

    test('page mode covers only the current page', () {
      final bounds = resolver.forStart(SubacRangeMode.page, startFrom, 10);

      expect(bounds!.start, const AyahPosition(2, 50));
      expect(bounds.end, const AyahPosition(2, 99));
      expect(bounds, resolver.wholeCurrentPage(10));
    });

    test('surah mode begins at the current page, not the Surah top', () {
      // Page 45 opens partway down Surah 3 (at 3:20). "Current page" start
      // begins there — but still runs to the Surah's last ayah (3:200).
      final bounds = resolver.forStart(SubacRangeMode.surah, startFrom, 45);

      expect(bounds!.start, const AyahPosition(3, 20));
      expect(bounds.end, const AyahPosition(3, 200));
    });

    test('juz mode begins at the current page, not the Juz opening', () {
      // Page 45 sits partway through Juz' 3 (opens 3:1, ends 3:92). "Current
      // page" start begins at 3:20 and runs to 3:92.
      final bounds = resolver.forStart(SubacRangeMode.juz, startFrom, 45);

      expect(bounds!.start, const AyahPosition(3, 20));
      expect(bounds.end, const AyahPosition(3, 92));
    });

    test('the start follows the page Subac was opened from', () {
      final page10 = resolver.forStart(SubacRangeMode.surah, startFrom, 10)!;
      final page15 = resolver.forStart(SubacRangeMode.surah, startFrom, 15)!;
      // Pages 10 (2:50) and 15 (2:100) are both partway through Surah 2.
      expect(page10.start, const AyahPosition(2, 50));
      expect(page15.start, const AyahPosition(2, 100));
    });

    test('is null without Surah metadata', () {
      final bare = SubacRangeResolver(
        FakeQuranMetadataRepository(const [], pages: pages),
      );
      expect(bare.forStart(SubacRangeMode.page, startFrom, 10), isNull);
      expect(bare.forStart(SubacRangeMode.surah, startFrom, 10), isNull);
    });
  });

  group('forStart — start from the selected range', () {
    const startFrom = SubacStartFrom.selectedRange;

    test('page mode still begins at the current page', () {
      final bounds = resolver.forStart(SubacRangeMode.page, startFrom, 10);

      expect(bounds!.start, const AyahPosition(2, 50));
      expect(bounds.end, const AyahPosition(2, 99));
      expect(bounds, resolver.wholeCurrentPage(10));
    });

    test('surah mode begins at the Surah\'s ayah 1, even when the page opens '
        'mid-Surah', () {
      // Page 45 opens at 3:20; the session must still begin at 3:1.
      final bounds = resolver.forStart(SubacRangeMode.surah, startFrom, 45);

      expect(bounds!.start, const AyahPosition(3, 1));
      expect(bounds.end, const AyahPosition(3, 200));
    });

    test('surah mode start is the Surah opening regardless of the page', () {
      final from10 = resolver.forStart(SubacRangeMode.surah, startFrom, 10)!;
      final from15 = resolver.forStart(SubacRangeMode.surah, startFrom, 15)!;
      expect(from10.start, const AyahPosition(2, 1));
      expect(from15.start, const AyahPosition(2, 1));
      expect(from10.end, const AyahPosition(2, 286));
      expect(from15.end, const AyahPosition(2, 286));
    });

    test(
      'juz mode begins at the Juz opening verse, even on an earlier page',
      () {
        // Juz' 3 opens at 3:1 on page 42; page 45 is partway in. The session
        // begins at 3:1 and runs to the end of the Juz' (3:92).
        final bounds = resolver.forStart(SubacRangeMode.juz, startFrom, 45);

        expect(bounds!.start, const AyahPosition(3, 1));
        expect(bounds.end, const AyahPosition(3, 92));
      },
    );

    test('juz mode opening verse partway down an earlier page is still the '
        'start', () {
      // Juz' 2 opens at 2:142 (page 22).
      final bounds = resolver.forStart(SubacRangeMode.juz, startFrom, 22);

      expect(bounds!.start, const AyahPosition(2, 142));
      expect(bounds.end, const AyahPosition(2, 286));
    });

    test('is null without Surah metadata (surah mode)', () {
      final bare = SubacRangeResolver(
        FakeQuranMetadataRepository(const [], pages: pages),
      );
      expect(bare.forStart(SubacRangeMode.surah, startFrom, 10), isNull);
    });

    test('is null without Juz metadata (juz mode)', () {
      final bare = SubacRangeResolver(
        FakeQuranMetadataRepository(surahs, pages: pages),
      );
      expect(bare.forStart(SubacRangeMode.juz, startFrom, 45), isNull);
    });
  });
}
