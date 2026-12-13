// The Hadith reader's audio, laid out as the Mushaf's: a floating headphone
// button for the hadith on screen, and in its place the mini player only
// while a recording is loading, playing, paused or could not be had.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/audio/audio_format_policy.dart';
import 'package:quran_app/features/hadith/data/hadith_audio_config.dart';
import 'package:quran_app/features/hadith/data/hadith_audio_controller.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/presentation/hadith_page.dart';
import 'package:quran_app/features/hadith/presentation/hadith_provider.dart';
import 'package:quran_app/l10n/l10n.dart';

import 'support/fake_audio_player_engine.dart';
import 'support/fake_hadith_repository.dart';

final AppLocalizations english = lookupAppLocalizations(const Locale('en'));

void main() {
  // These fakes serve any file name; Opus-first ordering is covered by
  // audio_format_policy_test.dart, so here the declared format is asked.
  setUpAll(() => AudioFormatPolicy.debugPlaysOpusOverride = false);
  tearDownAll(() => AudioFormatPolicy.debugPlaysOpusOverride = null);
  setUp(AudioFormatAvailability.instance.clear);

  TestWidgetsFlutterBinding.ensureInitialized();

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

  late Directory cache;
  late List<Uri> requested;

  setUp(() {
    cache = Directory.systemTemp.createTempSync('hadith_audio_reader_test');
    requested = [];
  });

  tearDown(() {
    if (cache.existsSync()) cache.deleteSync(recursive: true);
  });

  HadithAudioController buildController(int status) => HadithAudioController(
    engine: FakeAudioPlayerEngine()
      ..durationsToReturn = [const Duration(seconds: 75)],
    cacheDirectory: cache,
    client: MockClient((request) async {
      requested.add(request.url);
      return status == 200
          ? http.Response.bytes([1, 2], 200)
          : http.Response('', status);
    }),
    config: HadithAudioConfig(
      baseUrl: Uri.parse('https://example.org/Hadith_audio'),
    ),
  );

  const hadith2 = Hadith(
    id: 101,
    bookId: 1,
    chapterId: 10,
    hadithNumber: 2,
    reference: 'Sahih al-Bukhari 2',
    inBookReference: 'Book 1, Hadith 2',
    narrator: null,
    arabicText: 'كيف يأتيك الوحي',
    translationText: null,
    grade: null,
  );

  Widget buildApp({
    HadithAudioController? audio,
    List<Hadith> hadiths = const [hadith1],
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => HadithProvider(
            FakeHadithRepository(
              books: const [bukhari],
              chapters: const [chapter],
              hadiths: hadiths,
            ),
            books: const [bukhari],
          ),
        ),
        if (audio != null)
          ChangeNotifierProvider<HadithAudioController?>.value(value: audio),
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

  /// Taps Play and lets the fetch (real file IO) finish.
  Future<void> tapPlay(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('hadith-audio-button')));
    // The fetch's IO completes in real time, but each continuation runs in
    // the test's fake zone: alternate the two until it has gone all the way.
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
  }

  testWidgets('no player, no audio controls — the page reads as before', (
    tester,
  ) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('hadith-audio-button')), findsNothing);
    expect(find.byKey(const Key('hadith-audio-bar')), findsNothing);
  });

  testWidgets(
    'Play fetches the hadith\'s four-digit file and brings up the bar',
    (tester) async {
      final audio = buildController(200);
      await tester.pumpWidget(buildApp(audio: audio));
      await tester.pumpAndSettle();

      // Idle: the button is there, the bar is not.
      expect(find.byKey(const Key('hadith-audio-button')), findsOneWidget);
      expect(find.byKey(const Key('hadith-audio-bar')), findsNothing);

      await tapPlay(tester);

      expect(
        requested.single.toString(),
        'https://example.org/Hadith_audio/bukhari/0001.mp3',
      );
      expect(audio.phase, HadithAudioPhase.playing);
      expect(find.byKey(const Key('hadith-audio-bar')), findsOneWidget);
      // The player takes the headphone button's place, as on the Mushaf.
      expect(find.byKey(const Key('hadith-audio-button')), findsNothing);
      // The Mushaf player's head: the book in bold over the hadith's number.
      expect(
        tester.widget<Text>(find.byKey(const Key('hadith-audio-title'))).data,
        bukhari.nameEn,
      );
      expect(find.byKey(const Key('hadith-audio-subtitle')), findsOneWidget);
      expect(find.byKey(const Key('hadith-audio-slider')), findsNothing);
      // The Mushaf player's row: no 10 s skips, but Repeat and the range.
      expect(find.byKey(const Key('hadith-audio-forward')), findsNothing);
      expect(find.byKey(const Key('hadith-audio-rewind')), findsNothing);
      expect(find.byKey(const Key('hadith-audio-range')), findsOneWidget);
      await tester.tap(find.byKey(const Key('hadith-audio-repeat')));
      await tester.pump();
      expect(audio.eachRepeat, 2);
      expect(
        find.descendant(
          of: find.byKey(const Key('hadith-audio-repeat')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      // The hadith text itself is untouched.
      expect(find.text(hadith1.arabicText), findsOneWidget);

      // The bar's own button pauses, and the bar stays up while paused.
      await tester.tap(find.byKey(const Key('hadith-audio-play-pause')));
      await tester.pump();
      expect(audio.phase, HadithAudioPhase.paused);
      expect(find.byKey(const Key('hadith-audio-bar')), findsOneWidget);

      // Stop takes the bar away and brings the headphone button back.
      await tester.tap(find.byKey(const Key('hadith-audio-stop')));
      await tester.pump();
      expect(audio.isActive, isFalse);
      expect(find.byKey(const Key('hadith-audio-bar')), findsNothing);
      expect(find.byKey(const Key('hadith-audio-button')), findsOneWidget);

      await tester.runAsync(audio.close);
    },
  );

  testWidgets('a hadith not on the server says so, with Retry', (tester) async {
    final audio = buildController(404);
    await tester.pumpWidget(buildApp(audio: audio));
    await tester.pumpAndSettle();

    await tapPlay(tester);

    expect(audio.phase, HadithAudioPhase.failed);
    expect(find.text(english.hadithAudioNotRecorded), findsOneWidget);
    // Play is Retry: it asks the server again.
    await tester.tap(find.byKey(const Key('hadith-audio-play-pause')));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    // One ask per Play, in the declared format (then its fallbacks).
    expect(requested.where((u) => u.path.endsWith('.mp3')), hasLength(2));

    await tester.runAsync(audio.close);
  });

  testWidgets('Next plays the following hadith and turns the page to it', (
    tester,
  ) async {
    final audio = buildController(200);
    await tester.pumpWidget(
      buildApp(audio: audio, hadiths: const [hadith1, hadith2]),
    );
    await tester.pumpAndSettle();
    await tapPlay(tester);
    expect(audio.track?.hadith.id, hadith1.id);

    await tester.tap(find.byKey(const Key('hadith-audio-next')));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }

    expect(audio.track?.hadith.id, hadith2.id);
    expect(audio.phase, HadithAudioPhase.playing);
    expect(requested.last.toString(), endsWith('/bukhari/0002.mp3'));
    expect(find.text(hadith2.arabicText), findsOneWidget);
    // Page 0 is the Kitab's title page, so the second hadith is page 2.
    expect(_pageIndex(tester), 2);

    await tester.runAsync(audio.close);
  });

  testWidgets(
    'a tap hides the bottom nav and player, keeping the top bar and tools',
    (tester) async {
      final audio = buildController(200);
      await tester.pumpWidget(buildApp(audio: audio));
      await tester.pumpAndSettle();

      final translation = find.byTooltip(english.commonShowTranslation);
      bool navHidden() => tester
          .widgetList<IgnorePointer>(
            find.ancestor(
              of: find.byKey(const Key('hadith-audio-button')),
              matching: find.byType(IgnorePointer),
            ),
          )
          .any((w) => w.ignoring);
      expect(translation, findsOneWidget);
      expect(navHidden(), isFalse);

      await tester.tap(find.text(hadith1.arabicText));
      await tester.pumpAndSettle();
      // The top bar and the study tools stay.
      expect(translation, findsOneWidget);
      expect(find.text('تخريج'), findsOneWidget);
      expect(navHidden(), isTrue);
      // The page itself is still there to read.
      expect(find.text(hadith1.arabicText), findsOneWidget);

      await tester.tap(find.text(hadith1.arabicText));
      await tester.pumpAndSettle();
      expect(translation, findsOneWidget);
      expect(navHidden(), isFalse);

      // Hidden, Back brings the menus back instead of leaving the reader.
      await tester.tap(find.text(hadith1.arabicText));
      await tester.pumpAndSettle();
      expect(navHidden(), isTrue);
      expect(translation, findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(navHidden(), isFalse);
      expect(find.text(hadith1.arabicText), findsOneWidget);

      await tester.runAsync(audio.close);
    },
  );

  testWidgets('the range sheet plays From to To', (tester) async {
    final audio = buildController(200);
    await tester.pumpWidget(
      buildApp(audio: audio, hadiths: const [hadith1, hadith2]),
    );
    await tester.pumpAndSettle();
    await tapPlay(tester);

    await tester.tap(find.byKey(const Key('hadith-audio-range')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hadith-range-from')), findsOneWidget);
    expect(find.byKey(const Key('hadith-range-to')), findsOneWidget);
    await tester.tap(find.byKey(const Key('hadith-range-play')));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }

    final range = audio.range!;
    expect((range.first, range.last), (0, 0));
    expect(range.onlyRange, isTrue);

    await tester.runAsync(audio.close);
  });
}

int _pageIndex(WidgetTester tester) => tester
    .widget<PageView>(find.byKey(const Key('hadith-reader-page-view')))
    .controller!
    .page!
    .round();
