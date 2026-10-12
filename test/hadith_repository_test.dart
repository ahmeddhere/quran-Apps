// The Hadith repository, exercised against the real bundled assets/quran_app.db
// — the same approach bookmark_repository_test.dart uses for assets/quran_app.db.
//
// This runs outside `testWidgets` on purpose. sqflite does real I/O, which a
// widget test's FakeAsync zone would never let complete.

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
  });

  tearDownAll(() async => db.close());

  test('getBooks returns the Nine Books in sort order', () async {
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

  test(
    'getRelatedNarrations returns sunnah.com\'s lettered variants of a hadith',
    () async {
      final books = await repository.getBooks();
      final muslim = books.firstWhere((b) => b.slug == 'muslim');
      final chapters = await repository.getChapters(muslim.id);
      // Kitab 1 — the first chapter is the Introduction (Muqaddimah).
      final faith = chapters.firstWhere((c) => c.chapterNumber == 1);
      final hadiths = await repository.getHadiths(faith.id);
      // Sahih Muslim 8a..8e all share hadith_number 8 — see
      // tool/hadith_raw/muslim/1.json.
      final variant = hadiths.firstWhere((h) => h.hadithNumber == 8);

      final related = await repository.getRelatedNarrations(variant);

      expect(related, isNotEmpty);
      expect(related.every((h) => h.hadithNumber == 8), isTrue);
      expect(related.any((h) => h.id == variant.id), isFalse);
      expect(related.every((h) => h.bookId == muslim.id), isTrue);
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

  test(
    'introductions come first and Nasa\'i 35b sits right after 35',
    () async {
      final books = await repository.getBooks();
      Future<List<String>> titlesOf(String slug) async {
        final book = books.firstWhere((b) => b.slug == slug);
        final chapters = await repository.getChapters(book.id);
        return [for (final c in chapters) '${c.chapterNumber}:${c.titleEn}'];
      }

      for (final slug in ['muslim', 'ibnmajah', 'darimi']) {
        final book = books.firstWhere((b) => b.slug == slug);
        final first = (await repository.getChapters(book.id)).first;
        expect(first.chapterNumber, 0, reason: slug);
        expect(await repository.getHadiths(first.id), isNotEmpty, reason: slug);
      }

      final nasai = await titlesOf('nasai');
      final i = nasai.indexWhere((t) => t.startsWith('35:'));
      expect(nasai[i + 1], '35:The Book of Agriculture');
    },
  );

  test(
    'Baabs belong to their Kitab, and so do the hadith under them',
    () async {
      final books = await repository.getBooks();
      final bukhari = books.firstWhere((b) => b.slug == 'bukhari');
      final first = (await repository.getChapters(bukhari.id)).first;

      final baabs = await repository.getBaabs(first.id);
      expect(baabs, isNotEmpty);
      expect(baabs.every((b) => b.chapterId == first.id), isTrue);

      final baabIds = {for (final b in baabs) b.id};
      final hadiths = await repository.getHadiths(first.id);
      expect(
        hadiths
            .where((h) => h.baabId != null)
            .every((h) => baabIds.contains(h.baabId)),
        isTrue,
      );
      // Sahih al-Bukhari 1 opens Baab 1.
      expect(hadiths.first.baabId, baabs.first.id);
    },
  );

  test('Kitabs sunnah.com gives no Baabs have none', () async {
    final books = await repository.getBooks();
    for (final slug in ['ahmad', 'darimi']) {
      final book = books.firstWhere((b) => b.slug == slug);
      for (final chapter in await repository.getChapters(book.id)) {
        expect(await repository.getBaabs(chapter.id), isEmpty, reason: slug);
      }
    }
  });

  test('displayed numbers are the database\'s own', () async {
    final books = await repository.getBooks();
    expect([for (final b in books) b.sortOrder], [1, 2, 3, 4, 5, 6, 7, 8, 9]);

    final nasai = books.firstWhere((b) => b.slug == 'nasai');
    final nasaiLabels = [
      for (final c in await repository.getChapters(nasai.id)) c.numberLabel,
    ];
    expect(nasaiLabels, containsAllInOrder(['35', '35b', '36']));

    final muslim = books.firstWhere((b) => b.slug == 'muslim');
    final muslimChapters = await repository.getChapters(muslim.id);
    // The Introduction is unnumbered on sunnah.com, so it shows no number.
    expect(muslimChapters.first.numberLabel, isNull);
    expect(muslimChapters[1].numberLabel, '1');

    // Sahih Muslim 8a: Kitab 1, Baab 1 — both read from its own rows.
    final faith = muslimChapters[1];
    final hadiths = await repository.getHadiths(faith.id);
    final h8a = hadiths.firstWhere((h) => h.reference == 'Sahih Muslim 8a');
    final baabs = await repository.getBaabs(faith.id);
    final baab = baabs.firstWhere((b) => b.id == h8a.baabId);
    expect(baab.chapterId, faith.id);
    expect(baab.baabNumber, '1');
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

  test('Bukhari Kitab 1 shows its one Baab once', () async {
    final books = await repository.getBooks();
    final bukhari = books.firstWhere((b) => b.slug == 'bukhari');
    final kitab1 = (await repository.getChapters(
      bukhari.id,
    )).firstWhere((c) => c.sourceId == '1');
    final groups = groupRepeatedBaabs(await repository.getBaabs(kitab1.id));
    expect(groups, hasLength(1));
    expect(groups.single.first.baabNumber, '1');
  });

  test('Tirmidhi\'s repeated "باب 132" shows as one Baab card', () async {
    final books = await repository.getBooks();
    final tirmidhi = books.firstWhere((b) => b.slug == 'tirmidhi');
    final chapters = await repository.getChapters(tirmidhi.id);
    final kitab48 = chapters.firstWhere((c) => c.sourceId == '48');
    final baabs = await repository.getBaabs(kitab48.id);

    final groups = groupRepeatedBaabs(baabs);
    expect(groups.length, lessThan(baabs.length));
    final b132 = groups.where((g) => g.first.baabNumber == '132').toList();
    expect(b132, hasLength(1));
    // Its titled heading, then the seven untitled ones continuing it.
    expect(b132.single.first.titleAr, contains('الاِسْتِعَاذَةِ'));
    expect(b132.single.length, 8);
  });

  test('getDailyHadith picks a stable Bukhari/Muslim hadith per day', () async {
    final books = await repository.getBooks();
    final sahihain = books
        .where((b) => b.slug == 'bukhari' || b.slug == 'muslim')
        .map((b) => b.id)
        .toSet();

    final today = await repository.getDailyHadith(20000);
    final again = await repository.getDailyHadith(20000);
    final tomorrow = await repository.getDailyHadith(20001);

    expect(today, isNotNull);
    expect(again!.id, today!.id);
    expect(tomorrow!.id, isNot(today.id));
    for (final hadith in [today, tomorrow]) {
      expect(sahihain, contains(hadith.bookId));
      expect(hadith.sanadText, isNotNull);
    }
  });
}
