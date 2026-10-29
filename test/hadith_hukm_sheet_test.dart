// The حكم sheet over normalized grade records: one card per grader, each
// with its verdict, remark, grader and source exactly as stored — and only
// the records that belong to the hadith on screen.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/domain/hadith_grade_record.dart';
import 'package:quran_app/features/hadith/presentation/hadith_page.dart';
import 'package:quran_app/features/hadith/presentation/hadith_provider.dart';
import 'package:quran_app/features/hadith/presentation/widgets/hadith_tools_layer.dart';

import 'support/fake_hadith_repository.dart';

const _book = HadithBook(
  id: 8,
  slug: 'ahmad',
  nameAr: 'مسند أحمد',
  nameEn: 'Musnad Ahmad',
  sortOrder: 8,
);
const _chapter = HadithChapter(
  id: 80,
  bookId: 8,
  chapterNumber: 1,
  titleAr: 'كتاب',
  titleEn: 'Book',
);
const _hadith = Hadith(
  id: 1,
  bookId: 8,
  chapterId: 80,
  hadithNumber: 1,
  reference: 'Musnad Ahmad 1',
  inBookReference: 'Book 1, Hadith 1',
  narrator: null,
  arabicText: 'نص',
  translationText: null,
  grade: null,
  hadithKey: 'ahmad:1',
);

class _GradedRepository extends FakeHadithRepository {
  _GradedRepository()
    : super(
        books: const [_book],
        chapters: const [_chapter],
        hadiths: const [_hadith],
      );

  @override
  Future<List<HadithGradeRecord>> getGrades(Hadith hadith) async => const [
    HadithGradeRecord(
      hadithId: 1,
      grader: 'Darussalam',
      grade: 'Sahih',
      detail: '[Bukhari 3615 and Muslim 2009]',
      source: 'sunnah.com',
    ),
    HadithGradeRecord(
      hadithId: 1,
      grader: 'Al-Albani',
      grade: 'Hasan',
      detail: null,
      source: 'sunnah.com',
    ),
    // Belongs to another hadith — must never be shown here.
    HadithGradeRecord(
      hadithId: 2,
      grader: 'Someone',
      grade: "Da'if",
      detail: null,
      source: 'sunnah.com',
    ),
  ];
}

const _muslim = HadithBook(
  id: 2,
  slug: 'muslim',
  nameAr: 'صحيح مسلم',
  nameEn: 'Sahih Muslim',
  sortOrder: 2,
);
const _muslimChapter = HadithChapter(
  id: 20,
  bookId: 2,
  chapterNumber: 1,
  titleAr: 'كتاب الإيمان',
  titleEn: 'Faith',
);
const _muslimHadith = Hadith(
  id: 5,
  bookId: 2,
  chapterId: 20,
  hadithNumber: 8,
  reference: 'Sahih Muslim 8a',
  inBookReference: 'Book 1, Hadith 1',
  narrator: null,
  arabicText: 'نص',
  translationText: null,
  grade: null,
  hadithKey: 'muslim:8a',
);

/// Opens the حكم sheet on [hadithId] of [book] over [repository].
Future<void> _openHukm(
  WidgetTester tester,
  FakeHadithRepository repository,
  HadithBook book,
  int hadithId,
) async {
  tester.view.physicalSize = const Size(1080, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => HadithProvider(repository, books: [book]),
      child: MaterialApp(
        home: HadithPage(
          book: book,
          initialHadithId: hadithId,
          onSwitchDestination: (_) {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key('hadith-tool-${HadithTool.hukm.name}')));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a hadith of Sahih Muslim is صحيح, credited to الصحيحين', (
    tester,
  ) async {
    await _openHukm(
      tester,
      FakeHadithRepository(
        books: const [_muslim],
        chapters: const [_muslimChapter],
        hadiths: const [_muslimHadith],
      ),
      _muslim,
      _muslimHadith.id,
    );

    expect(find.byKey(const Key('hadith-grade-ar')), findsOneWidget);
    expect(find.text('صحيح'), findsOneWidget);
    expect(find.text('في الصحيحين'), findsOneWidget);
    expect(find.byKey(const Key('hadith-grade')), findsNothing);
    expect(find.text('لا يوجد حكم مسجّل لهذا الحديث'), findsNothing);
  });

  testWidgets('any other book with no grading still says it has none', (
    tester,
  ) async {
    await _openHukm(
      tester,
      FakeHadithRepository(
        books: const [_book],
        chapters: const [_chapter],
        hadiths: const [_hadith],
      ),
      _book,
      _hadith.id,
    );

    expect(find.text('لا يوجد حكم مسجّل لهذا الحديث'), findsOneWidget);
    expect(find.byKey(const Key('hadith-grade-ar')), findsNothing);
    expect(find.textContaining('في الصحيحين'), findsNothing);
  });

  testWidgets('every grader of the hadith, verbatim, with source', (
    tester,
  ) async {
    await _openHukm(tester, _GradedRepository(), _book, 1);

    expect(find.byKey(const Key('hadith-grade')), findsNWidgets(2));
    expect(find.text('Sahih'), findsOneWidget);
    expect(find.text('Hasan'), findsOneWidget);
    expect(find.text('[Bukhari 3615 and Muslim 2009]'), findsOneWidget);
    expect(
      find.textContaining('Darussalam', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.textContaining('Al-Albani', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.textContaining('sunnah.com', findRichText: true),
      findsNWidgets(2),
    );
    expect(find.text("Da'if"), findsNothing);
  });
}
