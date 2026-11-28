// Entering the Hadith tab: the first time, the Nine Books (Book → Kitab →
// Baab → Hadith); after that, straight back on the hadith last read — across
// leaving the tab and restarting the app — with the Nine Books beneath it.
// Only "start from the beginning" forgets it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/features/hadith/data/hadith_progress_repository_impl.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/domain/hadith_reading_position.dart';
import 'package:quran_app/features/hadith/presentation/hadith_page.dart';
import 'package:quran_app/features/hadith/presentation/hadith_provider.dart';
import 'package:quran_app/features/hadith/presentation/hadith_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_hadith_repository.dart';

const _bukhari = HadithBook(
  id: 1,
  slug: 'bukhari',
  nameAr: 'صحيح البخاري',
  nameEn: 'Sahih al-Bukhari',
  sortOrder: 1,
);
const _muslim = HadithBook(
  id: 2,
  slug: 'muslim',
  nameAr: 'صحيح مسلم',
  nameEn: 'Sahih Muslim',
  sortOrder: 2,
);
const _chapter = HadithChapter(
  id: 10,
  bookId: 1,
  chapterNumber: 1,
  titleAr: 'بدء الوحى',
  titleEn: 'Revelation',
);
const _muslimChapter = HadithChapter(
  id: 20,
  bookId: 2,
  chapterNumber: 1,
  titleAr: 'الإيمان',
  titleEn: 'Faith',
);

Hadith _hadith(int id, {int bookId = 1, int chapterId = 10, String? key}) =>
    Hadith(
      id: id,
      bookId: bookId,
      chapterId: chapterId,
      hadithNumber: id,
      reference: 'ref $id',
      inBookReference: null,
      narrator: null,
      arabicText: 'نص الحديث $id',
      translationText: null,
      grade: null,
      hadithKey: key ?? 'book$bookId:$id',
    );

final _hadiths = [
  _hadith(100),
  _hadith(101),
  _hadith(102),
  _hadith(500, bookId: 2, chapterId: 20),
];

Finder _text(int id) =>
    find.textContaining('نص الحديث $id', findRichText: true);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;
  late HadithProgressRepositoryImpl progress;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    progress = HadithProgressRepositoryImpl(prefs);
  });

  /// The app as it starts: a provider seeded from whatever the last launch
  /// persisted, and a Mushaf-like host with the button that opens Hadith.
  Future<void> launchApp(WidgetTester tester, {List<Hadith>? hadiths}) async {
    final saved = await progress.getLastPosition();
    await tester.pumpWidget(
      ChangeNotifierProvider(
        // A new provider per launch — nothing carried over in memory.
        key: UniqueKey(),
        create: (_) => HadithProvider(
          FakeHadithRepository(
            books: const [_bukhari, _muslim],
            chapters: const [_chapter, _muslimChapter],
            hadiths: hadiths ?? _hadiths,
          ),
          books: const [_bukhari, _muslim],
          progress: progress,
          initialPosition: saved,
        ),
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () =>
                      HadithScreen.open(context, onSwitchDestination: (_) {}),
                  child: const Text('open hadith'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openHadith(WidgetTester tester) async {
    await tester.tap(find.text('open hadith'));
    await tester.pumpAndSettle();
  }

  /// Back out of the whole Hadith feature to the host.
  Future<void> closeHadith(WidgetTester tester) async {
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .popUntil((route) => route.isFirst);
    await tester.pumpAndSettle();
  }

  Future<void> swipeToNext(WidgetTester tester) async {
    await tester.drag(
      find.byKey(const Key('hadith-reader-page-view')),
      const Offset(600, 0),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('nothing read yet: opening Hadith shows the Nine Books', (
    tester,
  ) async {
    await launchApp(tester);
    await openHadith(tester);
    expect(find.byType(HadithScreen), findsOneWidget);
    expect(find.byType(HadithPage), findsNothing);
  });

  /// Back from the top screen.
  Future<void> back(WidgetTester tester) async {
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
  }

  testWidgets('a saved hadith reopens directly, the Nine Books beneath it', (
    tester,
  ) async {
    await progress.savePosition(
      const HadithReadingPosition(
        bookId: 2,
        chapterId: 20,
        hadithId: 500,
        hadithKey: 'book2:500',
      ),
    );
    await launchApp(tester);
    await openHadith(tester);
    expect(find.byType(HadithPage), findsOneWidget);
    expect(_text(500), findsOneWidget);

    // No Book, Kitab or Baab to pick again — but Back still leads there.
    await back(tester);
    expect(find.byType(HadithPage), findsNothing);
    expect(find.byType(HadithScreen), findsOneWidget);
  });

  testWidgets('leaving the tab and coming back, or restarting, reopens the '
      'hadith being read', (tester) async {
    await launchApp(tester);
    await openHadith(tester);
    final context = tester.element(find.byType(HadithScreen));
    // Not awaited: the route's Future resolves only once it is popped.
    // ignore: unawaited_futures
    HadithPage.show(
      context,
      book: _bukhari,
      initialHadithId: 100,
      onSwitchDestination: (_) {},
    );
    await tester.pumpAndSettle();
    await swipeToNext(tester);
    expect(_text(101), findsOneWidget);
    expect((await progress.getLastPosition())!.hadithKey, 'book1:101');

    // Another tab, then Hadith again.
    await closeHadith(tester);
    await openHadith(tester);
    expect(_text(101), findsOneWidget);

    // A restart: a new provider seeded only from storage.
    await closeHadith(tester);
    await launchApp(tester);
    await openHadith(tester);
    expect(find.byType(HadithPage), findsOneWidget);
    expect(_text(101), findsOneWidget);
  });

  testWidgets('a saved hadith no longer in the database opens the Nine Books', (
    tester,
  ) async {
    await progress.savePosition(
      const HadithReadingPosition(
        bookId: 1,
        chapterId: 10,
        hadithId: 999,
        hadithKey: 'book1:999',
      ),
    );
    await launchApp(tester);
    await openHadith(tester);
    expect(find.byType(HadithScreen), findsOneWidget);
    expect(find.byType(HadithPage), findsNothing);
  });

  testWidgets('only "start from the beginning" resets it', (tester) async {
    await progress.savePosition(
      const HadithReadingPosition(
        bookId: 1,
        chapterId: 10,
        hadithId: 102,
        hadithKey: 'book1:102',
      ),
    );
    await launchApp(tester);
    await openHadith(tester);
    expect(_text(102), findsOneWidget);
    await back(tester);

    // Cancelled: nothing forgotten.
    await tester.tap(find.byKey(const Key('hadith-start-over')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextButton).first);
    await tester.pumpAndSettle();
    expect(await progress.getLastPosition(), isNotNull);

    await tester.tap(find.byKey(const Key('hadith-start-over')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hadith-start-over-confirm')));
    await tester.pumpAndSettle();
    expect(await progress.getLastPosition(), isNull);

    // From the beginning: the Nine Books, now and after a restart.
    await closeHadith(tester);
    await openHadith(tester);
    expect(find.byType(HadithScreen), findsOneWidget);
    expect(find.byType(HadithPage), findsNothing);
    await closeHadith(tester);
    await launchApp(tester);
    await openHadith(tester);
    expect(find.byType(HadithPage), findsNothing);
  });
}
