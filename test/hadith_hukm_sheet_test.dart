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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('every grader of the hadith, verbatim, with source', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) =>
            HadithProvider(_GradedRepository(), books: const [_book]),
        child: MaterialApp(
          home: HadithPage(
            book: _book,
            initialHadithId: 1,
            onSwitchDestination: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('hadith-tool-${HadithTool.hukm.name}')));
    await tester.pumpAndSettle();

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
