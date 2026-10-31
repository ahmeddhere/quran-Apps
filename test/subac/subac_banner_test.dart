// The Subac AI pill: icons only, through a listened session to its end pill
// (score, ↻ for the weak ayahs, ✓ to finish).
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/audio/data/audio_download_controller.dart';
import 'package:quran_app/features/audio/data/audio_playback_service.dart';
import 'package:quran_app/features/audio/data/audio_queue.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/audio/domain/audio_file_naming.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/audio/domain/reciter.dart';
import 'package:quran_app/features/quran/domain/surah.dart';
import 'package:quran_app/features/subac/data/subac_controller.dart';
import 'package:quran_app/features/subac/domain/subac_phase.dart';
import 'package:quran_app/features/subac/domain/subac_setup.dart';
import 'package:quran_app/features/subac/presentation/widgets/subac_turn_banner.dart';
import 'package:quran_app/l10n/l10n.dart';

import '../hifz/hifz_fakes.dart';
import '../support/fake_audio_player_engine.dart';
import '../support/fake_quran_metadata_repository.dart';

Surah _surah(int number, int ayahCount) => Surah(
  number: number,
  arabicName: 'surah $number',
  transliteration: 'Surah $number',
  meaning: 'Surah $number',
  ayahCount: ayahCount,
  revelationType: RevelationType.meccan,
  startPage: 1,
);

const _reciter = Reciter(
  id: 1,
  name: 'Test Reciter',
  baseUrl: 'https://everyayah.com/data/Test_Reciter_128kbps/',
  isGapless: false,
);

void main() {
  final metadata = FakeQuranMetadataRepository([_surah(1, 7), _surah(2, 5)]);
  late Directory dir;
  late FakeAudioPlayerEngine engine;
  late SubacController subac;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('subac_banner_test');
    for (var a = 1; a <= 4; a++) {
      File(
        p.join(dir.path, AudioFileNaming.fileNameFor(1, a, 'mp3')),
      ).writeAsBytesSync([1]);
    }
  });
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  Future<void> pump(WidgetTester tester, FakeEar ear) async {
    final queue = AudioQueue(
      _reciter,
      const AyahPosition(1, 1),
      const AyahPosition(2, 5),
      quranMetadata: metadata,
      audioDirectory: dir,
    );
    engine = FakeAudioPlayerEngine()
      ..durationsToReturn = [const Duration(seconds: 4)];
    final service = AudioPlaybackService(queue: queue, engine: engine);
    subac = SubacController(
      playback: service,
      playbackState: PlaybackStateRepository(service),
      quranMetadata: metadata,
      ear: ear,
      words: FakeSource(),
    );
    // A reader who taps the mic as soon as it is their turn.
    subac.addListener(() {
      if (subac.awaitingTap) subac.startListening();
    });
    addTearDown(subac.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: MultiProvider(
          providers: [
            ChangeNotifierProvider<SubacController>.value(value: subac),
            ChangeNotifierProvider<AudioDownloadController?>.value(value: null),
          ],
          child: const Scaffold(body: Center(child: SubacTurnBanner())),
        ),
      ),
    );
  }

  const setup = SubacSetup(
    start: AyahPosition(1, 1),
    end: AyahPosition(1, 2),
    reciterStarts: true,
  );

  testWidgets('the reciter\'s turn is an icon, the reader\'s a red mic and ✓', (
    tester,
  ) async {
    await pump(tester, FakeEar(script: [Try.good]));
    unawaited(subac.start(setup));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byIcon(FlutterRemix.headphone_line), findsOneWidget);
    expect(find.byIcon(FlutterRemix.mic_fill), findsNothing);

    engine.fireCompleted();
    await tester.pump(const Duration(milliseconds: 100));
    expect(subac.phase, SubacPhase.userReading);
    expect(find.byIcon(FlutterRemix.mic_fill), findsOneWidget);
    expect(find.byTooltip('Done'), findsOneWidget);
    expect(find.byTooltip('Stop'), findsOneWidget);
    expect(find.byTooltip('Pause'), findsOneWidget);

    unawaited(subac.stop());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the end pill shows the tally and ✓; with a weak ayah, ↻ too', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(tester, FakeEar(script: [Try.bad, Try.bad, Try.bad]));
    unawaited(subac.start(setup));
    await tester.pump(const Duration(milliseconds: 100));
    engine.fireCompleted();
    await tester.pump(const Duration(milliseconds: 100));
    for (var t = 0; t < 3; t++) {
      await tester.pump(const Duration(seconds: 1));
      // Words left to fix keep the mic open: the reader taps ✓.
      unawaited(subac.finishTurn());
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(SubacController.betweenTries);
    }
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 100));

    expect(subac.phase, SubacPhase.completed);
    // The tally: nothing right, nothing fixed, one ayah that needed a hint —
    // three figures, each next to its own colour.
    expect(find.text('0'), findsNWidgets(2));
    expect(find.text('1'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        '0 right, 0 fixed on a second try, 1 needed a hint',
      ),
      findsOneWidget,
    );
    expect(find.byTooltip('Repeat weak ayahs'), findsOneWidget);
    expect(find.byTooltip('Done'), findsOneWidget);

    await tester.tap(find.byTooltip('Done'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(subac.isActive, isFalse);
    handle.dispose();
  });
}
