// A reader who slips goes back and says it again — the word, the phrase or
// the ayah from its start — and the correction counts, in the same try: the
// matcher jumps back to the word said again, and the slip is forgotten
// rather than read as the words that follow.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/hifz/domain/hifz_word.dart';
import 'package:quran_app/features/hifz/domain/recitation_matcher.dart';

const right = HifzWordStatus.correct;
const pending = HifzWordStatus.pending;

List<HifzWord> _words(String ayah) {
  final texts = ayah.split(' ');
  return [
    for (var i = 0; i < texts.length; i++)
      HifzWord(
        index: i,
        display: texts[i],
        letters: hifzLetters(texts[i]),
        surah: 2,
        ayah: 256,
        position: i + 1,
      ),
  ];
}

void main() {
  final ayah = _words('لا إكراه في الدين قد تبين الرشد من الغي');
  List<HifzWordStatus> heard(String said, [List<HifzWord>? words]) =>
      (RecitationMatcher(
        words ?? ayah,
      )..update(said)).results().map((r) => r.status).toList();

  test('straight through, all right', () {
    expect(heard('لا إكراه في الدين قد تبين الرشد من الغي'), [
      for (var i = 0; i < 9; i++) right,
    ]);
  });

  test('a slip shows as wrong until it is said again', () {
    expect(heard('لا إكراه في السماء'), [
      right,
      right,
      right,
      isNot(right),
      pending,
      pending,
      pending,
      pending,
      pending,
    ]);
  });

  final fixed = [
    right,
    right,
    right,
    right,
    pending,
    pending,
    pending,
    pending,
    pending,
  ];

  test('the word said again counts', () {
    expect(heard('لا إكراه في الدنيا الدين'), fixed);
    expect(heard('لا إكراه في السماء الدين'), fixed);
  });

  test('back to the phrase, or the ayah, from its start', () {
    expect(heard('لا إكراه في الدنيا في الدين'), fixed);
    expect(heard('لا إكراه في الدنيا لا إكراه في الدين'), fixed);
  });

  test('gone on a word before going back, the fix still counts', () {
    expect(heard('لا إكراه في الدنيا قد تبين في الدين'), fixed);
  });

  test('corrected, the rest reads right too', () {
    expect(heard('لا إكراه في الدنيا الدين قد تبين الرشد من الغي'), [
      for (var i = 0; i < 9; i++) right,
    ]);
  });

  test('a word that comes again in the ayah is not taken for a jump', () {
    final nas = _words('قل أعوذ برب الناس ملك الناس إله الناس');
    expect(heard('قل أعوذ برب الناس ملك الناس إله الناس', nas), [
      for (var i = 0; i < 8; i++) right,
    ]);
    expect(heard('قل أعوذ برب الناس ملك الناس', nas), [
      right,
      right,
      right,
      right,
      right,
      right,
      pending,
      pending,
    ]);
  });
}
