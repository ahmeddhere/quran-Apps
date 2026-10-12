// Remembering the last hadith read — without it ever short-circuiting the
// lists.
//
// Two halves: the store itself (HadithProgressRepositoryImpl, over mocked
// SharedPreferences — a restart is a fresh repository over the same values);
// and navigation (HadithScreen → Fahras → chapter list → reader), which
// opens every level as a list to choose from whether or not a position is
// saved.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/features/hadith/data/hadith_progress_repository_impl.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/domain/hadith_reading_position.dart';
import 'package:quran_app/features/hadith/presentation/hadith_list_screen.dart';
import 'package:quran_app/features/hadith/presentation/hadith_page.dart';
import 'package:quran_app/features/hadith/presentation/hadith_provider.dart';
import 'package:quran_app/features/hadith/presentation/hadith_screen.dart';
import 'package:quran_app/features/hadith/presentation/hadith_toc_screen.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_hadith_repository.dart';

/// The English strings — what every widget here shows, pumped without an
/// explicit locale.
final AppLocalizations english = lookupAppLocalizations(const Locale('en'));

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
  const belief = HadithChapter(
    id: 11,
    bookId: 1,
    chapterNumber: 2,
    titleAr: 'الإيمان',
    titleEn: 'Belief',
  );
  // Two hadiths in the first chapter, so "the one they were on" is a real
  // choice rather than the only thing the chapter could open at.
  const hadith1 = Hadith(
    id: 100,
    bookId: 1,
    chapterId: 10,
    hadithNumber: 1,
    reference: 'Sahih al-Bukhari 1',
    inBookReference: 'Book 1, Hadith 1',
    narrator: 'Umar bin Al-Khattab',
    arabicText: 'إنما الأعمال بالنيات',
    translationText: 'Actions are judged by intentions.',
    grade: null,
  );
  const hadith2 = Hadith(
    id: 101,
    bookId: 1,
    chapterId: 10,
    hadithNumber: 2,
    reference: 'Sahih al-Bukhari 2',
    inBookReference: 'Book 1, Hadith 2',
    narrator: 'Aisha',
    arabicText: 'الرؤيا الصالحة',
    translationText: 'True dreams.',
    grade: null,
  );
  const hadith3 = Hadith(
    id: 102,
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

  group('HadithProgressRepositoryImpl', () {
    test('a device that has never read a hadith has no position', () async {
      SharedPreferences.setMockInitialValues({});
      final repository = HadithProgressRepositoryImpl(
        await SharedPreferences.getInstance(),
      );

      expect(await repository.getLastPosition(), isNull);
    });

    test('a saved position reads back whole, and survives a restart', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await HadithProgressRepositoryImpl(prefs).savePosition(
        const HadithReadingPosition(bookId: 1, chapterId: 10, hadithId: 101),
      );

      // A second repository over the same stored values — what the next
      // launch builds (see AppDependencies.bootstrap).
      final restarted = HadithProgressRepositoryImpl(prefs);
      expect(
        await restarted.getLastPosition(),
        const HadithReadingPosition(bookId: 1, chapterId: 10, hadithId: 101),
      );
    });

    test('the newest position replaces the one before it', () async {
      SharedPreferences.setMockInitialValues({});
      final repository = HadithProgressRepositoryImpl(
        await SharedPreferences.getInstance(),
      );

      await repository.savePosition(
        const HadithReadingPosition(bookId: 1, chapterId: 10, hadithId: 100),
      );
      await repository.savePosition(
        const HadithReadingPosition(bookId: 2, chapterId: 30, hadithId: 900),
      );

      expect(
        await repository.getLastPosition(),
        const HadithReadingPosition(bookId: 2, chapterId: 30, hadithId: 900),
      );
    });

    test('a stored value that is not three ids reads as no position', () async {
      // A half-written or hand-edited value must not restore a position that
      // was never really read — see the class doc.
      for (final junk in ['', '1:10', '1:10:', 'x:y:z', '1:10:101:7']) {
        SharedPreferences.setMockInitialValues({
          HadithProgressRepositoryImpl.lastHadithKey: junk,
        });
        final repository = HadithProgressRepositoryImpl(
          await SharedPreferences.getInstance(),
        );

        expect(
          await repository.getLastPosition(),
          isNull,
          reason: 'stored "$junk" should not read as a position',
        );
      }
    });
  });

  group('restoring the last hadith read', () {
    late HadithProgressRepositoryImpl progress;

    /// The Hadith feature as the app wires it, over [position] as whatever
    /// the last launch had stored — null for a device that has read nothing.
    Widget buildApp({HadithReadingPosition? position}) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => HadithProvider(
              FakeHadithRepository(
                books: const [bukhari],
                chapters: const [revelation, belief],
                hadiths: const [hadith1, hadith2, hadith3],
              ),
              books: const [bukhari],
              progress: progress,
              initialPosition: position,
            ),
          ),
        ],
        child: MaterialApp(home: HadithScreen(onSwitchDestination: (_) {})),
      );
    }

    /// Taps the book row alone — always lands on the Fahras.
    Future<void> tapBook(WidgetTester tester) async {
      await tester.tap(find.text('صحيح البخاري'));
      await tester.pumpAndSettle();
    }

    /// Book → Fahras → tap [chapterTitle].
    Future<void> openChapter(WidgetTester tester, String chapterTitle) async {
      await tapBook(tester);
      await tester.tap(find.textContaining(chapterTitle).last);
      await tester.pumpAndSettle();
    }

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      progress = HadithProgressRepositoryImpl(
        await SharedPreferences.getInstance(),
      );
    });

    testWidgets('with nothing read before, tapping the book opens the Fahras', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();
      await tapBook(tester);

      // The Fahras (chapter index), not the reader.
      expect(find.text(english.hadithTableOfContents), findsOneWidget);
      expect(find.text(hadith1.arabicText), findsNothing);
    });

    testWidgets('with nothing read before, a chapter opens its list', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();
      await openChapter(tester, 'بدء الوحى');

      // The list, not the reader: the hadith's own list row is what shows,
      // and the reader's full translation is not on screen.
      expect(find.text('حديث رقم ${hadith1.hadithNumber}'), findsOneWidget);
      expect(find.text(hadith1.translationText!), findsNothing);
    });

    testWidgets('reading a hadith stores where the reader got to', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();
      await openChapter(tester, 'بدء الوحى');
      await tester.tap(find.text('حديث رقم ${hadith2.hadithNumber}'));
      await tester.pumpAndSettle();

      // Past the provider's write debounce.
      await tester.pump(const Duration(seconds: 1));

      expect(
        await progress.getLastPosition(),
        const HadithReadingPosition(bookId: 1, chapterId: 10, hadithId: 101),
      );
    });

    testWidgets('reopening that chapter shows its list again, not the reader', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();
      await openChapter(tester, 'بدء الوحى');
      await tester.tap(find.text('حديث رقم ${hadith2.hadithNumber}'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));

      // Out of the reader and out of the list, back to the chapter index.
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pop();
      await tester.pumpAndSettle();
      navigator.pop();
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('بدء الوحى').last);
      await tester.pumpAndSettle();

      // The chapter's list, every hadith to choose from — not the reader.
      expect(find.text('حديث رقم ${hadith1.hadithNumber}'), findsOneWidget);
      expect(find.text('حديث رقم ${hadith2.hadithNumber}'), findsOneWidget);
      expect(find.byType(HadithPage), findsNothing);
    });

    testWidgets('closing the reader still leaves its list standing', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();
      await openChapter(tester, 'بدء الوحى');
      await tester.tap(find.text('حديث رقم ${hadith2.hadithNumber}'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));

      // One back gesture out of the reader: the list it was opened from,
      // rather than the restore firing again and bouncing straight back in.
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();

      expect(find.text('حديث رقم ${hadith2.hadithNumber}'), findsOneWidget);
      expect(find.text(hadith2.translationText!), findsNothing);
    });

    testWidgets('tapping the book again after reading a hadith opens the '
        'Fahras', (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();
      await openChapter(tester, 'بدء الوحى');
      await tester.tap(find.text('حديث رقم ${hadith2.hadithNumber}'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1)); // flush the debounce

      // All the way back out to the Nine Books: reader → list → Fahras.
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pop();
      await tester.pumpAndSettle();
      navigator.pop();
      await tester.pumpAndSettle();
      navigator.pop();
      await tester.pumpAndSettle();

      await tapBook(tester);

      expect(find.text(english.hadithTableOfContents), findsOneWidget);
      expect(find.byType(HadithPage), findsNothing);
    });

    testWidgets('after a restart with a saved position, tapping the book '
        'still opens the Fahras', (tester) async {
      await tester.pumpWidget(
        buildApp(
          position: const HadithReadingPosition(
            bookId: 1,
            chapterId: 10,
            hadithId: 101,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tapBook(tester);

      expect(find.text(english.hadithTableOfContents), findsOneWidget);
      expect(find.byType(HadithPage), findsNothing);
    });

    testWidgets(
      'a saved position for a different book leaves this book alone',
      (tester) async {
        await tester.pumpWidget(
          buildApp(
            // Some other, unrelated book — none of Sahih al-Bukhari's business.
            position: const HadithReadingPosition(
              bookId: 999,
              chapterId: 30,
              hadithId: 900,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tapBook(tester);

        // The Fahras, same as a device with no saved position at all.
        expect(find.text(english.hadithTableOfContents), findsOneWidget);
        expect(find.text(hadith1.arabicText), findsNothing);
        expect(find.text(hadith2.arabicText), findsNothing);
      },
    );

    testWidgets(
      'a saved hadith the data no longer has opens the Fahras, not the '
      'reader',
      (tester) async {
        await tester.pumpWidget(
          buildApp(
            // Right book, but an id no hadith carries any more — a shipped
            // database update having dropped or renumbered it.
            position: const HadithReadingPosition(
              bookId: 1,
              chapterId: 10,
              hadithId: 99999,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tapBook(tester);

        expect(find.text(english.hadithTableOfContents), findsOneWidget);
      },
    );

    testWidgets('a different chapter opens its list, not the saved hadith', (
      tester,
    ) async {
      // Reached through the Fahras directly, as from the reader's own
      // "Books" nav button.
      await tester.pumpWidget(
        buildApp(
          position: const HadithReadingPosition(
            bookId: 1,
            chapterId: 10,
            hadithId: 101,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Fires the push and lets it settle without awaiting the route's own
      // Future — that Future only resolves once the route is popped, which
      // this test never does.
      final context = tester.element(find.byType(HadithScreen));
      unawaited(
        HadithTocScreen.show(
          context,
          book: bukhari,
          onSwitchDestination: (_) {},
          onSelected: (chapter) => HadithListScreen.show(
            context,
            book: bukhari,
            chapter: chapter,
            onSwitchDestination: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('الإيمان').last);
      await tester.pumpAndSettle();

      // Chapter 2's list — the saved position belongs to chapter 1 and is
      // none of this chapter's business.
      expect(find.text('حديث رقم ${hadith3.hadithNumber}'), findsOneWidget);
      expect(find.text(hadith3.translationText!), findsNothing);
    });
  });
}
