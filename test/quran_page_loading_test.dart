// What a leaf shows while its page is being made.
//
// Pages are fetched from the quran-image server, so a page reached for the
// first time is not instantaneous — it has to be downloaded and decoded.
// Either the page is already in memory, in which case it is painted on the
// first frame with no loading state at any point, or the leaf shows blank
// paper until the page replaces it.

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/core/theme/mushaf_colors.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/data/mushaf_width.dart';
import 'package:quran_app/features/quran/data/page_raster.dart';
import 'package:quran_app/features/quran/domain/page_layout.dart';
import 'package:quran_app/features/quran/presentation/widgets/quran_page_image.dart';

/// Stands in for the real renderer: a page is either already "in memory" or is
/// left hanging until the test says it has finished.
class _FakePageStore extends MushafPageStore {
  _FakePageStore() : super.unavailable();

  final Map<int, RenderedMushafPage> inMemory = <int, RenderedMushafPage>{};
  final Map<int, Completer<RenderedMushafPage>> pending =
      <int, Completer<RenderedMushafPage>>{};

  /// Pages [render] was asked for, in order, so a test can show that a leaf
  /// already holding its page never asks at all.
  final List<int> requested = <int>[];

  @override
  RenderedMushafPage? renderedOrNull(int pageNumber) => inMemory[pageNumber];

  @override
  Future<RenderedMushafPage> render(int pageNumber) {
    requested.add(pageNumber);
    return (pending[pageNumber] ??= Completer<RenderedMushafPage>()).future;
  }

  void finish(int pageNumber, RenderedMushafPage page) {
    inMemory[pageNumber] = page;
    // Removed, not just completed: the real store clears its own in-flight
    // entry the same way (`whenComplete` in `MushafPageStore.render`), so a
    // later call for this page — there should not be one, since
    // `renderedOrNull` now answers first, but a retry after a *failure*
    // below is exactly this same shape — gets a fresh attempt rather than
    // replaying whatever this one already settled as.
    pending.remove(pageNumber)!.complete(page);
  }

