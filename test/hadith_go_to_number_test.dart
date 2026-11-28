// The reader's "Go to hadith number" (More -> التنقل بين أرقام الأحاديث),
// end to end through the real dialog and HadithPage, off a
// FakeHadithRepository shaped like the bundled data's awkward cases: numbers
// that don't match list positions, a number restarting per chapter (Muwatta
// Malik), and lettered variants sharing one number (Sahih Muslim).

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/presentation/hadith_page.dart';
import 'package:quran_app/features/hadith/presentation/hadith_provider.dart';
import 'package:quran_app/l10n/l10n.dart';

import 'support/fake_hadith_repository.dart';

/// The English strings — what every widget here shows, pumped without an
/// explicit locale.
final AppLocalizations english = lookupAppLocalizations(const Locale('en'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const book = HadithBook(
    id: 1,
    slug: 'malik',
    nameAr: 'موطأ مالك',
    nameEn: 'Muwatta Malik',
    sortOrder: 1,
  );
  const chapters = [
    HadithChapter(
      id: 10,
      bookId: 1,
      chapterNumber: 1,
      titleAr: 'الصلاة',
      titleEn: null,
    ),
    HadithChapter(
      id: 11,
      bookId: 1,
      chapterNumber: 2,
      titleAr: 'الزكاة',
      titleEn: null,
    ),
    HadithChapter(
      id: 12,
      bookId: 1,
      chapterNumber: 3,
      titleAr: 'الصيام',
      titleEn: null,
    ),
  ];

  Hadith hadith(int id, int chapterId, int number, String text) => Hadith(
    id: id,
    bookId: 1,
    chapterId: chapterId,
    hadithNumber: number,
    reference: 'Ref $id',
    inBookReference: null,
    narrator: null,
    arabicText: text,
    translationText: null,
    grade: null,
  );

  // Reading order (positions 1..6) vs. displayed numbers: 1, 2 | 1, 7, 7 | 9.
  final hadiths = [
    hadith(200, 10, 1, 'نص الصلاة الأول'),
    hadith(201, 10, 2, 'نص الصلاة الثاني'),
    hadith(202, 11, 1, 'نص الزكاة الأول'),
    hadith(203, 11, 7, 'نص الزكاة السابع أ'),
    hadith(204, 11, 7, 'نص الزكاة السابع ب'),
    hadith(205, 12, 9, 'نص الصيام التاسع'),
  ];

  Future<void> openReader(WidgetTester tester, int hadithId) async {
    // A tall portrait surface, not the default 800x600 landscape: the More sheet's
    // six actions are laid out for a portrait screen.
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => HadithProvider(
          FakeHadithRepository(
            books: const [book],
            chapters: chapters,
            hadiths: hadiths,
          ),
          books: const [book],
        ),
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
  }

  Future<void> goToNumber(WidgetTester tester, String typed) async {
    // The nav's More slot (المزيد) — unselected slots show only an icon.
    await tester.tap(find.byIcon(FlutterRemix.apps_2_line));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Go to hadith number'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('go-to-hadith-number-field')),
      typed,
    );
    await tester.tap(find.text(english.commonGo));
    await tester.pumpAndSettle();
  }

  testWidgets('opens the hadith carrying the number, not that position', (
    tester,
  ) async {
    await openReader(tester, 200);

    // Position 7 doesn't exist; hadith number 7 is the 4th row.
    await goToNumber(tester, '7');

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('نص الزكاة السابع أ'), findsOneWidget);
    expect(find.textContaining('حديث : 7', findRichText: true), findsOneWidget);
  });

  testWidgets('a number restarting per chapter opens this chapter\'s one', (
    tester,
  ) async {
    await openReader(tester, 204); // chapter الزكاة, 7b
    await goToNumber(tester, '1');
    expect(find.text('نص الزكاة الأول'), findsOneWidget);
  });

  testWidgets('...and from the first chapter, the first chapter\'s one', (
    tester,
  ) async {
    await openReader(tester, 201); // chapter الصلاة
    await goToNumber(tester, '1');
    expect(find.text('نص الصلاة الأول'), findsOneWidget);
  });

  testWidgets('Arabic-Indic digits are the same number', (tester) async {
    await openReader(tester, 205);
    await goToNumber(tester, '٧');
    expect(find.text('نص الزكاة السابع أ'), findsOneWidget);
  });

  testWidgets('a number the book lacks is refused in the dialog', (
    tester,
  ) async {
    await openReader(tester, 200);
    await goToNumber(tester, '5');

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining(english.hadithNumberNotInBook), findsOneWidget);
    expect(find.text('نص الصلاة الأول'), findsOneWidget);
  });

  testWidgets(
    'a number in several other chapters lists them, labelled by chapter',
    (tester) async {
      await openReader(tester, 205); // الصيام has no hadith 1
      await goToNumber(tester, '1');

      // Not silently the first one: both candidates, each with its chapter.
      expect(find.text('الصلاة — حديث رقم 1'), findsOneWidget);
      expect(find.text('الزكاة — حديث رقم 1'), findsOneWidget);

      await tester.tap(find.text('الزكاة — حديث رقم 1'));
      await tester.pumpAndSettle();

      expect(find.text('نص الزكاة الأول'), findsOneWidget);
    },
  );
}
