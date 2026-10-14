// The rules of reciting one ayah from memory in an AI-listened Subac session:
// a word appears only once said right; a wrong, missed or close word stays
// hidden under a red / yellow cover; mistakes earn a second try; still-wrong
// words after it are shown as a hint for one last try.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/hifz/domain/hifz_lesson.dart';
import 'package:quran_app/features/hifz/domain/hifz_word.dart';
import 'package:quran_app/features/subac/domain/subac_recall.dart';

const _c = HifzWordStatus.correct;
const _u = HifzWordStatus.unclear;
const _w = HifzWordStatus.wrong;
const _p = HifzWordStatus.pending;

void main() {
  final words = [
    for (var i = 0; i < 4; i++)
      HifzWord(
        index: i,
        display: 'w$i',
        letters: 'ب',
        surah: 2,
        ayah: 5,
        position: i + 1,
      ),
  ];
  SubacRecall recall() => SubacRecall(const AyahPosition(2, 5), words);
  List<HifzWordResult> said(List<HifzWordStatus> s) => [
    for (var i = 0; i < words.length; i++) HifzWordResult(words[i], s[i]),
  ];

  test('nothing shows before a word is said; a right word shows at once', () {
    final r = recall()..beginTry();
    expect([for (var i = 0; i < 4; i++) r.isShown(i)], everyElement(isFalse));
    r.hear(said([_c, _p, _p, _p]));
    expect(r.isShown(0), isTrue);
    expect(r.markOf(0), _c);
    expect(r.isShown(1), isFalse);
  });

  test('a wrong or close word stays hidden, only its colour shows', () {
    final r = recall()..beginTry();
    r.hear(said([_c, _w, _u, _p]));
    expect(r.isShown(1), isFalse, reason: 'the wrong word is never shown');
    expect(r.markOf(1), _w);
    expect(r.isShown(2), isFalse);
    expect(r.markOf(2), _u);
    expect(r.markOf(3), isNull);
  });

  test('all right on the first try: done, green ring', () {
    final r = recall()..beginTry();
    expect(r.endTry(said([_c, _c, _c, _c])), isFalse);
    r.settled = true;
    expect(r.grade, SubacRecallGrade.good);
    expect(r.ring, HifzAyahGrade.good);
  });

  test('a mistake earns a second try; fixed there: yellow ring, no hint', () {
    final r = recall()..beginTry();
    expect(r.endTry(said([_c, _w, _c, _p])), isTrue);
    // Between tries the words to fix keep their colour under the cover.
    expect(r.markOf(1), _w);
    expect(r.markOf(3), HifzWordStatus.missed);
    expect(r.isShown(0), isTrue, reason: 'a right word stays shown');

    expect(r.endTry(said([_c, _c, _c, _c])), isFalse);
    expect(r.hinted, isEmpty);
    r.settled = true;
    expect(r.grade, SubacRecallGrade.fixed);
  });

  test('a close word still close on the second try is accepted', () {
    final r = recall()..beginTry();
    expect(
      r.endTry(said([_c, _u, _c, _c])),
      isTrue,
      reason: 'close needs fixing too',
    );
    expect(r.endTry(said([_c, _u, _c, _c])), isFalse);
    expect(r.hinted, isEmpty);
    r.settled = true;
    expect(r.grade, SubacRecallGrade.fixed);
  });

  test(
    'still wrong after the second try: shown as a hint, one last try, red ring',
    () {
      final r = recall()..beginTry();
      expect(r.endTry(said([_c, _w, _w, _c])), isTrue);
      expect(
        r.endTry(said([_c, _c, _w, _c])),
        isTrue,
        reason: 'a last try after the hint',
      );
      expect(r.hinted, {2});
      expect(r.isShown(2), isTrue, reason: 'the hint shows the word');
      expect(
        r.markOf(2),
        _w,
        reason: 'in red, so the reader knows they needed it',
      );
      expect(r.isShown(1), isTrue, reason: 'fixed on the second try');

      expect(
        r.endTry(said([_c, _c, _c, _c])),
        isFalse,
        reason: 'three tries at most',
      );
      r.settled = true;
      expect(r.grade, SubacRecallGrade.hinted);
      expect(r.ring, HifzAyahGrade.weak);
    },
  );

  test('second try: a word not yet said shows no colour; one said right turns '
      'green at once and its old red is gone', () {
    final r = recall()..beginTry();
    r.endTry(said([_c, _w, _u, _p]));
    // Between tries the words to fix keep last try's colours.
    expect(r.markOf(1), _w);
    expect(r.markOf(2), _u);
    expect(r.markOf(3), HifzWordStatus.missed);

    r.beginTry();
    for (final i in [1, 2, 3]) {
      expect(r.markOf(i), isNull, reason: 'word $i not reached this try');
      expect(r.isShown(i), isFalse);
    }
    expect(r.markOf(0), _c, reason: 'a right word stays green');

    // Said right now: green and shown, even while later words are unreached.
    r.hear(said([_c, _c, _p, _p]));
    expect(r.markOf(1), _c);
    expect(r.isShown(1), isTrue);
    expect(r.markOf(2), isNull);
    expect(r.markOf(3), isNull);

    // Said wrong again this try: red, still hidden.
    r.hear(said([_c, _c, _w, _p]));
    expect(r.markOf(2), _w);
    expect(r.isShown(2), isFalse);
  });

  test('once settled every word shows', () {
    final r = recall()..beginTry();
    r.endTry(said([_c, _p, _p, _p]));
    r.settled = true;
    expect([for (var i = 0; i < 4; i++) r.isShown(i)], everyElement(isTrue));
  });
}