  void fail(int pageNumber) =>
      pending.remove(pageNumber)!.completeError(StateError('no renderer'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const Size pageBox = Size(400, 640);

  late ui.Image image;

  setUpAll(() async {
    // A real (if tiny) image: the page painter draws it, so it cannot be a
    // stub. Built here, outside any test's fake-async zone, because encoding
    // one goes through the engine.
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      const Rect.fromLTWH(0, 0, 4, 4),
      ui.Paint()..color = const ui.Color(0xFF000000),
    );
    final picture = recorder.endRecording();
    image = await picture.toImage(4, 4);
    picture.dispose();
  });

  tearDownAll(() => image.dispose());

  RenderedMushafPage pageFor(int pageNumber) => RenderedMushafPage(
    raster: LinePageRaster(
      grid: LinePageGrid(width: 480, ratio: pageBox.height / pageBox.width),
      lines: List<ui.Image?>.filled(MushafWidth.linesPerPage, image),
    ),
    layout: PageLayout(
      pageNumber: pageNumber,
      width: pageBox.width,
      height: pageBox.height,
      wordBboxes: const [],
    ),
  );

  // Scoped to descendants of the leaf itself: Scaffold/Material contribute
  // their own CustomPaint higher up the tree, which a bare `find.byType`
  // would also catch.
  Finder paintedPages() => find.descendant(
    of: find.byType(QuranPageImage),
    matching: find.byType(CustomPaint),
  );

  Future<void> pumpLeaves(
    WidgetTester tester,
    _FakePageStore store,
    List<int> pageNumbers, {
    ThemeData? theme,
  }) {
    return tester.pumpWidget(
      ChangeNotifierProvider<MushafPageStore>.value(
        value: store,
        child: MaterialApp(
          theme: theme ?? AppTheme.light,
          // Scrollable purely so a leaf taller than the test viewport is laid
          // out at its own full height rather than overflowing it — a page
          // routinely is taller than the window.
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  for (final pageNumber in pageNumbers)
                    SizedBox.fromSize(
                      size: pageBox,
                      child: QuranPageImage(pageNumber: pageNumber),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('a page already in memory appears with no loading state', (
    tester,
  ) async {
    final store = _FakePageStore()..inMemory[5] = pageFor(5);

    await pumpLeaves(tester, store, [5]);

    expect(paintedPages(), findsOneWidget);
    // Not even asked for: the leaf took it synchronously on its first build.
    expect(store.requested, isEmpty);
  });

  testWidgets('a page that is not in memory shows blank paper first', (
    tester,
  ) async {
    final store = _FakePageStore();

    await pumpLeaves(tester, store, [5]);
    expect(store.requested, [5]);

    // Nothing to paint yet — no spinner, no label, just the sheet.
    expect(paintedPages(), findsNothing);
  });

  testWidgets('the page replaces the blank leaf on its own', (tester) async {
    final store = _FakePageStore();

    await pumpLeaves(tester, store, [5]);
    expect(paintedPages(), findsNothing);

    store.finish(5, pageFor(5));
    await tester.pump();

    expect(paintedPages(), findsOneWidget);
  });

  testWidgets('the sheet under a page being made is the light page, not a '
      'dark one', (tester) async {
    final store = _FakePageStore();

    await pumpLeaves(tester, store, [5]);

    final sheet = tester.widget<ColoredBox>(
      find
          .descendant(
            of: find.byType(QuranPageImage),
            matching: find.byType(ColoredBox),
          )
          .first,
    );
    expect(sheet.color, MushafColors.light.pageBackground);
    expect(
      sheet.color.computeLuminance(),
      greaterThan(0.8),
      reason: 'a Mushaf leaf is paper, including while it is being made',
    );
  });

  testWidgets(
    'the sheet stays light while loading even under the dark theme, and '
    'switches to the dark page once the render lands',
    (tester) async {
      final store = _FakePageStore();

      await pumpLeaves(tester, store, [5], theme: AppTheme.dark);

      ColoredBox sheet() => tester.widget<ColoredBox>(
        find
            .descendant(
              of: find.byType(QuranPageImage),
              matching: find.byType(ColoredBox),
            )
            .first,
      );

      // Still being made — the dark theme's own near-black page colour would
      // read as a hole in the screen where there is nothing to paint on yet.
      expect(sheet().color, MushafColors.light.pageBackground);

      store.finish(5, pageFor(5));
      await tester.pump();

      // Rendered — now it is the dark theme's own paper underneath the ink.
      expect(sheet().color, MushafColors.dark.pageBackground);
    },
  );

  testWidgets('only the leaf that is waiting renders nothing', (tester) async {
    final store = _FakePageStore()..inMemory[5] = pageFor(5);

    await pumpLeaves(tester, store, [5, 6]);

    // Page 5 was in memory; page 6 is still being made.
    expect(store.requested, [6]);
    expect(paintedPages(), findsOneWidget);

    store.finish(6, pageFor(6));
    await tester.pump();
    expect(paintedPages(), findsNWidgets(2));
  });

  testWidgets(
    'a page that fails to load stays blank paper — no message, no Retry '
    'button',
    (tester) async {
      // Post first-run download this should never happen; if a cache entry
      // is corrupt and the server is unreachable, the leaf is just paper.
      // There is deliberately nothing for the reader to tap.
      final store = _FakePageStore();

      await pumpLeaves(tester, store, [5]);
      store.fail(5);
      await tester.pump();

      expect(paintedPages(), findsNothing);
      expect(find.textContaining('unavailable'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Retry'), findsNothing);
      expect(find.byType(FilledButton), findsNothing);
    },
  );

  testWidgets("one leaf's failure never leaks onto another", (tester) async {
    final store = _FakePageStore()..inMemory[5] = pageFor(5);

    await pumpLeaves(tester, store, [5, 6]);
    expect(store.requested, [6]);

    store.pending.remove(6)!.completeError(const OutOfMemoryError());
    await tester.pump();

    // Page 5 keeps painting; page 6 falls back to blank, not to page 5.
    expect(paintedPages(), findsOneWidget);
  });
}
