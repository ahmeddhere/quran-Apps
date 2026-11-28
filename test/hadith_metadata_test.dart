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
    test('the Books9 numbering prints no lettered variants, so no two '
        'entries pair as one — not even one number printed four times '
        '(Sahih al-Bukhari 62)', () async {
      final lettered = await db.rawQuery(
        'SELECT count(*) AS n FROM hadith '
        "WHERE hadith_number IS NOT NULL AND reference GLOB '*[a-z]'",
      );
      expect(lettered.first['n'], 0);

      for (final index in [0, 1, 2, 3]) {
        final hadith = await byReference('Sahih al-Bukhari 62', index: index);
        expect(await repository.getRelatedNarrations(hadith), isEmpty);
      }
      expect(
        await repository.getRelatedNarrations(
          await byReference('Sahih Muslim 8'),
        ),
        isEmpty,
      );
    });

    test('lettered references still pair the way sunnah.com printed '
        'them', () {
      expect(
        areLetteredVariants(
          _withReference(1, 'Sahih Muslim 8a'),
          _withReference(2, 'Sahih Muslim 8b'),
        ),
        isTrue,
      );
      expect(
        areLetteredVariants(
          _withReference(1, 'Sahih al-Bukhari 402'),
          _withReference(2, 'Sahih al-Bukhari 402b'),
        ),
        isTrue,
      );
      expect(
        areLetteredVariants(
          _withReference(1, 'Sunan Ibn Majah 1928'),
          _withReference(2, 'Sunan Ibn Majah 1928'),
        ),
        isFalse,
      );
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

  });

  group('baab names', () {
    test('an untitled باب is named as the continuation of the titled Baab '
        'before it (Sahih al-Bukhari, كتاب الإيمان)', () async {
      final bukhari = books.firstWhere((b) => b.slug == 'bukhari');
      final chapters = await repository.getChapters(bukhari.id);
      final baabs = await repository.getBaabs(chapters[1].id);
      final untitled = baabs.indexWhere((b) => b.isUntitled);
      expect(untitled, greaterThan(0), reason: 'fixture: an untitled باب');
      final previous = baabs
          .sublist(0, untitled)
          .lastWhere((b) => !b.isUntitled);

      expect(baabs[untitled].titleAr, 'بَابٌ :'); // stored value untouched
      expect(
        baabs[untitled].displayTitle,
        'تابع ${previous.titleAr!.trim()}',
      );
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
      'is null for الصحيحان, which al-Albani does not grade — never '
      'inferred',
      () async {
        for (final slug in ['bukhari', 'muslim']) {
          final book = books.firstWhere((b) => b.slug == slug);
          final hadiths = await repository.getHadithsForBook(book.id);
          expect(hadiths.map(HadithGrade.of).nonNulls, isEmpty, reason: slug);
        }
      },
    );

    test(
      "is al-Albani's verdict as printed, whole; a sunnah.com-style "
      '"(grader)" still splits off',
      () async {
        final rows = await db.rawQuery(
          'SELECT DISTINCT grade FROM hadith WHERE grade IS NOT NULL',
        );
        expect(rows, isNotEmpty);
        for (final row in rows) {
          final stored = row['grade']! as String;
          final grade = HadithGrade.of(_withGrade(stored))!;
          expect(grade.verdict, stored.trim(), reason: stored);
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

/// A hadith of one chapter whose number is [reference]'s trailing number.
Hadith _withReference(int id, String reference) => Hadith(
  id: id,
  bookId: 1,
  chapterId: 1,
  hadithNumber: int.parse(RegExp(r'(\d+)\D*$').firstMatch(reference)!.group(1)!),
  reference: reference,
  inBookReference: null,
  narrator: null,
  arabicText: 'نص',
  translationText: null,
  grade: null,
);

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
