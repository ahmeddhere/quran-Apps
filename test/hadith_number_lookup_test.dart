// "Go to hadith N" (resolveHadithNumber), exercised against the real bundled
// assets/quran_app.db — the numbering quirks it exists for (lettered variants,
// per-chapter restarts, a book starting at 650) only exist in the real data.
//
// Runs outside `testWidgets` for the same reason hadith_repository_test.dart
// does: sqflite's real I/O never completes inside a FakeAsync zone.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/hadith/data/hadith_database_data_source.dart';
import 'package:quran_app/features/hadith/data/hadith_repository_impl.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/presentation/hadith_number_lookup.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late HadithRepositoryImpl repository;
  late List<HadithBook> books;
  final hadithsBySlug = <String, List<Hadith>>{};
  final chaptersBySlug = <String, List<HadithChapter>>{};

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = await databaseFactory.openDatabase(
      File('assets/quran_app.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    repository = HadithRepositoryImpl(HadithDatabaseDataSource(db));
    books = await repository.getBooks();
    for (final book in books) {
      hadithsBySlug[book.slug] = await repository.getHadithsForBook(book.id);
      chaptersBySlug[book.slug] = await repository.getChapters(book.id);
    }
  });

  tearDownAll(() async => db.close());

  int chapterIdOf(String slug, int chapterNumber) => chaptersBySlug[slug]!
      .firstWhere((c) => c.chapterNumber == chapterNumber)
      .id;

  Hadith? resolved(String slug, int number, {required int chapterNumber}) {
    final hadiths = hadithsBySlug[slug]!;
    final target = resolveHadithNumber(
      hadiths,
      number,
      currentChapterId: chapterIdOf(slug, chapterNumber),
    );
    return target.index == null ? null : hadiths[target.index!];
  }

  test('every number in every book resolves to a hadith carrying it', () {
    for (final book in books) {
      final hadiths = hadithsBySlug[book.slug]!;
      final numbers = {for (final h in hadiths) ?h.hadithNumber};
      for (final number in numbers) {
        // From the chapter of its first occurrence: always resolvable.
        final first = hadiths.firstWhere((h) => h.hadithNumber == number);
        final target = resolveHadithNumber(
          hadiths,
          number,
          currentChapterId: first.chapterId,
        );
        expect(target.index, isNotNull, reason: '${book.slug} $number');
        final hit = hadiths[target.index!];
        expect(hit.hadithNumber, number, reason: '${book.slug} $number');
        expect(hit.bookId, book.id);
        expect(hit.id, first.id, reason: '${book.slug} $number');
      }
    }
  });

  test('a number opens that number, not that position in the book', () {
    // The original bug: position 137 in Sahih Muslim is "Sahih Muslim 71",
    // and position 1 in ad-Darimi is its hadith 650.
    expect(
      resolved('muslim', 137, chapterNumber: 1)?.reference,
      startsWith('Sahih Muslim 137'),
    );
    expect(
      resolved('darimi', 650, chapterNumber: 1)?.reference,
      'Sunan ad-Darimi Book 1, Hadith 650',
    );
    // ad-Darimi's own 1-649 live in its Introduction (Muqaddimah).
    expect(
      resolved('darimi', 1, chapterNumber: 1)?.reference,
      'Sunan ad-Darimi Book 0, Hadith 1',
    );
    expect(
      resolved('bukhari', 7000, chapterNumber: 1)?.reference,
      'Sahih al-Bukhari 7000',
    );
  });

  test('lettered variants open their first ("a") narration', () {
    expect(
      resolved('muslim', 421, chapterNumber: 4)?.reference,
      'Sahih Muslim 421a',
    );
  });

  test('a number repeated per chapter prefers the chapter being read', () {
    // Muwatta Malik restarts its numbering in (most) chapters.
    for (final chapter in chaptersBySlug['malik']!.take(10)) {
      final hit = resolved('malik', 1, chapterNumber: chapter.chapterNumber);
      final hasOwnOne = hadithsBySlug['malik']!.any(
        (h) => h.chapterId == chapter.id && h.hadithNumber == 1,
      );
      if (hasOwnOne) {
        expect(hit?.chapterId, chapter.id);
        expect(hit?.hadithNumber, 1);
      }
    }
    // Sahih Muslim's 715a-z spans chapters 6, 17, 22 and 33.
    expect(
      resolved('muslim', 715, chapterNumber: 17)?.reference,
      'Sahih Muslim 715d',
    );
    expect(
      resolved('muslim', 715, chapterNumber: 33)?.reference,
      'Sahih Muslim 715w',
    );
  });

  test('a number in several other chapters is left for the reader to pick', () {
    final malik = hadithsBySlug['malik']!;
    final chapterWithoutOne = chaptersBySlug['malik']!.firstWhere(
      (c) => !malik.any((h) => h.chapterId == c.id && h.hadithNumber == 1),
    );
    final target = resolveHadithNumber(
      malik,
      1,
      currentChapterId: chapterWithoutOne.id,
    );
    expect(target.isAmbiguous, isTrue);
    expect(target.matches.map((i) => malik[i].hadithNumber).toSet(), {1});

    final muslim = hadithsBySlug['muslim']!;
    final fromChapter1 = resolveHadithNumber(
      muslim,
      715,
      currentChapterId: chapterIdOf('muslim', 1),
    );
    expect(fromChapter1.isAmbiguous, isTrue);
    expect(fromChapter1.matches, hasLength(26));
  });

  test('a number held by one other chapter only is not ambiguous', () {
    // Reading Bukhari's last chapter, "1" still opens Bukhari 1: it only
    // exists in chapter 1, so there is nothing to choose between.
    final hadiths = hadithsBySlug['bukhari']!;
    final target = resolveHadithNumber(
      hadiths,
      1,
      currentChapterId: hadiths.last.chapterId,
    );
    expect(hadiths[target.index!].reference, 'Sahih al-Bukhari 1');
  });

  test(
    'a book reads chapter by chapter, so next/previous cross cleanly',
    () async {
      for (final book in books) {
        final order = {
          for (final c in chaptersBySlug[book.slug]!) c.id: c.chapterNumber,
        };
        final hadiths = hadithsBySlug[book.slug]!;
        for (var i = 1; i < hadiths.length; i++) {
          final prev = order[hadiths[i - 1].chapterId]!;
          final next = order[hadiths[i].chapterId]!;
          expect(next, greaterThanOrEqualTo(prev), reason: book.slug);
          expect(hadiths[i].id, greaterThan(hadiths[i - 1].id));
        }
        // Every chapter's own list is a contiguous run of the book's list.
        for (final chapter in chaptersBySlug[book.slug]!.take(5)) {
          final own = await repository.getHadiths(chapter.id);
          if (own.isEmpty) continue;
          final start = hadiths.indexWhere((h) => h.id == own.first.id);
          expect(
            hadiths.sublist(start, start + own.length).map((h) => h.id),
            own.map((h) => h.id),
          );
        }
      }
    },
  );
}
