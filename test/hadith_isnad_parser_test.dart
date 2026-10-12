// The heuristic isnad colourer behind `NarratorSpan` — narrator names in
// blue, the terminal Companion in red, everything else (connectors, matn)
// left plain. Driven against the real Sahih al-Bukhari #1 chain (the same
// text shown in the reference screenshots this feature was built from),
// not a synthetic fixture — that's the text this heuristic actually has to
// get right.

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/presentation/isnad_parser.dart';

void main() {
  // `sanad` must be an exact prefix of `arabicText` up to the opening quote
  // — that's the one invariant `split_sanad_matn` guarantees in the real
  // pipeline (see `tool/build_hadith_db.py`), and `matnTextOf` relies on it.
  // So "سمعت رسول الله ... يقول" (the chain's final link, to the Prophet)
  // belongs in `sanad`, not left dangling in `arabicText` alone.
  const sanad =
      'حَدَّثَنَا الْحُمَيْدِيُّ عَبْدُ اللَّهِ بْنُ الزُّبَيْرِ، '
      'قَالَ حَدَّثَنَا سُفْيَانُ، '
      'قَالَ حَدَّثَنَا يَحْيَى بْنُ سَعِيدٍ الْأَنْصَارِيُّ، '
      'قَالَ أَخْبَرَنِي مُحَمَّدُ بْنُ إِبْرَاهِيمَ التَّيْمِيُّ، '
      'أَنَّهُ سَمِعَ عَلْقَمَةَ بْنَ وَقَّاصٍ اللَّيْثِيَّ، '
      'يَقُولُ سَمِعْتُ عُمَرَ بْنَ الْخَطَّابِ رَضِيَ اللَّهُ عَنْهُ '
      'عَلَى الْمِنْبَرِ، '
      'قَالَ سَمِعْتُ رَسُولَ اللَّهِ صلى الله عليه وسلم يَقُولُ';
  const matn = 'إِنَّمَا الْأَعْمَالُ بِالنِّيَّاتِ';
  const arabicText = '$sanad "$matn"';

  const hadith = Hadith(
    id: 1,
    bookId: 1,
    chapterId: 1,
    hadithNumber: 1,
    reference: 'Sahih al-Bukhari 1',
    inBookReference: 'Book 1, Hadith 1',
    narrator: "'Umar bin Al-Khattab",
    arabicText: arabicText,
    translationText: null,
    grade: null,
    sanadText: sanad,
  );

  group('parseIsnad', () {
    test('colours the first narrator in the chain', () {
      final segments = parseIsnad(sanad);
      final narrators = segments
          .where((s) => s.type == IsnadSegmentType.narrator)
          .map((s) => s.text)
          .toList();

      expect(
        narrators.any((n) => n.contains('الْحُمَيْدِيُّ')),
        isTrue,
        reason: 'narrators found: $narrators',
      );
      expect(narrators.any((n) => n.contains('سُفْيَانُ')), isTrue);
    });

    test('colours the terminal Companion red, not blue', () {
      final segments = parseIsnad(sanad);
      final companions = segments.where(
        (s) => s.type == IsnadSegmentType.companion,
      );

      expect(companions, isNotEmpty);
      expect(
        companions.every((s) => s.text.contains('عُمَرَ')),
        isTrue,
        reason: 'companion segments: ${companions.map((s) => s.text)}',
      );
      // Never double-classified as an ordinary narrator too.
      expect(
        segments
            .where((s) => s.type == IsnadSegmentType.narrator)
            .any((s) => s.text.contains('رَضِيَ')),
        isFalse,
      );
    });

    test(
      'also recognises the "رضى" (alef maksura) spelling the bundled data actually uses',
      () {
        // assets/quran_app.db spells this "ـ رضى الله عنه ـ", with tatweel
        // padding either side and ى rather than ي — found by running the
        // real reader against a live database on a device, not the ي spelling
        // this file's own `sanad` fixture happens to use above.
        const withAlefMaksura =
            'سَمِعْتُ عُمَرَ بْنَ الْخَطَّابِ ـ رضى الله عنه ـ عَلَى الْمِنْبَرِ';
        final segments = parseIsnad(withAlefMaksura);
        final companions = segments.where(
          (s) => s.type == IsnadSegmentType.companion,
        );
        expect(companions, isNotEmpty);
        expect(companions.every((s) => s.text.contains('عُمَرَ')), isTrue);
      },
    );

    test('every connector word survives somewhere in a plain segment', () {
      final segments = parseIsnad(sanad);
      final plain = segments
          .where((s) => s.type == IsnadSegmentType.matn)
          .map((s) => s.text)
          .join();

      expect(plain, contains('حَدَّثَنَا'));
      expect(plain, contains('قَالَ'));
    });

    test('text with no connector at all comes back as one plain segment', () {
      final segments = parseIsnad('نص بلا سند');
      expect(segments, hasLength(1));
      expect(segments.single.type, IsnadSegmentType.matn);
    });

    test('empty input yields no segments', () {
      expect(parseIsnad(''), isEmpty);
      expect(parseIsnad('   '), isEmpty);
    });
  });

  group('matnTextOf', () {
    test('recovers the matn without its wrapping quotes', () {
      expect(matnTextOf(hadith), matn);
    });

    test('falls back to the whole text when there is no sanad', () {
      const noSanad = Hadith(
        id: 2,
        bookId: 1,
        chapterId: 1,
        hadithNumber: 2,
        reference: 'Musnad Ahmad 2',
        inBookReference: null,
        narrator: null,
        arabicText: 'نص كامل بلا سند منفصل',
        translationText: null,
        grade: null,
      );
      expect(matnTextOf(noSanad), 'نص كامل بلا سند منفصل');
    });
  });

  group('buildHadithSegments', () {
    test('ends with the matn as a trailing plain segment', () {
      final segments = buildHadithSegments(hadith);
      expect(segments.last.type, IsnadSegmentType.matn);
      expect(segments.last.text, matn);
    });

    test('every segment together still contains every narrator', () {
      final segments = buildHadithSegments(hadith);
      final joined = segments.map((s) => s.text).join(' ');
      for (final name in ['الْحُمَيْدِيُّ', 'سُفْيَانُ', 'عُمَرَ']) {
        expect(joined, contains(name));
      }
    });
  });
}
