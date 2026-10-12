// The Nine Books -> Chapters -> Hadith List -> Hadith Detail flow, driven
// entirely off a FakeHadithRepository — no real database needed, since none
// of these screens ever queries sqflite directly (see HadithProvider).
// Tapping a chapter opens its hadiths as a list (HadithListScreen); tapping
// a hadith there opens the swipeable reader (HadithPage) at that hadith.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/presentation/hadith_provider.dart';
import 'package:quran_app/features/hadith/presentation/hadith_screen.dart';
import 'package:quran_app/features/hadith/presentation/widgets/hadith_bottom_nav.dart';
import 'package:quran_app/features/quran/presentation/widgets/reader_bottom_nav.dart';

import 'support/fake_hadith_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
    titleAr: 'بدء الوحى',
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
  // A second chapter/hadith in the same book, so the cross-chapter swipe
  // test below has somewhere to land.
  const belief = HadithChapter(
    id: 11,
    bookId: 1,
    chapterNumber: 2,
    titleAr: 'الإيمان',
    titleEn: 'Belief',
  );
  const hadith2 = Hadith(
    id: 101,
    bookId: 1,
    chapterId: 11,
    hadithNumber: 8,
    reference: 'Sahih al-Bukhari 8',
    inBookReference: 'Book 2, Hadith 1',
    narrator: 'Abu Huraira',
    arabicText: 'الإيمان بضع وسبعون شعبة',
    translationText: 'Faith has over seventy branches.',
    grade: null,
  );

  Widget buildApp() {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => HadithProvider(
            FakeHadithRepository(
              books: const [bukhari],
              chapters: const [revelation, belief],
              hadiths: const [hadith1, hadith2],
            ),
            books: const [bukhari],
          ),
        ),
      ],
      child: MaterialApp(home: HadithScreen(onSwitchDestination: (_) {})),
    );
  }

  /// Books -> Chapters -> [chapterTitle]'s hadith list, leaving the reader
  /// itself unopened — the entry point every test below starts from.
  Future<void> openChapterList(WidgetTester tester, String chapterTitle) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('صحيح البخاري'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining(chapterTitle).last);
    await tester.pumpAndSettle();
  }

  testWidgets('Nine Books -> Chapters, one by one', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    // Nine Books: the fake catalog's one book is listed (Arabic name shown).
    // The Mushaf reader's own nav bar rides along here too — every Hadith
    // screen short of the reader shows it (see HadithScreen).
    expect(find.text('صحيح البخاري'), findsOneWidget);
    expect(find.byType(ReaderBottomNav), findsOneWidget);

    await tester.tap(find.text('صحيح البخاري'));
    await tester.pumpAndSettle();

    // Chapters (فهرس الكتاب): that book's chapter, Arabic title shown under
    // its Kitab number.
    expect(find.text('كتاب 1: بدء الوحى'), findsOneWidget);
    expect(find.byType(ReaderBottomNav), findsOneWidget);
  });

  testWidgets(
    'a chapter opens its hadiths as a list, not straight into the reader',
    (tester) async {
      await openChapterList(tester, 'بدء الوحى');

      // The hadith list — its Arabic "حديث رقم N" name and preview text are
      // visible, nav bar riding along same as every other Hadith screen.
      expect(find.text('حديث رقم ${hadith1.hadithNumber}'), findsOneWidget);
      expect(find.textContaining(hadith1.arabicText), findsWidgets);
      expect(find.byType(ReaderBottomNav), findsOneWidget);
    },
  );

  testWidgets('tapping a hadith in the list opens the reader at that hadith', (
    tester,
  ) async {
    await openChapterList(tester, 'بدء الوحى');

    await tester.tap(find.text('حديث رقم ${hadith1.hadithNumber}'));
    await tester.pumpAndSettle();

    expect(find.text(hadith1.arabicText), findsOneWidget);
    // The translation is off by default (toggled from the reader's
    // globe button), so only the Arabic is on screen.
    expect(find.text(hadith1.translationText!), findsNothing);
    // The reader carries the Hadith feature's own bar in place of the app
    // nav every other Hadith screen shows (see HadithBottomNav).
    expect(find.byType(HadithBottomNav), findsOneWidget);
    expect(find.byType(ReaderBottomNav), findsNothing);
  });

  testWidgets(
    'swiping past a chapter\'s last hadith continues into the next chapter',
    (tester) async {
      await openChapterList(tester, 'بدء الوحى');
      await tester.tap(find.text('حديث رقم ${hadith1.hadithNumber}'));
      await tester.pumpAndSettle();

      // Starts on chapter 1's only hadith.
      expect(find.text(hadith1.arabicText), findsOneWidget);

      // The reader spans the whole book (see HadithPage), so a single swipe
      // from the last hadith of chapter 1 — the only other page there is —
      // lands on chapter 2's first hadith.
      await tester.drag(
        find.byKey(const Key('hadith-reader-page-view')),
        const Offset(600, 0),
      );
      await tester.pumpAndSettle();

      expect(find.text(hadith2.arabicText), findsOneWidget);
      // The translation is off by default (toggled from the reader's
      // globe button), so only the Arabic is on screen.
      expect(find.text(hadith2.translationText!), findsNothing);
    },
  );
}
