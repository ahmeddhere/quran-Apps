// How much of a reciter's audio DownloadRange decides to fetch for a given
// DownloadAmount, anchored wherever playback currently sits. Exercised
// against a small fake Mushaf, hand-built so page/Juz'/Surah boundaries can
// be placed exactly where each test needs them:
//
//   Surah 1 (2 ayahs) | Surah 2 (3 ayahs)          | Surah 3 (2 ayahs)
//   page 1: 1:1-1:2   | page 2: 2:1-2:2 | page 3: 2:3-3:2 |
//   ------------------ Juz' 1 -----------------------------|--- Juz' 2 ---
//   (Juz' 1 = pages 1-2, Juz' 2 = page 3, opening at 2:3)

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/domain/download_range.dart';
import 'package:quran_app/features/quran/domain/juz.dart';
import 'package:quran_app/features/quran/domain/quran_page.dart';
import 'package:quran_app/features/quran/domain/surah.dart';
import 'package:quran_app/features/settings/domain/download_amount.dart';

import 'support/fake_quran_metadata_repository.dart';

Surah _surah(int number, int ayahCount) => Surah(
  number: number,
  arabicName: 'surah $number',
  transliteration: 'Surah $number',
  meaning: 'Surah $number',
  ayahCount: ayahCount,
  revelationType: RevelationType.meccan,
  startPage: 1,
);

void main() {
  final metadata = FakeQuranMetadataRepository(
    [_surah(1, 2), _surah(2, 3), _surah(3, 2)],
    pages: const [
      QuranPage(
        pageNumber: 1,
        startSurahId: 1,
        startAyahNumber: 1,
        juzNumber: 1,
      ),
      QuranPage(
        pageNumber: 2,
        startSurahId: 2,
        startAyahNumber: 1,
        juzNumber: 1,
      ),
      QuranPage(
        pageNumber: 3,
        startSurahId: 2,
        startAyahNumber: 3,
        juzNumber: 2,
      ),
    ],
    juzList: const [
      Juz(
        number: 1,
        startPage: 1,
        endPage: 2,
        startSurahId: 1,
        startAyahNumber: 1,
      ),
      Juz(
        number: 2,
        startPage: 3,
        endPage: 3,
        startSurahId: 2,
        startAyahNumber: 3,
      ),
    ],
  );

  group('pages (look-ahead)', () {
    test('spans from the start of one page to the end of another', () {
      final range = DownloadRange.pages(2, 3, metadata);

      expect(range.startSurah, 2);
      expect(range.startAyah, 1);
      expect(range.endSurah, 3);
      expect(range.endAyah, 2); // page 3 is the last: to the end of the Quran
    });

    test('stops at the ayah before the page after the last one', () {
      final range = DownloadRange.pages(1, 2, metadata);

      expect(range.startSurah, 1);
      expect(range.startAyah, 1);
      expect(range.endSurah, 2);
      expect(range.endAyah, 2);
    });
  });

  group('page', () {
    test('covers only the anchor page, start to end', () {
      final range = DownloadRange.forAmount(
        DownloadAmount.page,
        surah: 2,
        ayah: 1,
        quranMetadata: metadata,
      );

      expect(range.startSurah, 2);
      expect(range.startAyah, 1);
      expect(range.endSurah, 2);
      expect(range.endAyah, 2);
    });

    test('anchored mid-page still returns the whole page, not just the '
        'remainder', () {
      final range = DownloadRange.forAmount(
        DownloadAmount.page,
        surah: 2,
        ayah: 2,
        quranMetadata: metadata,
      );

      expect(range.startSurah, 2);
      expect(range.startAyah, 1);
      expect(range.endSurah, 2);
      expect(range.endAyah, 2);
    });

    test('a page that opens mid-surah starts there, not at the surah\'s own '
        'ayah 1', () {
      final range = DownloadRange.forAmount(
        DownloadAmount.page,
        surah: 2,
        ayah: 3,
        quranMetadata: metadata,
      );

      expect(range.startSurah, 2);
      expect(range.startAyah, 3);
    });

    test('the last page runs to the very last ayah of the Quran', () {
      final range = DownloadRange.forAmount(
        DownloadAmount.page,
        surah: 3,
        ayah: 1,
        quranMetadata: metadata,
      );

      expect(range.startSurah, 2);
      expect(range.startAyah, 3);
      expect(range.endSurah, 3);
      expect(range.endAyah, 2);
    });
  });

  group('surahs', () {
    test('covers the whole anchor surah, regardless of which ayah', () {
      final range = DownloadRange.forAmount(
        DownloadAmount.surahs,
        surah: 2,
        ayah: 3,
        quranMetadata: metadata,
      );

      expect(range.startSurah, 2);
      expect(range.startAyah, 1);
      expect(range.endSurah, 2);
      expect(range.endAyah, 3);
    });

    test('never spills into a neighbouring surah', () {
      final range = DownloadRange.forAmount(
        DownloadAmount.surahs,
        surah: 1,
        ayah: 1,
        quranMetadata: metadata,
      );

      expect(range.endSurah, 1);
      expect(range.endAyah, 2);
    });
  });

  group('juz', () {
    test('covers the whole Juz\', crossing every surah boundary inside it', () {
      final range = DownloadRange.forAmount(
        DownloadAmount.juz,
        surah: 1,
        ayah: 1,
        quranMetadata: metadata,
      );

      // Juz' 1 runs from 1:1 up to (but not including) 2:3, where Juz' 2
      // opens.
      expect(range.startSurah, 1);
      expect(range.startAyah, 1);
      expect(range.endSurah, 2);
      expect(range.endAyah, 2);
    });

    test('anchored anywhere inside a Juz\' resolves the same whole Juz\'', () {
      final range = DownloadRange.forAmount(
        DownloadAmount.juz,
        surah: 2,
        ayah: 1,
        quranMetadata: metadata,
      );

      expect(range.startSurah, 1);
      expect(range.startAyah, 1);
      expect(range.endSurah, 2);
      expect(range.endAyah, 2);
    });

    test('the last Juz\' runs to the very last ayah of the Quran', () {
      final range = DownloadRange.forAmount(
        DownloadAmount.juz,
        surah: 2,
        ayah: 3,
        quranMetadata: metadata,
      );

      expect(range.startSurah, 2);
      expect(range.startAyah, 3);
      expect(range.endSurah, 3);
      expect(range.endAyah, 2);
    });
  });
}
