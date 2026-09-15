// The first-run download screen. It shows a counting percentage, a smooth
// progress bar and an `N / 604 pages` line while the pages are pulled from the
// server; a distinct "Processing…" state while all 604 are verified; and on a
// failed run a "reconnecting…" line plus a single Retry that resumes — the run
// also retries itself on a backoff.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/quran/data/mushaf_download_controller.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/data/quran_image_client.dart';
import 'package:quran_app/features/quran/presentation/mushaf_download_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A configured store whose page fetches and verification the test drives by
/// hand.
class _FakeStore extends MushafPageStore {
  _FakeStore() : super.unavailable();

  final Set<int> onDisk = <int>{};
  bool failEverything = false;

  /// Held open to leave a fetch in flight (the "downloading" state).
  Completer<void>? fetchGate;

  /// Held open to leave verification in flight (the "processing" state).
  Completer<void>? verifyGate;

  @override
  bool get isConfigured => true;

  @override
  String get assetVersion => 'v1';

  @override
  bool isPageCached(int pageNumber) => onDisk.contains(pageNumber);

  @override
  Future<void> prefetchToDisk(int pageNumber) async {
    if (fetchGate != null) await fetchGate!.future;
    if (failEverything) {
      throw const QuranImageException('offline');
    }
    onDisk.add(pageNumber);
  }

  @override
  Future<bool> verifyPageReadable(int pageNumber) async {
    if (verifyGate != null) await verifyGate!.future;
    return onDisk.contains(pageNumber);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  MushafDownloadController controllerFor(_FakeStore store) =>
      MushafDownloadController(
        store: store,
        prefs: prefs,
        retryBackoff: Duration.zero,
        passBackoff: Duration.zero,
        autoRetryBackoff: Duration.zero,
      );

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

  testWidgets(
    'downloading: shows the percentage, a bar and an N / 604 line',
    (tester) async {
      final store = _FakeStore()
        ..onDisk.addAll(List.generate(302, (i) => i + 1)) // half already there
        ..fetchGate = Completer<void>(); // the rest stay in flight
      final controller = controllerFor(store);

      await pumpScreen(tester, controller);
      await tester.pumpAndSettle();

      expect(controller.status, MushafDownloadStatus.downloading);
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('302 / 604 pages'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Retry'), findsNothing);

      store.fetchGate!.complete();
      await tester.pumpAndSettle();
    },
  );

  testWidgets('the bar tracks the percentage', (tester) async {
    final store = _FakeStore()
      ..onDisk.addAll(List.generate(302, (i) => i + 1))
      ..fetchGate = Completer<void>();
    final controller = controllerFor(store);

    await pumpScreen(tester, controller);
    await tester.pumpAndSettle();

    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, closeTo(0.5, 0.01));

    store.fetchGate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('the percentage animates toward its target rather than snapping', (
    tester,
  ) async {
    final store = _FakeStore()
      ..onDisk.addAll(List.generate(600, (i) => i + 1))
      ..fetchGate = Completer<void>();
    final controller = controllerFor(store);

    await pumpScreen(tester, controller);
    await tester.pump(); // status is now downloading at 99%…

    // …but the figure has not landed on 99% on that first frame.
    expect(find.text('99%'), findsNothing);

    await tester.pumpAndSettle();
    expect(find.text('99%'), findsOneWidget);

    store.fetchGate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('processing: a distinct state once every page is downloaded', (
    tester,
  ) async {
    final store = _FakeStore()
      ..onDisk.addAll(List.generate(Mushaf.pageCount, (i) => i + 1))
      ..verifyGate = Completer<void>(); // verification stays in flight
    final controller = controllerFor(store);

    await pumpScreen(tester, controller);
    await tester.pumpAndSettle();

    expect(controller.status, MushafDownloadStatus.verifying);
    expect(find.text('Processing…'), findsOneWidget);
    expect(find.textContaining('604 pages checked'), findsOneWidget);
    // The percentage stays on screen and restarts on the verification count,
    // so it never sits at 100% while work is still going on.
    expect(find.text('0%'), findsOneWidget);

    store.verifyGate!.complete();
    await tester.pumpAndSettle();

    // Verified — the screen would now be swapped out by QuranApp.
    expect(controller.status, MushafDownloadStatus.complete);
  });

  testWidgets('a failed run shows a reconnecting line and a Retry that resumes', (
    tester,
  ) async {
    final store = _FakeStore()..failEverything = true;
    final controller = controllerFor(store);

    await pumpScreen(tester, controller);
    await tester.pumpAndSettle();

    expect(controller.status, MushafDownloadStatus.failed);
    expect(find.textContaining('reconnecting…'), findsOneWidget);
    expect(find.textContaining('pages saved'), findsOneWidget);
    final retry = find.widgetWithText(FilledButton, 'Retry');
    expect(retry, findsOneWidget);

    // The server comes back; Retry resumes and finishes.
    store.failEverything = false;
    await tester.tap(retry);
    await tester.pumpAndSettle();

    expect(controller.status, MushafDownloadStatus.complete);
    expect(store.onDisk.length, Mushaf.pageCount);
  });

  testWidgets('a failed run retries itself once the connection returns', (
    tester,
  ) async {
    final store = _FakeStore()..failEverything = true;
    final controller = MushafDownloadController(
      store: store,
      prefs: prefs,
      retryBackoff: Duration.zero,
      passBackoff: Duration.zero,
      autoRetryBackoff: const Duration(seconds: 5),
    );

    await pumpScreen(tester, controller);
    await tester.pumpAndSettle();
    expect(controller.status, MushafDownloadStatus.failed);

    // No tap — the connection comes back and the self-retry timer fires.
    store.failEverything = false;
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    expect(controller.status, MushafDownloadStatus.complete);
    expect(store.onDisk.length, Mushaf.pageCount);
  });
}
