// The reader's own doors back into the Fahras (chapter index) — the "الكتب"
// nav slot, the "المزيد" menu's "فهرس الكتاب" entry, and the reading page's
// own chapter heading all funnel through the same `_tableOfContents` in
// `HadithPage`. Picking a chapter there has to land on that chapter's hadith
// list (HadithListScreen) — the same screen a first-time tap on the book
// from the Nine Books opens — rather than jumping the reader straight to the
// chapter's first hadith in place.

import 'package:flutter/material.dart';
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
      child: MaterialApp(
        home: HadithPage(
          book: bukhari,
          initialHadithId: hadith1.id,
          onSwitchDestination: (_) {},
        ),
      ),
    );
  }

  testWidgets(
    'the "الكتب" nav slot opens the Fahras, and picking a chapter opens its '
    'list, not the reader in place',
    (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      // The nav bar only renders a *label* for whichever destination is
      // currently marked selected (see `HadithBottomNav`'s `_Destination`) —
      // every other slot is icon-only, so it's found by semantic label
      // rather than by visible text.
      await tester.tap(find.bySemanticsLabel('Chapters of this book'));
      await tester.pumpAndSettle();
      expect(find.text(english.hadithTableOfContents), findsOneWidget);

      await tester.tap(find.textContaining('الإيمان').last);
      await tester.pumpAndSettle();

      // The list — hadith2's own row shows, but not yet its full text, the
      // same as tapping the book fresh from the Nine Books would open.
      expect(find.text('حديث رقم ${hadith2.hadithNumber}'), findsOneWidget);
      expect(find.text(hadith2.translationText!), findsNothing);

      // And from there, tapping the row opens the reader on it, same as ever.
      await tester.tap(find.text('حديث رقم ${hadith2.hadithNumber}'));
      await tester.pumpAndSettle();
      expect(find.text(hadith2.arabicText), findsOneWidget);
      // The translation is off by default (toggled from the reader's
      // globe button), so only the Arabic is on screen.
      expect(find.text(hadith2.translationText!), findsNothing);
    },
  );

  testWidgets(
    'the "المزيد" menu\'s "فهرس الكتاب" leads to the same chapter list',
    (tester) async {
      // The default 800×600 test surface is too short for the menu's six
      // full-width buttons — a real device's taller screen never overflows
      // it; only the test window needs the extra room.
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 1400);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('More reading actions'));
      await tester.pumpAndSettle();

      await tester.tap(find.text(english.hadithTableOfContents));
      await tester.pumpAndSettle();
      expect(
        find.text(english.hadithTableOfContents),
        findsWidgets,
      ); // sheet item + app bar

      await tester.tap(find.textContaining('الإيمان').last);
      await tester.pumpAndSettle();

      expect(find.text('حديث رقم ${hadith2.hadithNumber}'), findsOneWidget);
      expect(find.text(hadith2.translationText!), findsNothing);
    },
  );
}
