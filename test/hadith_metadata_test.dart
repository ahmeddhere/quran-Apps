// The reading page's metadata rules (`hadith_metadata.dart`) and
// `getRelatedNarrations`, checked against the real bundled assets/quran_app.db
// across all Nine Books — the cases that matter are the data's own quirks
// (numbers repeated in a chapter, notes split mid-name), which hand-typed
// fixtures would never reproduce.
//
// Outside `testWidgets` on purpose, like hadith_repository_test.dart:
// sqflite does real I/O a FakeAsync zone would never let complete.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/hadith/data/hadith_database_data_source.dart';
import 'package:quran_app/features/hadith/data/hadith_repository_impl.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_metadata.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late HadithRepositoryImpl repository;
  late List<HadithBook> books;

  Future<Hadith> byReference(String reference, {int index = 0}) async {
    final rows = await db.query(
      'hadith',
      columns: ['id'],
      where: 'reference = ?',
      whereArgs: [reference],
      orderBy: 'id',
    );
    return (await repository.getHadith(rows[index]['id']! as int))!;
  }

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = await databaseFactory.openDatabase(
      File('assets/quran_app.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    repository = HadithRepositoryImpl(HadithDatabaseDataSource(db));
    books = await repository.getBooks();
  });

  tearDownAll(() async => db.close());

  group('related hadiths', () {
    test('Sahih Muslim 8a lists its own lettered variants, by id', () async {
      final hadith = await byReference('Sahih Muslim 8a');
      final related = await repository.getRelatedNarrations(hadith);

      expect(related, isNotEmpty);
      for (final r in related) {
        expect(r.id, isNot(hadith.id));
        expect(r.bookId, hadith.bookId);
        expect(r.chapterId, hadith.chapterId);
        expect(r.reference, matches(RegExp(r'^Sahih Muslim 8\s*[a-z]')));
      }
      expect(related.map((r) => r.id).toSet(), hasLength(related.length));
    });

    test(
      'a bare number links to its lettered sibling (Bukhari 402/402b)',
      () async {
        final hadith = await byReference('Sahih al-Bukhari 402');
        final related = await repository.getRelatedNarrations(hadith);
        expect(related.map((r) => r.reference), ['Sahih al-Bukhari 402b']);
      },
    );

    test('two unrelated hadiths printed under one number are not related '
        '(Ibn Majah 1928, Muwatta Malik 525)', () async {
      for (final reference in [
        'Sunan Ibn Majah 1928',
        'Muwatta Malik Book 16, Hadith 525',
      ]) {
        final first = await byReference(reference);
        final second = await byReference(reference, index: 1);
        expect(first.id, isNot(second.id));
        expect(first.chapterId, second.chapterId);
        expect(first.hadithNumber, second.hadithNumber);

        expect(await repository.getRelatedNarrations(first), isEmpty);
        expect(await repository.getRelatedNarrations(second), isEmpty);
      }
    });

    test(
      'a number repeated in another chapter or book is never related',
      () async {
        // Muwatta Malik restarts at 1 every chapter; hadith 1 exists in
        // almost every book too.
        final ones = await repository.searchByNumber(1, limit: 500);
        expect(
          ones.map((h) => h.bookId).toSet().length,
          greaterThan(1),
          reason: 'fixture: number 1 recurs across books',
        );
        for (final hadith in ones) {
          for (final r in await repository.getRelatedNarrations(hadith)) {
            expect(r.chapterId, hadith.chapterId);
            expect(r.bookId, hadith.bookId);
          }
        }
      },
    );

    test('in every one of the Nine Books, each related hadith is a true '
        'variant, symmetric, and opens to the exact row', () async {
      expect(books, hasLength(9));
      for (final book in books) {
        final hadiths = await repository.getHadithsForBook(book.id);
        final byId = {for (final h in hadiths) h.id: h};
        var links = 0;
        for (final hadith in hadiths) {
          final related = await repository.getRelatedNarrations(hadith);
          expect(
            related.map((r) => r.id).toSet(),
            hasLength(related.length),
            reason: '${hadith.reference}: duplicate rows',
          );
          for (final r in related) {
            links++;
            expect(areLetteredVariants(hadith, r), isTrue);
            // The id resolves to that very row, in this book.
            expect(byId[r.id]?.reference, r.reference);
            final back = await repository.getRelatedNarrations(r);
            expect(
              back.map((b) => b.id),
              contains(hadith.id),
              reason:
                  '${r.reference} does not link back to '
                  '${hadith.reference}',
            );
          }
        }
        // ignore: avoid_print
        print('${book.slug}: $links related links');
      }
    }, timeout: const Timeout(Duration(minutes: 5)));
  });

  group('baab names', () {
    test('an untitled باب is named as the continuation of the titled Baab '
        'before it (Sahih al-Bukhari, Kitab 1, Baab 2)', () async {
      final bukhari = books.firstWhere((b) => b.slug == 'bukhari');
      final chapters = await repository.getChapters(bukhari.id);
      final baabs = await repository.getBaabs(chapters.first.id);
      final first = baabs.firstWhere((b) => b.baabNumber == '1');
      final second = baabs.firstWhere((b) => b.baabNumber == '2');

      expect(second.isUntitled, isTrue);
      expect(second.titleAr, 'باب'); // stored value untouched
      expect(second.displayTitle, 'تابع ${first.titleAr!.trim()}');
    });

    test('across all Nine Books, no Baab holding hadiths is shown as a bare '
        '"باب" when the data names a Baab before it', () async {
      var untitled = 0;
      final stillBare = <String>[];
      for (final book in books) {
        for (final chapter in await repository.getChapters(book.id)) {
          final baabs = await repository.getBaabs(chapter.id);
          var sawTitled = false;
          for (final baab in baabs) {
            if (!baab.isUntitled) {
              sawTitled = true;
              expect(baab.displayTitle, baab.titleAr!.trim());
              continue;
            }
            untitled++;
            final shown = baab.displayTitle.replaceAll(RegExp(r'[\d\s]'), '');
            if (sawTitled) {
              expect(
                baab.displayTitle,
                startsWith('تابع '),
                reason: '${book.slug} baab ${baab.id}',
              );
            } else if (shown == 'باب') {
              stillBare.add('${book.slug}/${chapter.sourceId}/${baab.id}');
            }
          }
        }
      }
      expect(untitled, greaterThan(250));
      // ignore: avoid_print
      print(
        'untitled: $untitled, first-in-Kitab with no name at all: '
        '${stillBare.length} $stillBare',
      );
    });
  });

  group('grade', () {
    test(
      'is null for the collections that carry none — never inferred',
      () async {
        for (final slug in ['bukhari', 'muslim', 'malik', 'darimi']) {
          final book = books.firstWhere((b) => b.slug == slug);
          final hadiths = await repository.getHadithsForBook(book.id);
          expect(hadiths.map(HadithGrade.of).nonNulls, isEmpty, reason: slug);
        }
      },
    );

    test(
      'splits off the grader and loses nothing of the stored value',
      () async {
        final rows = await db.rawQuery(
          'SELECT DISTINCT grade FROM hadith WHERE grade IS NOT NULL',
        );
        for (final row in rows) {
          final stored = row['grade']! as String;
          final grade = HadithGrade.of(_withGrade(stored))!;
          expect(grade.grader, isNotNull, reason: stored);
          expect(
            '${grade.verdict} (${grade.grader})',
            stored.trim(),
            reason: stored,
          );
        }
        final albani = HadithGrade.of(_withGrade('Hasan Sahih (Al-Albani)'))!;
        expect(albani.verdict, 'Hasan Sahih');
        expect(albani.grader, 'Al-Albani');
      },
    );
  });

  group('compiler note', () {
    test('an Abu Dawud remark is the compiler\'s note, kept out of the '
        'translation', () async {
      final abudawud = books.firstWhere((b) => b.slug == 'abudawud');
      final rows = await db.query(
        'hadith',
        columns: ['id'],
        where: "book_id = ? AND note LIKE 'Abu Dawud said%'",
        whereArgs: [abudawud.id],
        limit: 1,
      );
      final hadith = (await repository.getHadith(rows.first['id']! as int))!;

      expect(compilerNoteOf(hadith, abudawud.slug), hadith.note);
      expect(translationOf(hadith, abudawud.slug), hadith.translationText);
    });

    test(
      'a split that landed mid-name (Ibn Majah 32, "Anas bin | Malik '
      'said") is not commentary: it goes back into the translation',
      () async {
        final hadith = await byReference('Sunan Ibn Majah 32');
        expect(hadith.translationText, endsWith('Anas bin'));

        expect(compilerNoteOf(hadith, 'ibnmajah'), isNull);
        final translation = translationOf(hadith, 'ibnmajah')!;
        expect(translation, startsWith(hadith.translationText!));
        expect(translation, contains('Anas bin Malik said:'));
        expect(translation, endsWith(hadith.note!));
      },
    );

    test('no note in any book is shown as a compiler note unless it opens '
        'with that book\'s own compiler', () async {
      for (final book in books) {
        final hadiths = await repository.getHadithsForBook(book.id);
        for (final hadith in hadiths.where((h) => h.note != null)) {
          final note = compilerNoteOf(hadith, book.slug);
          if (note == null) {
            // Not lost: it is shown as part of the translation instead.
            expect(translationOf(hadith, book.slug), contains(hadith.note!));
          } else {
            expect(note, isNot(startsWith('Malik said')));
          }
        }
      }
    });
  });
}

Hadith _withGrade(String grade) => Hadith(
  id: 1,
  bookId: 1,
  chapterId: 1,
  hadithNumber: 1,
  reference: 'x 1',
  inBookReference: null,
  narrator: null,
  arabicText: 'نص',
  translationText: null,
  grade: grade,
);
