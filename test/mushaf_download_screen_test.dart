// The first-run download screen. It shows a counting percentage, a smooth
// progress ring and an `N / 604 pages` line while the Mushaf is downloaded and
// unpacked; a distinct "Processing…" state while all 604 pages are checked;
// and on a failed run a "reconnecting…" line plus a single Retry that resumes.
//
// The screen is driven here from frozen controller states
// (`MushafDownloadController.preview`); what a real run does to move between
// them is `mushaf_download_test.dart`'s business.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/core/widgets/progress_gauge.dart';
import 'package:quran_app/features/quran/data/mushaf_download_controller.dart';
import 'package:quran_app/features/quran/presentation/mushaf_download_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpScreen(
    WidgetTester tester,
    MushafDownloadController controller,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<MushafDownloadController>.value(
        value: controller,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const MushafDownloadScreen(),
        ),
      ),
    );
  }

  testWidgets('downloading: shows the percentage, a ring and an N / 604 line', (
    tester,
  ) async {
    final controller = MushafDownloadController.preview(
      status: MushafDownloadStatus.downloading,
      downloaded: 302,
    );

    await pumpScreen(tester, controller);
    await tester.pumpAndSettle();

    expect(find.text('50%'), findsOneWidget);
    expect(find.text('302 / 604 pages'), findsOneWidget);
    expect(find.byKey(MushafDownloadScreen.gaugeKey), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Retry'), findsNothing);
  });

  testWidgets('the ring tracks the percentage', (tester) async {
    final controller = MushafDownloadController.preview(
      status: MushafDownloadStatus.downloading,
      downloaded: 302,
    );

    await pumpScreen(tester, controller);
    await tester.pumpAndSettle();

    final bar = tester.widget<ProgressGauge>(
      find.byKey(MushafDownloadScreen.gaugeKey),
    );
    expect(bar.value, closeTo(0.5, 0.01));
  });

  testWidgets(
    'the percentage animates toward its target rather than snapping',
    (tester) async {
      final controller = MushafDownloadController.preview(
        status: MushafDownloadStatus.downloading,
        downloaded: 600,
      );

      await pumpScreen(tester, controller);
      await tester.pump();

      // The figure has not landed on 99% on the first frame…
      expect(find.text('99%'), findsNothing);

      // …but it does.
      await tester.pumpAndSettle();
      expect(find.text('99%'), findsOneWidget);
    },
  );

  testWidgets('processing: a distinct state once every file is in place', (
    tester,
  ) async {
    final controller = MushafDownloadController.preview(
      status: MushafDownloadStatus.verifying,
      downloaded: 604,
    );

    await pumpScreen(tester, controller);
    await tester.pumpAndSettle();

    expect(find.text('Processing…'), findsOneWidget);
    expect(find.textContaining('604 pages checked'), findsOneWidget);
    // The percentage restarts on the verification count, so it never sits at
    // 100% while work is still going on.
    expect(find.text('0%'), findsOneWidget);
  });

  testWidgets(
    'a failed run shows a reconnecting line and a Retry that resumes',
    (tester) async {
      final controller = MushafDownloadController.preview(
        status: MushafDownloadStatus.failed,
        downloaded: 120,
      );

      await pumpScreen(tester, controller);
      await tester.pumpAndSettle();

      expect(find.textContaining('reconnecting…'), findsOneWidget);
      expect(find.textContaining('pages saved'), findsOneWidget);
      final retry = find.widgetWithText(FilledButton, 'Retry');
      expect(retry, findsOneWidget);

      // Retry runs the download again; with nothing behind the store it
      // finishes at once, which is all this widget test needs to see.
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(controller.status, MushafDownloadStatus.complete);
    },
  );
}
