// The Hadith screens keep their Arabic content right-to-left in every
// interface language, while their localized chrome — app bars, menus,
// dialogs, Latin card labels — reads in the interface language's own
// direction: left-to-right in Somali and English, right-to-left in Arabic.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/presentation/hadith_provider.dart';
import 'package:quran_app/features/hadith/presentation/hadith_screen.dart';
import 'package:quran_app/features/hadith/presentation/widgets/go_to_hadith_number_dialog.dart';
import 'package:quran_app/features/hadith/presentation/widgets/hadith_bottom_sheet.dart';
import 'package:quran_app/features/hadith/presentation/widgets/hadith_index_card.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:quran_app/l10n/somali_fallback_localizations.dart';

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
    narrator: null,
    arabicText: 'إنما الأعمال بالنيات',
    translationText: null,
    grade: null,
  );

  TextDirection directionAt(WidgetTester tester, Finder finder) =>
      Directionality.of(tester.element(finder));

  Finder inAppBar(String text) =>
      find.descendant(of: find.byType(AppBar), matching: find.text(text));

  Widget app(Locale locale, Widget home) => ChangeNotifierProvider(
    create: (_) => HadithProvider(
      FakeHadithRepository(
        books: const [bukhari],
        chapters: const [revelation],
        hadiths: const [hadith1],
      ),
      books: const [bukhari],
    ),
    child: MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        ...AppLocalizations.localizationsDelegates,
        ...somaliFallbackDelegates,
      ],
      home: home,
    ),
  );

  for (final (locale, interface) in [
    (const Locale('en'), TextDirection.ltr),
    (const Locale('so'), TextDirection.ltr),
    (const Locale('ar'), TextDirection.rtl),
  ]) {
    final l10n = lookupAppLocalizations(locale);
    final language = locale.languageCode;

    testWidgets('[$language] app bars follow the interface, content stays '
        'right-to-left, from the book list through to the reader', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(locale, HadithScreen(onSwitchDestination: (_) {})),
      );
      await tester.pumpAndSettle();

      // Books: the localized title reads in the interface's direction; the
      // Arabic book cards stay right-to-left.
      expect(directionAt(tester, inAppBar(l10n.commonHadith)), interface);
      expect(directionAt(tester, find.text(bukhari.nameAr)), TextDirection.rtl);
      expect(
        tester.widget<Text>(find.text(bukhari.nameAr)).textDirection,
        TextDirection.rtl,
      );

      // Chapters (Fahras).
      await tester.tap(find.text(bukhari.nameAr));
      await tester.pumpAndSettle();
      expect(
        directionAt(tester, inAppBar(l10n.hadithTableOfContents)),
        interface,
      );
      expect(
        directionAt(tester, find.byType(HadithIndexCard).first),
        TextDirection.rtl,
      );

      // A chapter's hadith list: the app bar follows the interface, but its
      // title is the Arabic chapter heading and is shaped right-to-left.
      await tester.tap(find.byType(HadithIndexCard).first);
      await tester.pumpAndSettle();
      final heading = find.descendant(
        of: find.byType(AppBar),
        matching: find.text('كتاب 1: بدء الوحى'),
      );
      expect(directionAt(tester, heading), interface);
      expect(tester.widget<Text>(heading).textDirection, TextDirection.rtl);

      // The reader: the whole page stays right-to-left in every language.
      await tester.tap(find.text('حديث رقم 1'));
      await tester.pumpAndSettle();
      expect(
        directionAt(tester, find.text(hadith1.arabicText)),
        TextDirection.rtl,
      );
      expect(directionAt(tester, find.byType(AppBar)), TextDirection.rtl);
    });

    testWidgets('[$language] the reader\'s More sheet and the go-to-number '
        'dialog follow the interface', (tester) async {
      // Tall enough for the six-action sheet in the test font, whose glyphs
      // run larger than the app's own.
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        app(
          locale,
          Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  TextButton(
                    onPressed: () => showHadithBottomSheet(
                      context,
                      onSearchInBook: () {},
                      onTableOfContents: () {},
                      onGoToHadithNumber: () {},
                      onCopyTakhrij: () {},
                      onShare: () {},
                      onCreateFolder: () {},
                    ),
                    child: const Text('sheet'),
                  ),
                  TextButton(
                    onPressed: () => showDialog<int>(
                      context: context,
                      builder: (_) =>
                          const GoToHadithNumberDialog(numbers: {1, 2, 3}),
                    ),
                    child: const Text('dialog'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('sheet'));
      await tester.pumpAndSettle();
      final label = find.text(l10n.hadithSearchInThisBook);
      expect(directionAt(tester, label), interface);
      expect(tester.widget<Text>(label).textDirection, isNull);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tester.tap(find.text('dialog'));
      await tester.pumpAndSettle();
      expect(directionAt(tester, find.text(l10n.hadithGoToNumber)), interface);
      expect(directionAt(tester, find.byType(TextField)), interface);
    });
  }

  testWidgets('an index card shapes each line in its own text\'s direction', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            children: [
              HadithIndexCard(
                title: 'Before the first chapter',
                subtitle: 'باب: ما جاء في الصلاة',
                onTap: null,
              ),
            ],
          ),
        ),
      ),
    );

    expect(
      tester.widget<Text>(find.text('Before the first chapter')).textDirection,
      TextDirection.ltr,
    );
    expect(
      tester.widget<Text>(find.text('باب: ما جاء في الصلاة')).textDirection,
      TextDirection.rtl,
    );
  });
}
