// What a leaf shows while its page is being made.
//
// Pages are rendered on the device, so a page reached for the first time is
// not instantaneous — it has to be laid out and rasterized. The rule this
// covers is deliberately blunt: a leaf is never blank. Either the page is
// already in memory, in which case it is painted on the first frame with no
// loading state at any point, or the badge is up from that frame until the
// page replaces it. There is no grace period to fall through and no fade to
// be faint during.
//
// Nothing here uses pumpAndSettle while the badge is on screen: a progress
// indicator schedules frames forever, so a settle would wait on a spinner that
// never stops. Every step pumps an explicit slice of time instead.

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf_render/mushaf_render.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/core/theme/mushaf_colors.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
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
    pending[pageNumber]!.complete(page);
  }

  void fail(int pageNumber) =>
      pending[pageNumber]!.completeError(StateError('no renderer'));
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
    image: image,
    layout: PageLayout(
      pageNumber: pageNumber,
      width: pageBox.width,
      height: pageBox.height,
      ptsize: 20,
      glyphs: const [],
      wordBboxes: const [],
    ),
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
          // routinely is taller than the window, which is the case the badge's
          // placement exists for.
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

  final badge = find.text('Loading page…');

  testWidgets('a page already in memory appears with no loading state', (
    tester,
  ) async {
    final store = _FakePageStore()..inMemory[5] = pageFor(5);

    await pumpLeaves(tester, store, [5]);

    expect(badge, findsNothing);
    expect(find.byType(CustomPaint), findsWidgets);
    // Not even asked for: the leaf took it synchronously on its first build.
    expect(store.requested, isEmpty);

    // And it never appears later either.
    await tester.pump(const Duration(seconds: 1));
    expect(badge, findsNothing);
  });

  testWidgets('a page that is not in memory says so on the first frame', (
    tester,
  ) async {
    final store = _FakePageStore();

    await pumpLeaves(tester, store, [5]);
    expect(store.requested, [5]);

    // No timer to wait out and no ramp to climb: the badge is up, and legible,
    // on the frame the request went out.
    expect(badge, findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final opacity = tester
        .widgetList<Opacity>(
          find.ancestor(of: badge, matching: find.byType(Opacity)),
        )
        .fold(1.0, (total, widget) => total * widget.opacity);
    expect(opacity, 1, reason: 'full strength, not a ghost');
  });

  testWidgets('the page replaces the badge on its own', (tester) async {
    final store = _FakePageStore();

    await pumpLeaves(tester, store, [5]);
    expect(badge, findsOneWidget);

    store.finish(5, pageFor(5));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(badge, findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(CustomPaint), findsWidgets);
  });

  testWidgets('the sheet under the badge is the light page, not a dark one', (
    tester,
  ) async {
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

  testWidgets('only the leaf that is waiting says anything', (tester) async {
    final store = _FakePageStore()..inMemory[5] = pageFor(5);

    await pumpLeaves(tester, store, [5, 6]);

    // Page 5 was in memory; page 6 is still being made.
    expect(store.requested, [6]);
    expect(badge, findsOneWidget);

    store.finish(6, pageFor(6));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(badge, findsNothing);
  });

  testWidgets('a page that cannot be made says so instead of spinning on', (
    tester,
  ) async {
    final store = _FakePageStore();

    await pumpLeaves(tester, store, [5]);
    expect(badge, findsOneWidget);

    store.fail(5);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(badge, findsNothing);
    expect(find.text('Page 5 is unavailable'), findsOneWidget);
  });

  testWidgets('the badge sits in the top of a page taller than the window', (
    tester,
  ) async {
    final store = _FakePageStore();

    await pumpLeaves(tester, store, [5]);

    final leaf = tester.getRect(find.byType(QuranPageImage));
    final centre = tester.getCenter(badge);
    final depth = (centre.dy - leaf.top) / leaf.height;

    // Landscape draws a page one window wide and shows only the window's
    // height of it — on the Mushaf's tallest page, roughly the top fifth. A
    // badge centred on the page would sit below that fold.
    expect(depth, lessThan(0.2));
    expect(depth, greaterThan(0.05), reason: 'not jammed against the edge');
  });
}
