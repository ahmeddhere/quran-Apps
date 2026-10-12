import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/presentation/hadith_provider.dart';

import 'support/fake_hadith_repository.dart';

void main() {
  const bukhari = HadithBook(
    id: 1,
    slug: 'bukhari',
    nameAr: 'صحيح البخاري',
    nameEn: 'Sahih al-Bukhari',
    sortOrder: 1,
  );
  const revelation = HadithChapter(
    id: 10,
    bookId: 1,
    chapterNumber: 1,
    titleAr: null,
    titleEn: 'Revelation',
  );
  const hadith1 = Hadith(
    id: 100,
    bookId: 1,
    chapterId: 10,
    hadithNumber: 1,
    reference: 'Sahih al-Bukhari 1',
    inBookReference: 'Book 1, Hadith 1',
    narrator: "'Umar bin Al-Khattab",
    arabicText: 'إنما الأعمال بالنيات',
    translationText: 'Actions are judged by intentions.',
    grade: null,
  );

  late FakeHadithRepository repository;
  late HadithProvider provider;

  setUp(() {
    repository = FakeHadithRepository(
      books: const [bukhari],
      chapters: const [revelation],
      hadiths: const [hadith1],
    );
    provider = HadithProvider(repository, books: const [bukhari]);
  });

  test('books is seeded from the constructor, not fetched again', () {
    expect(provider.books, [bukhari]);
  });

  test('chaptersFor delegates to the repository, scoped to the book', () async {
    final chapters = await provider.chaptersFor(bukhari);
    expect(chapters, [revelation]);
  });

  test(
    'hadithsFor delegates to the repository, scoped to the chapter',
    () async {
      final hadiths = await provider.hadithsFor(revelation);
      expect(hadiths, [hadith1]);
    },
  );

  test('getHadith returns the matching hadith or null', () async {
    expect((await provider.getHadith(100))?.id, 100);
    expect(await provider.getHadith(999), isNull);
  });

  test(
    'relatedNarrations delegates to the repository, excluding itself',
    () async {
      const variantB = Hadith(
        id: 101,
        bookId: 1,
        chapterId: 10,
        hadithNumber: 1,
        reference: 'Sahih al-Bukhari 1b',
        inBookReference: 'Book 1, Hadith 2',
        narrator: 'Someone else',
        arabicText: 'نص آخر',
        translationText: null,
        grade: null,
      );
      repository = FakeHadithRepository(
        books: const [bukhari],
        chapters: const [revelation],
        hadiths: const [hadith1, variantB],
      );
      provider = HadithProvider(repository, books: const [bukhari]);

      final related = await provider.relatedNarrations(hadith1);
      expect(related, [variantB]);
    },
  );

  test('relatedNarrations is empty when hadithNumber is null', () async {
    const noNumber = Hadith(
      id: 200,
      bookId: 1,
      chapterId: 10,
      hadithNumber: null,
      reference: 'Sahih al-Bukhari 200',
      inBookReference: null,
      narrator: null,
      arabicText: 'نص',
      translationText: null,
      grade: null,
    );
    final related = await provider.relatedNarrations(noNumber);
    expect(related, isEmpty);
  });

  test('search matches English translation text', () async {
    final results = await provider.search('intentions');
    expect(results, [hadith1]);
  });

  test('search matches Arabic text', () async {
    final results = await provider.search('بالنيات');
    expect(results, [hadith1]);
  });

  test('search returns nothing for a non-matching query', () async {
    final results = await provider.search('nonexistent');
    expect(results, isEmpty);
  });

  test('showTranslation defaults to off and toggles, notifying listeners', () {
    expect(provider.showTranslation, isFalse);

    var notified = 0;
    provider.addListener(() => notified++);

    provider.toggleShowTranslation();
    expect(provider.showTranslation, isTrue);
    expect(notified, 1);

    provider.toggleShowTranslation();
    expect(provider.showTranslation, isFalse);
    expect(notified, 2);
  });
}
