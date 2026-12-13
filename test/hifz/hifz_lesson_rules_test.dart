import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/hifz/domain/hifz_lesson.dart';
import 'package:quran_app/features/hifz/domain/hifz_word.dart';

HifzWord _w(int i, {bool optional = false}) => HifzWord(
  index: i,
  display: 'w$i',
  letters: 'ب',
  surah: 1,
  ayah: 1,
  optional: optional,
);

List<HifzWordResult> _results(
  List<HifzWordStatus> s, {
  int optionalFirst = 0,
}) => [
  for (var i = 0; i < s.length; i++)
    HifzWordResult(_w(i, optional: i < optionalFirst), s[i]),
];

void main() {
  const c = HifzWordStatus.correct,
      u = HifzWordStatus.unclear,
      m = HifzWordStatus.missed;
  const p = HifzWordStatus.pending, cur = HifzWordStatus.current;

  test('passes at 80% green, fails below', () {
    expect(HifzLessonRules.passed(_results([c, c, c, c, u])), isTrue); // 4/5
    expect(HifzLessonRules.passed(_results([c, c, c, u, m])), isFalse); // 3/5
  });

  test('an optional basmala does not count either way', () {
    final r = _results([
      HifzWordStatus.skippedOptional,
      HifzWordStatus.skippedOptional,
      c,
      c,
    ], optionalFirst: 2);
    expect(HifzLessonRules.score(r), 1);
  });

  test('words never reached count as missed when the turn ends', () {
    final r = HifzLessonRules.finalize(_results([c, cur, p]));
    expect(r.map((x) => x.status), [c, m, m]);
    expect(HifzLessonRules.passed(r), isFalse);
  });

  test('the turn can end early only once the last word is reached', () {
    expect(HifzLessonRules.reachedEnd(_results([c, c, cur])), isFalse);
    expect(HifzLessonRules.reachedEnd(_results([c, m, c])), isTrue);
  });

  test('an ayah is finished when passed or after three tries', () {
    final a = HifzAyahProgress(const AyahPosition(1, 1), [_w(0)]);
    expect(a.finished, isFalse);
    a.tries = HifzLessonRules.maxTries;
    expect(a.finished, isTrue);
    final b = HifzAyahProgress(const AyahPosition(1, 2), [_w(0)])
      ..passed = true;
    expect(b.finished, isTrue);
  });

  test('grade: none until settled, then good, retried or weak', () {
    final a = HifzAyahProgress(const AyahPosition(1, 1), [_w(0)])
      ..tries = 1
      ..passed = true;
    expect(a.grade, isNull);
    a.settled = true;
    expect(a.grade, HifzAyahGrade.good);
    a.hadWeakTry = true;
    expect(a.grade, HifzAyahGrade.retried);
    a.passed = false;
    expect(a.grade, HifzAyahGrade.weak);
  });
}
