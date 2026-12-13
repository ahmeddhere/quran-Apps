// Which box on a Mushaf page is an ayah's number roundel — the one the lesson
// draws its green / yellow / red ring round. A page also puts small marks (a
// stop sign above a word) and headers at "word position 0"; on a real phone
// the ring first landed on one of those.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/hifz/presentation/widgets/hifz_word_marks.dart';
import 'package:quran_app/features/quran/domain/page_layout.dart';

WordBbox _box(int line, int x, int y, int w, int h) => WordBbox(
  lineNumber: line,
  suraNumber: 2,
  ayahNumber: 104,
  wordPosition: 0,
  minX: x,
  maxX: x + w,
  minY: y,
  maxY: y + h,
);

void main() {
  final tinyMark = _box(11, 600, 1100, 14, 16);
  final header = _box(1, 40, 20, 600, 70);
  final roundel = _box(12, 60, 1180, 64, 62);

  test(
    'the roundel is the big round box, not a small mark or a wide header',
    () {
      expect(HifzWordMarks.roundelOf([tinyMark, roundel], null), roundel);
      expect(HifzWordMarks.roundelOf([roundel, tinyMark], null), roundel);
      expect(
        HifzWordMarks.roundelOf([header, tinyMark, roundel], null),
        roundel,
      );
    },
  );

  test('of two equal roundels, the one on the ayah\'s last line', () {
    final other = _box(5, 400, 500, 64, 62);
    final lastWord = WordBbox(
      lineNumber: 12,
      suraNumber: 2,
      ayahNumber: 104,
      wordPosition: 7,
      minX: 200,
      maxX: 300,
      minY: 1180,
      maxY: 1240,
    );
    expect(HifzWordMarks.roundelOf([other, roundel], lastWord), roundel);
  });

  test('with nothing round, the largest box; with nothing at all, none', () {
    final strip = _box(2, 0, 0, 100, 20);
    expect(HifzWordMarks.roundelOf([strip, header], null), header);
    expect(HifzWordMarks.roundelOf(const [], null), isNull);
    expect(HifzWordMarks.roundelOf(null, null), isNull);
  });
}
