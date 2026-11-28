// The Hadith search screen: one field, three tabs — الحديث, الرواة and
// الأبواب — each introducing itself until something is typed, and each
// searching its own kind of thing.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/widgets/pill_tab_bar.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_baab.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/presentation/hadith_page.dart';
import 'package:quran_app/features/hadith/presentation/hadith_provider.dart';
import 'package:quran_app/features/hadith/presentation/hadith_search_screen.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:quran_app/l10n/somali_fallback_localizations.dart';

import 'support/fake_hadith_repository.dart';

void main() {
  const book = HadithBook(
    id: 1,
    slug: 'bukhari',
    nameAr: 'صحيح البخاري',
    nameEn: 'Sahih al-Bukhari',
    sortOrder: 1,
  );
  const chapter = HadithChapter(
    id: 10,
    bookId: 1,
    chapterNumber: 1,
    titleAr: 'كتاب بدء الوحى',
    titleEn: 'Revelation',
  );
  const baab = HadithBaab(
    id: 1000,
    chapterId: 10,
    baabNumber: '1',
    titleAr: 'باب كيف كان بدء الوحى',
    titleEn: 'How the Revelation started',
  );
  const byUmar = Hadith(
    id: 100,
    bookId: 1,
    chapterId: 10,
    baabId: 1000,
    hadithNumber: 1,
    reference: 'Sahih al-Bukhari 1',
    inBookReference: 'Book 1, Hadith 1',
    narrator: "'Umar bin Al-Khattab",
    arabicText: 'إنما الأعمال بالنيات',
    translationText: 'Actions are judged by intentions.',
    grade: null,
  );
  const byAisha = Hadith(
    id: 101,
    bookId: 1,
    chapterId: 10,
    baabId: 1000,
    hadithNumber: 2,
    reference: 'Sahih al-Bukhari 2',
    inBookReference: 'Book 1, Hadith 2',
    narrator: "'Aisha",
    arabicText: 'أحيانا يأتيني مثل صلصلة الجرس',
    translationText: 'Sometimes it comes like the ringing of a bell.',
    grade: null,
  );

  Future<void> pumpSearch(WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => HadithProvider(
          FakeHadithRepository(
            books: const [book],
            chapters: const [chapter],
            baabs: const [baab],
            hadiths: const [byUmar, byAisha],
          ),
          books: const [book],
        ),
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            ...somaliFallbackDelegates,
          ],
          home: HadithSearchScreen(onSwitchDestination: (_) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String query) async {
    await tester.enterText(find.byType(TextField), query);
    await tester.tap(find.text('ابحث'));
    await tester.pumpAndSettle();
  }

  testWidgets('the three tabs, and the Hadith tab introduces itself', (
    tester,
  ) async {
    await pumpSearch(tester);
    expect(find.text('البحث'), findsOneWidget);
    for (final tab in ['الحديث', 'الرواة', 'الأبواب']) {
      expect(
        find.descendant(of: find.byType(PillTabBar), matching: find.text(tab)),
        findsOneWidget,
      );
    }
    expect(find.text('اكتب كلمة البحث'), findsOneWidget);
    expect(find.text('البحث بحديث'), findsOneWidget);
  });

  testWidgets('الحديث searches the text', (tester) async {
    await pumpSearch(tester);
    await search(tester, 'intentions');
    expect(find.textContaining(byUmar.arabicText), findsOneWidget);
    expect(find.textContaining(byAisha.arabicText), findsNothing);
  });

  testWidgets('الرواة searches narrators, keeping the typed words', (
    tester,
  ) async {
    await pumpSearch(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(PillTabBar),
        matching: find.text('الرواة'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('البحث بالراوي'), findsOneWidget);

    await search(tester, 'aisha');
    expect(find.textContaining(byAisha.arabicText), findsOneWidget);
    expect(find.textContaining(byUmar.arabicText), findsNothing);
  });

  testWidgets('الأبواب finds a Baab and opens its hadith', (tester) async {
    await pumpSearch(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(PillTabBar),
        matching: find.text('الأبواب'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('البحث في الأبواب'), findsOneWidget);

    await search(tester, 'بدء');
    expect(find.text(baab.titleAr!), findsOneWidget);
    expect(find.text('صحيح البخاري · كتاب بدء الوحى'), findsOneWidget);

    await tester.tap(find.text(baab.titleAr!));
    await tester.pumpAndSettle();
    // Straight to the reader, at the Baab's first hadith.
    expect(find.byType(HadithPage), findsOneWidget);
    expect(find.textContaining('حديث : 1', findRichText: true), findsWidgets);
  });
}
