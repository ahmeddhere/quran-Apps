// The Macalin pill: what a child or an older reader sees at each moment of a
// lesson — icons only, a mic only on their turn.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/hifz/data/hifz_controller.dart';
import 'package:quran_app/features/hifz/presentation/widgets/macalin_card.dart';
import 'package:quran_app/l10n/l10n.dart';

import 'hifz_fakes.dart';

void main() {
  late FakeTeacher teacher;
  late FakeEar ear;
  late HifzController hifz;

  Future<void> pump(WidgetTester tester, {bool reduceMotion = false}) async {
    teacher = FakeTeacher();
    ear = FakeEar(fallback: Try.silent);
    hifz = HifzController(teacher: teacher, ear: ear, source: FakeSource());
    // A reader who taps the mic as soon as it is their turn.
    hifz.addListener(() {
      if (hifz.phase == HifzPhase.yourTurn) hifz.startTurn();
    });
    addTearDown(hifz.dispose);
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          disableAnimations: reduceMotion,
          size: const Size(390, 800),
        ),
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: ChangeNotifierProvider<HifzController>.value(
            value: hifz,
            child: const Scaffold(body: Center(child: MacalinCard())),
          ),
        ),
      ),
    );
  }

  HifzSettings ayah38() =>
      const HifzSettings(from: AyahPosition(1, 3), to: AyahPosition(1, 3));

  testWidgets('nothing shows when there is no lesson', (tester) async {
    await pump(tester);
    expect(find.byIcon(FlutterRemix.headphone_line), findsNothing);
    expect(find.byIcon(FlutterRemix.mic_fill), findsNothing);
  });

  testWidgets('the teacher recites: a headphones icon, no mic, no Done', (
    tester,
  ) async {
    await pump(tester);
    unawaited(hifz.start(ayah38()));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byIcon(FlutterRemix.headphone_line), findsOneWidget);
    expect(find.byIcon(FlutterRemix.mic_fill), findsNothing);
    expect(find.byTooltip('Done'), findsNothing);
    expect(find.byType(Text), findsNothing, reason: 'icons only');
    unawaited(hifz.stop());
    await tester.pump();
  });

  testWidgets(
    'your turn: the mic is only a light; Done is the button that ends it',
    (tester) async {
      await pump(tester);
      unawaited(hifz.start(ayah38()));
      await tester.pump(FakeTeacher.length + const Duration(milliseconds: 600));

      expect(hifz.phase, HifzPhase.student);
      expect(find.byIcon(FlutterRemix.mic_fill), findsOneWidget);

      // Tapping the red mic — what a reader does to "start recording" — must
      // not end the turn.
      await tester.tap(find.byIcon(FlutterRemix.mic_fill));
      await tester.pump(const Duration(milliseconds: 300));
      expect(hifz.phase, HifzPhase.student, reason: 'the mic is not a button');

      // Done is a real icon button, at least 48 px.
      final done = find.byTooltip('Done');
      expect(done, findsOneWidget);
      expect(tester.getSize(done).height, greaterThanOrEqualTo(48));

      await tester.tap(done);
      await tester.pump();
      expect(hifz.phase, anyOf(HifzPhase.checking, HifzPhase.feedback));
      unawaited(hifz.stop());
      await tester.pump(const Duration(seconds: 3));
    },
  );

  testWidgets('the mic halo follows the voice level', (tester) async {
    await pump(tester);
    unawaited(hifz.start(ayah38()));
    await tester.pump(FakeTeacher.length + const Duration(milliseconds: 600));

    Size halo() => tester.getSize(
      find
          .descendant(
            of: find.byType(MacalinCard),
            matching: find.byType(Container),
          )
          .evaluate()
          .map((e) => find.byWidget(e.widget))
          .where(
            (f) => tester.getSize(f).width > 53 && tester.getSize(f).width < 80,
          )
          .first,
    );

    ear.level.value = 0;
    await tester.pump();
    final quiet = halo().width;
    ear.level.value = 1;
    await tester.pump();
    expect(
      halo().width,
      greaterThan(quiet),
      reason: 'louder voice, bigger halo',
    );
    unawaited(hifz.stop());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('a screen reader hears the change as it happens', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    unawaited(hifz.start(ayah38()));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byIcon(FlutterRemix.headphone_line), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    final listen = tester.getSemantics(find.bySemanticsLabel('Listen. Ayah 3'));
    expect(listen.flagsCollection.isLiveRegion, isTrue);
    unawaited(hifz.stop());
    await tester.pump();
    handle.dispose();
  });

  testWidgets('reduced motion: the card is there at once, nothing scales in', (
    tester,
  ) async {
    await pump(tester, reduceMotion: true);
    unawaited(hifz.start(ayah38()));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.byIcon(FlutterRemix.headphone_line), findsOneWidget);
    unawaited(hifz.stop());
    await tester.pump();
  });

  testWidgets('a Stop mark on the card ends the lesson at any moment', (
    tester,
  ) async {
    await pump(tester);
    unawaited(hifz.start(ayah38()));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byIcon(FlutterRemix.headphone_line), findsOneWidget);

    await tester.tap(find.byTooltip('Stop'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(hifz.isActive, isFalse);
    await tester.pump(
      const Duration(milliseconds: 500),
    ); // the card finishes fading out
    expect(find.byIcon(FlutterRemix.headphone_line), findsNothing);
  });

  testWidgets(
    'the end of a lesson is the same pill: result as a number, Done',
    (tester) async {
      teacher = FakeTeacher();
      ear = FakeEar();
      hifz = HifzController(teacher: teacher, ear: ear, source: FakeSource());
      // A reader who taps the mic as soon as it is their turn.
      hifz.addListener(() {
        if (hifz.phase == HifzPhase.yourTurn) hifz.startTurn();
      });
      addTearDown(hifz.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: ChangeNotifierProvider<HifzController>.value(
            value: hifz,
            child: const Scaffold(body: Center(child: MacalinCard())),
          ),
        ),
      );
      unawaited(hifz.start(ayah38()));
      await tester.pump(FakeTeacher.length + const Duration(seconds: 1));
      await tester.pump(HifzController.endGrace + const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 5));

      expect(hifz.phase, HifzPhase.done);
      expect(find.text('1/1'), findsOneWidget);
      expect(
        find.byTooltip('Repeat weak ayahs'),
        findsNothing,
        reason: 'nothing was weak',
      );

      await tester.tap(find.byTooltip('Done'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(hifz.isActive, isFalse);
    },
  );
}
