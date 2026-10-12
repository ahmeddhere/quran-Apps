// Back-to-back Baabs that read identically — same number, same Arabic
// title — show as one card in the Baab list (see groupRepeatedBaabs).

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/hadith/domain/hadith_baab.dart';
import 'package:quran_app/features/hadith/presentation/hadith_baab_list_screen.dart';

HadithBaab _baab(int id, String? number, String title) => HadithBaab(
  id: id,
  chapterId: 1,
  baabNumber: number,
  titleAr: title,
  titleEn: null,
);

void main() {
  test('adjacent same-numbered, same-titled headings fold together', () {
    final groups = groupRepeatedBaabs([
      _baab(1, '131', 'باب الدعاء'),
      _baab(2, '132', 'باب نَوْعٌ آخَرُ'),
      _baab(3, '132', 'باب نَوْعٌ آخَرُ'),
      _baab(4, '133', 'باب الاستغفار'),
    ]);
    expect(
      [
        for (final g in groups) [for (final b in g) b.id],
      ],
      [
        [1],
        [2, 3],
        [4],
      ],
    );
  });

  test('untitled "باب" headings continue the titled Baab before them', () {
    // Jami` at-Tirmidhi, Kitab 48: "باب 132: باب فِي الاِسْتِعَاذَةِ" and
    // the untitled headings after it — then a new titled Baab.
    final groups = groupRepeatedBaabs([
      _baab(1, '132', 'باب فِي الاِسْتِعَاذَةِ'),
      _baab(2, '132', 'باب'),
      _baab(3, '132', 'باب'),
      _baab(4, '133', 'باب الدعاء'),
    ]);
    expect(
      [
        for (final g in groups) [for (final b in g) b.id],
      ],
      [
        [1, 2, 3],
        [4],
      ],
    );
  });

  test('untitled Baabs join the titled one before them, any number', () {
    // Sahih al-Bukhari, Kitab 1: Baab 1, then five untitled Baabs 2-6.
    final groups = groupRepeatedBaabs([
      _baab(1, '1', 'باب كَيْفَ كَانَ بَدْءُ الْوَحْىِ'),
      for (var i = 2; i <= 6; i++) _baab(i, '$i', 'باب'),
      _baab(7, '7', 'باب الإيمان'),
    ]);
    expect(
      [
        for (final g in groups) [for (final b in g) b.id],
      ],
      [
        [1, 2, 3, 4, 5, 6],
        [7],
      ],
    );
  });

  test('an untitled Baab before any titled one stays on its own', () {
    final groups = groupRepeatedBaabs([
      _baab(1, '1', 'باب'),
      _baab(2, '2', 'باب الطهور'),
    ]);
    expect(groups.length, 2);
  });

  test('the same title under another number, or not adjacent, stays apart', () {
    final groups = groupRepeatedBaabs([
      _baab(1, '1', 'باب مِنْهُ'),
      _baab(2, '2', 'باب مِنْهُ'),
      _baab(3, '3', 'باب الطهور'),
      _baab(4, '1', 'باب مِنْهُ'),
    ]);
    expect(groups.length, 4);
  });
}
