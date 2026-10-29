// The Tasmee' pill on the Mushaf: what the reader sees at each step of
// reciting from memory, in all three interface languages.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/tasmee/data/tasmee_controller.dart';
import 'package:quran_app/features/tasmee/presentation/widgets/tasmee_card.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:quran_app/l10n/somali_fallback_localizations.dart';

import '../hifz/hifz_fakes.dart';

void main() {
  late TasmeeController tasmee;

  Future<void> pump(WidgetTester tester, Locale locale) async {
    tasmee = TasmeeController(
      ear: FakeEar(script: [Try.bad]),
      source: FakeSource(),
    );
    addTearDown(tasmee.dispose);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(390, 800)),
        child: MaterialApp(
          theme: AppTheme.light,
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            ...AppLocalizations.localizationsDelegates,
            ...somaliFallbackDelegates,
          ],
          home: ChangeNotifierProvider<TasmeeController>.value(
            value: tasmee,
            child: const Scaffold(body: Center(child: TasmeeCard())),
          ),
        ),
      ),
    );
  }

  for (final locale in const [Locale('en'), Locale('ar'), Locale('so')]) {
    testWidgets('start, recite, fix, go on — ${locale.languageCode}', (
      tester,
    ) async {
      await pump(tester, locale);
      final l10n = lookupAppLocalizations(locale);
      expect(find.byType(IconButton), findsNothing, reason: 'no session');

      unawaited(
        tasmee.start(const AyahPosition(1, 1), const AyahPosition(1, 2)),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip(l10n.tasmeeStart), findsOneWidget);
      expect(find.byIcon(FlutterRemix.eye_line), findsNothing);

      await tester.tap(find.byTooltip(l10n.tasmeeStart));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byIcon(FlutterRemix.mic_fill), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byTooltip(l10n.hifzDoneTurn));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      // Done mid-ayah: the mic closes; the mic button goes on from the word.
      expect(find.byTooltip(l10n.tasmeeStart), findsOneWidget);
      await tester.tap(find.byTooltip(l10n.tasmeeStart));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byTooltip(l10n.tasmeeRepeatAyah), findsOneWidget);
      expect(find.byTooltip(l10n.hifzMovingOn), findsOneWidget);

      await tester.tap(find.byTooltip(l10n.hifzStopLesson));
      await tester.pumpAndSettle();
      expect(tasmee.isActive, isFalse);
      expect(tester.takeException(), isNull);
    });
  }
}
