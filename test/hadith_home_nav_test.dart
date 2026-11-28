// The Hadith reader's Home button (the Nine Books) — from a reader opened
// inside the feature, and from one opened straight from outside it (the
// daily reminder card on Maktabadda), which has no Nine Books below it.

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/presentation/hadith_page.dart';
import 'package:quran_app/features/hadith/presentation/hadith_provider.dart';
import 'package:quran_app/features/hadith/presentation/hadith_screen.dart';
import 'package:quran_app/l10n/l10n.dart';

import 'support/fake_hadith_repository.dart';

void main() {
  const bukhari = HadithBook(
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
    titleAr: 'بدء الوحى',
    titleEn: 'Revelation',
  );
  const hadith = Hadith(
    id: 100,
    bookId: 1,
    chapterId: 10,
    hadithNumber: 1,
    reference: 'Sahih al-Bukhari 1',
    inBookReference: 'Book 1, Hadith 1',
    narrator: null,
    arabicText: 'إنما الأعمال بالنيات',
    translationText: null,
    grade: null,
  );

  /// An app whose first screen stands in for Maktabadda: [open] is what its
  /// button does.
  Widget buildApp(void Function(BuildContext) open) => ChangeNotifierProvider(
    create: (_) => HadithProvider(
      FakeHadithRepository(
        books: const [bukhari],
        chapters: const [chapter],
        hadiths: const [hadith],
      ),
      books: const [bukhari],
    ),
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => open(context),
              child: const Text('origin'),
            ),
          ),
        ),
      ),
    ),
  );

  void openReader(BuildContext context) => HadithPage.show(
    context,
    book: bukhari,
    initialHadithId: hadith.id,
    onSwitchDestination: (_) {},
  );

  Future<void> tapHome(WidgetTester tester) async {
    await tester.tap(find.byIcon(FlutterRemix.home_line).last);
    await tester.pumpAndSettle();
  }

  testWidgets('from outside the feature, Home opens the Nine Books', (
    tester,
  ) async {
    await tester.pumpWidget(buildApp(openReader));
    await tester.tap(find.text('origin'));
    await tester.pumpAndSettle();
    expect(find.byType(HadithPage), findsOneWidget);

    await tapHome(tester);

    // Not a blank screen: the Nine Books, in the reader's place.
    expect(find.byType(HadithScreen), findsOneWidget);
    expect(find.byType(HadithPage), findsNothing);

    // Back returns to where the reader was opened from.
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pop();
    await tester.pumpAndSettle();
    expect(find.text('origin'), findsOneWidget);
    expect(HadithScreen.isOnStack, isFalse);
  });

  testWidgets('inside the feature, Home goes back to the Nine Books', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildApp(
        (context) =>
            HadithScreen.show(context, onSwitchDestination: (_) {}),
      ),
    );
    await tester.tap(find.text('origin'));
    await tester.pumpAndSettle();
    expect(HadithScreen.isOnStack, isTrue);
    openReader(tester.element(find.byType(HadithScreen)));
    await tester.pumpAndSettle();
    expect(find.byType(HadithPage), findsOneWidget);

    await tapHome(tester);

    expect(find.byType(HadithScreen), findsOneWidget);
    expect(find.byType(HadithPage), findsNothing);
    // Popped back to the one already there, not a second pushed on top.
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pop();
    await tester.pumpAndSettle();
    expect(find.text('origin'), findsOneWidget);
  });
}
