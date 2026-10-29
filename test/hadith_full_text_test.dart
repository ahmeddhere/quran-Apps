// The reader shows a hadith whole, as sunnah.com prints it: for ~9,200
// hadiths the stored `arabic_text` stops short and the rest sits in
// `sunnah_hadith_text.arabic_after` (Sahih al-Bukhari 2's closing words from
// 'Aisha among them). That rest must follow on the same page, never cut.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/domain/hadith_scholarly.dart';
import 'package:quran_app/features/hadith/presentation/hadith_page.dart';
import 'package:quran_app/features/hadith/presentation/hadith_provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:wakelock_plus_platform_interface/wakelock_plus_platform_interface.dart';

import 'support/fake_hadith_repository.dart';

class _NoWakelock extends WakelockPlusPlatformInterface {
  @override
  Future<void> toggle({required bool enable}) async {}

  @override
  Future<bool> get enabled async => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => wakelockPlusPlatformInstance = _NoWakelock());
  tearDown(
    () => wakelockPlusPlatformInstance = WakelockPlusPlatformInterface.instance,
  );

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
    titleAr: 'كتاب بدء الوحى',
    titleEn: 'Revelation',
  );
  const hadith2 = Hadith(
    id: 101,
    bookId: 1,
    chapterId: 10,
    hadithNumber: 2,
    reference: 'Sahih al-Bukhari 2',
    inBookReference: 'Book 1, Hadith 2',
    narrator: "'Aisha",
    arabicText: 'فَيَفْصِمُ عَنِّي وَقَدْ وَعَيْتُ عَنْهُ مَا قَالَ',
    translationText: null,
    grade: null,
    hadithKey: 'bukhari:2',
  );
  const after = 'قَالَتْ عَائِشَةُ رضى الله عنها وَلَقَدْ رَأَيْتُهُ';

  Future<void> open(
    WidgetTester tester, {
    required bool withRest,
    String arabicAfter = after,
  }) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => HadithProvider(
          FakeHadithRepository(
            books: const [bukhari],
            chapters: const [revelation],
            hadiths: const [hadith2],
            fullTexts: withRest
                ? {
                    'bukhari:2': HadithFullText(
                      arabicAfter: arabicAfter,
                      englishFull: 'The English sunnah.com prints.',
                    ),
                  }
                : const {},
          ),
          books: const [bukhari],
        ),
        child: MaterialApp(
          home: HadithPage(
            book: bukhari,
            initialHadithId: hadith2.id,
            onSwitchDestination: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the text sunnah.com prints after the stored text follows it', (
    tester,
  ) async {
    await open(tester, withRest: true);
    final body = find.textContaining(hadith2.arabicText, findRichText: true);
    expect(body, findsOneWidget);
    final text = tester.widget<RichText>(body).text.toPlainText();
    expect(text, contains(after));
    expect(
      text.indexOf(after),
      greaterThan(text.indexOf(hadith2.arabicText)),
    );
  });

  testWidgets('a hadith with no stored English shows sunnah.com\'s', (
    tester,
  ) async {
    await open(tester, withRest: true);
    // Translation starts hidden; the globe in the app bar shows it.
    await tester.tap(find.byTooltip('Show translation'));
    await tester.pumpAndSettle();
    expect(find.text('The English sunnah.com prints.'), findsOneWidget);
  });

  testWidgets("al-Bukhari's own remark is left to شرح, not added to the "
      'hadith', (tester) async {
    await open(
      tester,
      withRest: true,
      arabicAfter: '$after ‏.‏ قَالَ أَبُو عَبْدِ اللَّهِ وَلَمْ يَقُلْ غُنْدَرٌ',
    );
    final body = find.textContaining(hadith2.arabicText, findRichText: true);
    final text = tester.widget<RichText>(body).text.toPlainText();
    expect(text, contains(after));
    expect(text, isNot(contains('أَبُو عَبْدِ اللَّهِ')));
  });

  testWidgets('a hadith with nothing more shows its stored text alone', (
    tester,
  ) async {
    await open(tester, withRest: false);
    final body = find.textContaining(hadith2.arabicText, findRichText: true);
    expect(body, findsOneWidget);
    expect(
      tester.widget<RichText>(body).text.toPlainText(),
      isNot(contains(after)),
    );
  });
}
