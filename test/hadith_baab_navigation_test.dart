// Book -> Chapter -> Baab -> Hadith List: a Kitab sunnah.com gives Baab
// headings opens a Baab list first; one without (Malik, Ahmad, Darimi) still
// goes straight to its hadith list. Driven off FakeHadithRepository, like
// hadith_navigation_test.dart.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_baab.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/presentation/hadith_baab_list_screen.dart';
import 'package:quran_app/features/hadith/presentation/hadith_list_screen.dart';
import 'package:quran_app/features/hadith/presentation/hadith_provider.dart';
import 'package:quran_app/features/hadith/presentation/hadith_screen.dart';
import 'package:quran_app/features/hadith/presentation/widgets/hadith_index_card.dart';

import 'support/fake_hadith_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const book = HadithBook(
    id: 1,
    slug: 'bukhari',
    nameAr: 'صحيح البخاري',
    nameEn: 'Sahih al-Bukhari',
    sortOrder: 1,
  );
  const withBaabs = HadithChapter(
    id: 10,
    bookId: 1,
    chapterNumber: 1,
    titleAr: 'كتاب بدء الوحى',
    titleEn: 'Revelation',
  );
  const withoutBaabs = HadithChapter(
    id: 11,
    bookId: 1,
    chapterNumber: 2,
    titleAr: 'كتاب بلا أبواب',
    titleEn: 'No Baabs',
  );
  const baab1 = HadithBaab(
    id: 1000,
    chapterId: 10,
    baabNumber: '1',
    titleAr: 'باب كيف كان بدء الوحى',
    titleEn: 'How the Revelation started',
  );
  const baab2 = HadithBaab(
    id: 1001,
    chapterId: 10,
    baabNumber: '2',
    titleAr: 'باب عنوان فقط',
    titleEn: 'Heading only',
  );
  Hadith hadith(int id, int chapterId, int? baabId, String arabic) => Hadith(
    id: id,
    bookId: 1,
    chapterId: chapterId,
    baabId: baabId,
    hadithNumber: id,
    reference: 'Sahih al-Bukhari $id',
    inBookReference: null,
    narrator: null,
    arabicText: arabic,
    translationText: null,
    grade: null,
  );
  final leadIn = hadith(100, 10, null, 'حديث قبل الأبواب');
  final inBaab1 = hadith(101, 10, 1000, 'حديث في الباب الأول');
  final plain = hadith(102, 11, null, 'حديث في كتاب بلا أبواب');

  Widget buildApp() {
    return ChangeNotifierProvider(
      create: (_) => HadithProvider(
        FakeHadithRepository(
          books: const [book],
          chapters: const [withBaabs, withoutBaabs],
          baabs: const [baab1, baab2],
          hadiths: [leadIn, inBaab1, plain],
        ),
        books: const [book],
      ),
      child: MaterialApp(home: HadithScreen(onSwitchDestination: (_) {})),
    );
  }

  Future<void> openChapter(WidgetTester tester, String title) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('صحيح البخاري'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining(title).last);
    await tester.pumpAndSettle();
  }

  testWidgets('a Kitab with Baabs opens its Baab list', (tester) async {
    await openChapter(tester, 'كتاب بدء الوحى');

    expect(find.byType(HadithBaabListScreen), findsOneWidget);
    expect(find.textContaining(baab1.titleAr!), findsOneWidget);
    // Heading-only Baabs are listed, as sunnah.com lists them.
    expect(find.textContaining(baab2.titleAr!), findsOneWidget);
  });

  testWidgets('a Baab opens only its own hadiths', (tester) async {
    await openChapter(tester, 'كتاب بدء الوحى');
    await tester.tap(find.textContaining(baab1.titleAr!));
    await tester.pumpAndSettle();

    expect(find.byType(HadithListScreen), findsOneWidget);
    expect(find.textContaining(inBaab1.arabicText), findsWidgets);
    expect(find.textContaining(leadIn.arabicText), findsNothing);
  });

  testWidgets('a heading-only Baab is not tappable', (tester) async {
    await openChapter(tester, 'كتاب بدء الوحى');
    await tester.tap(find.textContaining(baab2.titleAr!));
    await tester.pumpAndSettle();

    expect(find.byType(HadithListScreen), findsNothing);
  });

  testWidgets('hadith before the first Baab stay reachable', (tester) async {
    await openChapter(tester, 'كتاب بدء الوحى');
    await tester.tap(find.byType(HadithIndexCard).first);
    await tester.pumpAndSettle();

    expect(find.textContaining(leadIn.arabicText), findsWidgets);
    expect(find.textContaining(inBaab1.arabicText), findsNothing);
  });

  testWidgets('a Kitab without Baabs goes straight to its hadith list', (
    tester,
  ) async {
    await openChapter(tester, 'كتاب بلا أبواب');

    expect(find.byType(HadithBaabListScreen), findsNothing);
    expect(find.byType(HadithListScreen), findsOneWidget);
    expect(find.textContaining(plain.arabicText), findsWidgets);
  });

  testWidgets('every level shows its database number, forward and back', (
    tester,
  ) async {
    await openChapter(tester, 'كتاب بدء الوحى');
    // Kitab heading on the Baab list, Baab rows carry their own numbers.
    expect(find.text('كتاب 1: كتاب بدء الوحى'), findsOneWidget);

    await tester.tap(find.textContaining(baab1.titleAr!));
    await tester.pumpAndSettle();
    expect(find.text('باب 1: باب كيف كان بدء الوحى'), findsOneWidget);

    await tester.tap(find.text('حديث رقم 101'));
    await tester.pumpAndSettle();
    // Detail: book, Kitab and Baab by title only, then the hadith number —
    // no English reference line.
    expect(find.text('صحيح البخاري'), findsOneWidget);
    expect(find.text('كتاب بدء الوحى'), findsOneWidget);
    expect(find.text('باب كيف كان بدء الوحى'), findsOneWidget);
    expect(find.text('حديث رقم 101'), findsOneWidget);
    expect(find.text('Sahih al-Bukhari 101'), findsNothing);
    // ...top to bottom in hierarchy order: Book, Kitab, Baab, number.
    final tops = [
      for (final text in [
        'صحيح البخاري',
        'كتاب بدء الوحى',
        'باب كيف كان بدء الوحى',
        'حديث رقم 101',
      ])
        tester.getTopLeft(find.text(text)).dy,
    ];
    expect(tops, orderedEquals([...tops]..sort()));

    // Back: the Baab's list, then the Baab list, headings unchanged.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('باب 1: باب كيف كان بدء الوحى'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('كتاب 1: كتاب بدء الوحى'), findsOneWidget);
  });
}
