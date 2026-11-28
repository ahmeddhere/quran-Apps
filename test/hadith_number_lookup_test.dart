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

  test('every number of a joined entry is shown, in the stored order', () async {
    // Straight from the table: the first of the edition's HadethNumbers is
    // hadith_number, the rest in_book_reference.
    final rows = await db.rawQuery(
      'SELECT id, hadith_number, in_book_reference FROM hadith '
      'WHERE in_book_reference IS NOT NULL',
    );
    expect(rows, isNotEmpty);
    final byId = {
      for (final list in hadithsBySlug.values)
        for (final h in list) h.id: h,
    };
    for (final row in rows) {
      final hadith = byId[row['id']! as int]!;
      final stored = [
        row['hadith_number']! as int,
        for (final n in (row['in_book_reference']! as String).split(','))
          int.parse(n),
      ];
      expect(hadith.hadithNumbers, stored, reason: '${hadith.hadithKey}');
      expect(hadith.numberLabel(), stored.join('، '));
    }
  });

  test('Bukhari 3993 and 3994, joined in the edition, show both', () {
    final hadiths = hadithsBySlug['bukhari']!;
    final joined = hadiths.singleWhere((h) => h.hadithKey == 'bukhari:3993');
    expect(joined.hadithNumbers, [3993, 3994]);
    expect(joined.citation, 'Sahih al-Bukhari 3993, 3994');
    // 3994 has no entry of its own: it opens the one it is joined into.
    for (final number in [3993, 3994]) {
      final target = resolveHadithNumber(
        hadiths,
        number,
        currentChapterId: joined.chapterId,
      );
      expect(hadiths[target.index!].id, joined.id, reason: '$number');
    }
  });

  test('every stored number in every book opens an entry carrying it', () {
    for (final book in books) {
      final hadiths = hadithsBySlug[book.slug]!;
      final all = {for (final h in hadiths) ...h.hadithNumbers};
      for (final number in all) {
        final carrier = hadiths.firstWhere((h) => h.hasNumber(number));
        final target = resolveHadithNumber(
          hadiths,
          number,
          currentChapterId: carrier.chapterId,
        );
        expect(target.matches, isNotEmpty, reason: '${book.slug} $number');
        for (final i in target.matches) {
          expect(hadiths[i].hasNumber(number), isTrue);
        }
      }
    }
  });

  test('searching a joined number finds its entry', () async {
    final hits = await repository.searchByNumber(3994);
    expect(hits.map((h) => h.hadithKey), contains('bukhari:3993'));
    for (final h in hits) {
      expect(h.hasNumber(3994), isTrue);
    }
  });

  test('a number opens that number, not that position in the book', () {
    // The original bug: position 137 in Sahih Muslim is "Sahih Muslim 71".
    expect(
      resolved('muslim', 137, chapterNumber: 1)?.reference,
      startsWith('Sahih Muslim 137'),
    );
    expect(
      resolved('darimi', 650, chapterNumber: 1)?.reference,
      'Sunan ad-Darimi 650',
    );
    expect(
      resolved('darimi', 1, chapterNumber: 1)?.reference,
      'Sunan ad-Darimi 1',
    );
    expect(
      resolved('bukhari', 7000, chapterNumber: 1)?.reference,
      'Sahih al-Bukhari 7000',
    );
  });

  test('a number the edition prints once opens that one', () {
    expect(
      resolved('muslim', 421, chapterNumber: 4)?.reference,
      'Sahih Muslim 421',
    );
  });

  test('a number repeated per chapter prefers the chapter being read', () {
    // Sahih Muslim's 715 is printed in chapters 6, 17, 22 and 33.
    for (final number in [6, 17, 22, 33]) {
      final hit = resolved('muslim', 715, chapterNumber: number);
      expect(hit?.hadithNumber, 715);
      expect(hit?.chapterId, chapterIdOf('muslim', number));
    }
  });

  test('a number in several other chapters is left for the reader to pick', () {
    final muslim = hadithsBySlug['muslim']!;
    final fromChapter1 = resolveHadithNumber(
      muslim,
      715,
      currentChapterId: chapterIdOf('muslim', 1),
    );
    expect(fromChapter1.isAmbiguous, isTrue);
    expect(fromChapter1.matches, hasLength(18));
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
