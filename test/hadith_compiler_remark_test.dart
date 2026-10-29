// splitCompilerRemark: the text sunnah.com prints after a hadith is the
// narration until the compiler's own formula opens a sentence ("قال أبو
// عيسى", "قال أبو داود", …); only that confirmed remark is taken out of the
// hadith. Examples are real `sunnah_hadith_text.arabic_after` values.

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/hadith/domain/hadith_scholarly.dart';

void main() {
  test("at-Tirmidhi: the narrator's addition stays, his remark is split", () {
    const after =
        'قَالَ هَنَّادٌ فِي حَدِيثِهِ ‏"‏ إِلاَّ بِطُهُورٍ ‏"‏ ‏.‏ '
        'قَالَ أَبُو عِيسَى هَذَا الْحَدِيثُ أَصَحُّ شَيْءٍ';
    final tail = splitCompilerRemark(after, 'tirmidhi');
    expect(tail.narration, startsWith('قَالَ هَنَّادٌ'));
    expect(tail.narration, isNot(contains('عِيسَى')));
    expect(tail.compilerRemark, startsWith('قَالَ أَبُو عِيسَى'));
    expect('${tail.narration} ${tail.compilerRemark}', after.trim());
  });

  test('a remark that opens the text leaves no narration', () {
    final tail = splitCompilerRemark(
      'قَالَ أَبُو عِيسَى هَذَا حَدِيثٌ حَسَنٌ صَحِيحٌ ‏.‏',
      'tirmidhi',
    );
    expect(tail.narration, isNull);
    expect(tail.compilerRemark, startsWith('قَالَ أَبُو عِيسَى'));
  });

  test("al-Bukhari: 'Aisha's closing words are narration, kept whole", () {
    const after =
        'قَالَتْ عَائِشَةُ رضى الله عنها وَلَقَدْ رَأَيْتُهُ يَنْزِلُ '
        'عَلَيْهِ الْوَحْىُ فِي الْيَوْمِ الشَّدِيدِ الْبَرْدِ';
    final tail = splitCompilerRemark(after, 'bukhari');
    expect(tail.narration, after);
    expect(tail.compilerRemark, isNull);
  });

  test("another compiler's formula is not this book's compiler", () {
    // "قال أبو عيسى" is at-Tirmidhi; in Abu Dawud it confirms nothing.
    const after = 'قَالَ أَبُو عِيسَى هَذَا حَدِيثٌ حَسَنٌ';
    final tail = splitCompilerRemark(after, 'abudawud');
    expect(tail.narration, after);
    expect(tail.compilerRemark, isNull);
  });

  test('mid-sentence the formula is not a remark', () {
    const after = 'فَقَالَ لَهُ رَجُلٌ قَالَ أَبُو دَاوُدَ';
    expect(splitCompilerRemark(after, 'abudawud').compilerRemark, isNull);
  });

  test('Muslim and Malik have no confirmed formula: all narration', () {
    const after = 'قَالَ أَبُو إِسْحَاقَ حَدَّثَنَا';
    expect(splitCompilerRemark(after, 'muslim').narration, after);
    expect(splitCompilerRemark(after, 'malik').narration, after);
  });

  test('nothing stored, nothing split', () {
    final tail = splitCompilerRemark(null, 'tirmidhi');
    expect(tail.narration, isNull);
    expect(tail.compilerRemark, isNull);
  });
}
