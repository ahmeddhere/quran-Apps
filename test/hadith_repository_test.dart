// The Hadith repository, exercised against the real bundled assets/quran_app.db
// — the same approach bookmark_repository_test.dart uses for assets/quran_app.db.
//
// This runs outside `testWidgets` on purpose. sqflite does real I/O, which a
// widget test's FakeAsync zone would never let complete.

// The search index is built once per run (~20 s), so the suite gets time.
@Timeout(Duration(minutes: 5))
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/utils/arabic_text.dart';
import 'package:quran_app/features/hadith/data/hadith_database_data_source.dart';
import 'package:quran_app/features/hadith/data/hadith_repository_impl.dart';
import 'package:quran_app/features/hadith/presentation/hadith_baab_list_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late HadithDatabaseDataSource dataSource;
  late HadithRepositoryImpl repository;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = await databaseFactory.openDatabase(
      File('assets/quran_app.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    dataSource = HadithDatabaseDataSource(db);
    repository = HadithRepositoryImpl(dataSource);
    // Build the search index here, not inside the first search test.
    await repository.search('warm');
  });

  tearDownAll(() async => db.close());

  test('getBooks returns the books in sort order', () async {
    final books = await repository.getBooks();

    expect(books, isNotEmpty);
    expect(books.map((b) => b.slug), contains('bukhari'));
    for (var i = 1; i < books.length; i++) {
      expect(books[i].sortOrder, greaterThan(books[i - 1].sortOrder));
    }
  });

  test(
    'getChapters returns a book\'s chapters in chapter-number order',
    () async {
      final books = await repository.getBooks();
      final bukhari = books.firstWhere((b) => b.slug == 'bukhari');

      final chapters = await repository.getChapters(bukhari.id);

      expect(chapters, isNotEmpty);
      expect(chapters.every((c) => c.bookId == bukhari.id), isTrue);
      for (var i = 1; i < chapters.length; i++) {
        expect(
          chapters[i].chapterNumber,
          greaterThan(chapters[i - 1].chapterNumber),
        );
      }
    },
  );

  test(
    'getHadiths returns hadiths belonging to that chapter, with Arabic text',
    () async {
      final books = await repository.getBooks();
      final bukhari = books.firstWhere((b) => b.slug == 'bukhari');
      final chapters = await repository.getChapters(bukhari.id);
      final firstChapter = chapters.first;

      final hadiths = await repository.getHadiths(firstChapter.id);

      expect(hadiths, isNotEmpty);
      for (final hadith in hadiths) {
        expect(hadith.chapterId, firstChapter.id);
        expect(hadith.bookId, bukhari.id);
        expect(hadith.arabicText, isNotEmpty);
        expect(hadith.reference, isNotEmpty);
      }
    },
  );

  test(
    'getHadith returns a single hadith by id, or null for an unknown id',
    () async {
      final books = await repository.getBooks();
      final bukhari = books.firstWhere((b) => b.slug == 'bukhari');
      final chapters = await repository.getChapters(bukhari.id);
      final hadiths = await repository.getHadiths(chapters.first.id);
      final first = hadiths.first;

      final found = await repository.getHadith(first.id);
      expect(found?.id, first.id);

      final missing = await repository.getHadith(-1);
      expect(missing, isNull);
    },
  );

  test('search matches English text case-insensitively', () async {
    final results = await repository.search('intentions');

    expect(results, isNotEmpty);
    expect(
      results.every(
        (h) => (h.translationText ?? '').toLowerCase().contains('intentions'),
      ),
      isTrue,
    );
  });

  test('search matches Arabic text typed without diacritics', () async {
    // "بالنيات" in the fully-vocalized source text — a plain, unvocalized
    // query still has to find it (see ArabicText.normalize).
    final results = await repository.search('بالنيات');

    expect(results, isNotEmpty);
  });

  test('search returns nothing for a query that matches nothing', () async {
    final results = await repository.search('zzzzznonexistentzzzzz');
    expect(results, isEmpty);
  });

  test('search returns nothing for an empty/blank query', () async {
    expect(await repository.search(''), isEmpty);
    expect(await repository.search('   '), isEmpty);
  });

  test(
    'some hadiths carry a sanad (chain) text split from arabicText',
    () async {
      final books = await repository.getBooks();
      final bukhari = books.firstWhere((b) => b.slug == 'bukhari');
      final chapters = await repository.getChapters(bukhari.id);
      final hadiths = await repository.getHadiths(chapters.first.id);

      final withSanad = hadiths.where((h) => h.sanadText != null);
      expect(withSanad, isNotEmpty);
      for (final hadith in withSanad) {
        expect(hadith.arabicText, contains(hadith.sanadText!));
      }
    },
  );

  test('getRelatedNarrations is empty for a hadith with no variants', () async {
    final books = await repository.getBooks();
    final bukhari = books.firstWhere((b) => b.slug == 'bukhari');
    final chapters = await repository.getChapters(bukhari.id);
    final hadiths = await repository.getHadiths(chapters.first.id);
    final first = hadiths.first;

    final related = await repository.getRelatedNarrations(first);
    expect(related, isEmpty);
  });

  test(
    'a minority of Abu Dawud hadiths carry the compiler\'s own note',
    () async {
      final books = await repository.getBooks();
      final abudawud = books.firstWhere((b) => b.slug == 'abudawud');
      final chapters = await repository.getChapters(abudawud.id);

      var found = false;
      for (final chapter in chapters) {
        final hadiths = await repository.getHadiths(chapter.id);
        if (hadiths.any((h) => h.note != null)) {
          found = true;
          break;
        }
      }
      expect(found, isTrue);
    },
  );

  test('Kitabs are numbered 1..n in page order, in every book', () async {
    for (final book in await repository.getBooks()) {
      final chapters = await repository.getChapters(book.id);
      expect(chapters, isNotEmpty, reason: book.slug);
      expect(
        [for (final c in chapters) c.chapterNumber],
        [for (var i = 1; i <= chapters.length; i++) i],
        reason: book.slug,
      );
      expect(chapters.first.numberLabel, '1', reason: book.slug);
    }
  });

  test(
    'Baabs belong to their Kitab, and so do the hadith under them',
    () async {
      final books = await repository.getBooks();
      final bukhari = books.firstWhere((b) => b.slug == 'bukhari');
      // Kitab 2 is كتاب الإيمان; Kitab 1 holds only the opening Baab.
      final iman = (await repository.getChapters(bukhari.id))[1];

      final baabs = await repository.getBaabs(iman.id);
      expect(baabs, isNotEmpty);
      expect(baabs.every((b) => b.chapterId == iman.id), isTrue);

      final baabIds = {for (final b in baabs) b.id};
      final hadiths = await repository.getHadiths(iman.id);
      expect(hadiths, isNotEmpty);
      expect(
        hadiths
            .where((h) => h.baabId != null)
            .every((h) => baabIds.contains(h.baabId)),
        isTrue,
      );
    },
  );

  test(
    'every Baab sits in a Kitab of its own book, in reading order',
    () async {
      for (final book in await repository.getBooks()) {
        for (final chapter in await repository.getChapters(book.id)) {
          final baabs = await repository.getBaabs(chapter.id);
          expect(baabs.every((b) => b.chapterId == chapter.id), isTrue);
          final ids = [for (final b in baabs) b.id];
          expect(ids, [...ids]..sort(), reason: '${book.slug} ${chapter.id}');
        }
      }
    },
  );

  test('displayed numbers are the databases own', () async {
    final books = await repository.getBooks();
    expect(
      [for (final b in books) b.sortOrder],
      [for (var n = 1; n <= 10; n++) n],
    );

    final muslim = books.firstWhere((b) => b.slug == 'muslim');
    final hadiths = await repository.getHadithsForBook(muslim.id);
    // The edition's own number, no letters: "Sahih Muslim 8".
    final h8 = hadiths.firstWhere((h) => h.hadithNumber == 8);
    expect(h8.reference, 'Sahih Muslim 8');
    expect(h8.hadithKey, 'muslim:8');
    final baab = (await repository.getBaabs(
      h8.chapterId,
    )).firstWhere((b) => b.id == h8.baabId);
    expect(baab.chapterId, h8.chapterId);
  });

  test('narrator and Baab search read the real data', () async {
    final narrated = await repository.searchNarrators('أبي هريرة');
    expect(narrated, isNotEmpty);
    expect(
      narrated.every(
        (h) => ArabicText.normalize(
          '${h.narrator ?? ''} ${h.sanadText ?? h.arabicText}',
        ).contains(ArabicText.normalize('أبي هريرة')),
      ),
      isTrue,
    );

    final baabs = await repository.searchBaabs('بدء الوحى');
    expect(baabs, isNotEmpty);
    for (final match in baabs) {
      expect(match.baab.chapterId, match.chapter.id);
      // Only Baabs that have hadith to open.
      final hadiths = await repository.getHadiths(match.chapter.id);
      expect(hadiths.any((h) => h.baabId == match.baab.id), isTrue);
    }
  });

  test('repeated Baab headings group without losing any Baab', () async {
    final books = await repository.getBooks();
    final tirmidhi = books.firstWhere((b) => b.slug == 'tirmidhi');
    for (final chapter in await repository.getChapters(tirmidhi.id)) {
      final baabs = await repository.getBaabs(chapter.id);
      final groups = groupRepeatedBaabs(baabs);
      expect(
        groups.fold<int>(0, (n, g) => n + g.length),
        baabs.length,
        reason: 'Kitab ${chapter.chapterNumber}',
      );
    }
  });

  test('getDailyHadith picks a stable short hadith per index', () async {
    final today = await repository.getDailyHadith(20000);
    final again = await repository.getDailyHadith(20000);
    final tomorrow = await repository.getDailyHadith(20001);

    expect(today, isNotNull);
    expect(again!.id, today!.id);
    expect(tomorrow!.id, isNot(today.id));
    for (final hadith in [today, tomorrow]) {
      expect(hadith.sanadText, isNotNull);
    }
  });

  test('getDailyHadith with a bookId stays inside that book', () async {
    for (final book in await repository.getBooks()) {
      final hadith = await repository.getDailyHadith(7, bookId: book.id);
      expect(hadith, isNotNull, reason: book.slug);
      expect(hadith!.bookId, book.id, reason: book.slug);
    }
  });
}
