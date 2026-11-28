import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_baab.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/presentation/hadith_reader_pages.dart';

Hadith _hadith(int id, int chapterId, [int? baabId]) => Hadith(
  id: id,
  bookId: 1,
  chapterId: chapterId,
  baabId: baabId,
  hadithNumber: id,
  reference: '',
  inBookReference: '',
  narrator: '',
  arabicText: '',
  translationText: '',
  grade: null,
);

HadithChapter _chapter(int id) => HadithChapter(
  id: id,
  bookId: 1,
  chapterNumber: id,
  titleAr: 'كتاب $id',
  titleEn: 'Book $id',
);

HadithBaab _baab(int id, int chapterId, String? title) => HadithBaab(
  id: id,
  chapterId: chapterId,
  baabNumber: '$id',
  titleAr: title,
  titleEn: null,
);

/// The pages as short labels: `K` a Kitab's page, `B` a Baab's, `H` a
/// heading-only Baab's, a digit per hadith.
String _shape(HadithReaderPages pages) => [
  for (final page in pages.pages)
    switch (page) {
      HadithReaderHadithPage(:final hadithIndex) => '$hadithIndex',
      HadithReaderSectionPage(:final headingOnly, :final opensKitab) =>
        opensKitab ? 'K' : (headingOnly ? 'H' : 'B'),
    },
].join(' ');

void main() {
  final chapters = {1: _chapter(1), 2: _chapter(2)};

  test('a title page opens each Baab, then its hadith one per page', () {
    final pages = HadithReaderPages.build(
      hadiths: [
        _hadith(1, 1, 10),
        _hadith(2, 1, 10),
        _hadith(3, 1, 11),
        _hadith(4, 2, 20),
      ],
      chaptersById: chapters,
      baabsByChapter: {
        1: [_baab(10, 1, 'باب أ'), _baab(11, 1, 'باب ب')],
        2: [_baab(20, 2, 'باب ج')],
      },
    );
    // Kitab and Baab each on a page of their own.
    expect(_shape(pages), 'K B 0 1 B 2 K B 3');
    expect(pages.pageOfHadith, [2, 3, 5, 8]);
    // A title page stands for the hadith it leads into.
    expect(pages.hadithIndexAt(4), 2);
    expect(pages.hadithIndexAt(0), 0);
    // Opening a Kitab's first Baab lands on the Kitab's page; any later
    // Baab on its own page.
    expect(pages.sectionStartPage(0), 0);
    expect(pages.sectionStartPage(3), 6);
    expect(pages.sectionStartPage(2), 4);
    expect(pages.sectionStartPage(1), 3);
  });

  test('an untitled Baab continues the one before it, with no page', () {
    final pages = HadithReaderPages.build(
      hadiths: [_hadith(1, 1, 10), _hadith(2, 1, 11)],
      chaptersById: chapters,
      baabsByChapter: {
        1: [_baab(10, 1, 'باب أ'), _baab(11, 1, 'باب')],
      },
    );
    expect(_shape(pages), 'K B 0 1');
  });

  test('a heading-only Baab keeps its page in its place', () {
    final pages = HadithReaderPages.build(
      hadiths: [_hadith(1, 1, 10), _hadith(2, 1, 12)],
      chaptersById: chapters,
      baabsByChapter: {
        1: [
          _baab(10, 1, 'باب أ'),
          _baab(11, 1, 'باب بلا حديث'),
          _baab(12, 1, 'باب ج'),
          _baab(13, 1, 'باب آخر بلا حديث'),
        ],
      },
    );
    expect(_shape(pages), 'K B 0 H B 1 H');
    // Opening a section lands on its own title page, past the heading-only
    // one before it.
    expect(pages.sectionStartPage(1), 4);
  });

  test('a Kitab with no Baabs opens on its own title page', () {
    final pages = HadithReaderPages.build(
      hadiths: [_hadith(1, 1), _hadith(2, 1), _hadith(3, 2)],
      chaptersById: chapters,
      baabsByChapter: {1: const [], 2: const []},
    );
    expect(_shape(pages), 'K 0 1 K 2');
    expect(pages.sectionStartPage(2), 3);
  });

  test('hadith before the first Baab sit under the Kitab page', () {
    final pages = HadithReaderPages.build(
      hadiths: [_hadith(1, 1), _hadith(2, 1, 10)],
      chaptersById: chapters,
      baabsByChapter: {
        1: [_baab(10, 1, 'باب أ')],
      },
    );
    expect(_shape(pages), 'K 0 B 1');
  });
}
