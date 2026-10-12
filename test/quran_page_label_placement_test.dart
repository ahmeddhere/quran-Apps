// Where the running header (Surah + Juz') and the folio sit relative to the
// script, rather than relative to the page box.
//
// The two are laid out in bands at the top and bottom of the frame, and used
// to sit centred in those bands. That is fine while the page fills its window,
// and wrong the moment it does not:
//
//   * a short page -- the Fatiha spread, whose eight lines are centred with
//     blank paper above and below rather than run to the margins -- stranded
//     its header four line-heights clear of the first line, and
//   * a Surah-opening page draws an ornament and a Basmalah that carry no word
//     boxes at all (page 50's boxes start on line 3), so nothing short of the
//     server's own ink extent can say where its first line actually is.
//
// So the labels are now set against the first and last *drawn* line, at a
// distance stated in the page's own line heights (`headerGapLines` /
// `footerGapLines`). These tests pin that arithmetic, and the fallback for a
// page whose geometry has not arrived.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/domain/page_layout.dart';
import 'package:quran_app/features/quran/presentation/widgets/quran_page_metadata.dart';

/// A store that knows one page's geometry and nothing else.
///
/// `layoutOf` answers synchronously, which is the path the widget takes for a
/// page already decoded, so [render] is never reached — it throws rather than
/// returning a fake, so a regression that starts calling it fails loudly
/// instead of quietly falling back.
class _InkStore extends MushafPageStore {
  final PageLayout layout;

  _InkStore(this.layout) : super.unavailable();

  @override
  PageLayout? layoutOf(int pageNumber) => layout;

  @override
  double aspectRatioOf(int pageNumber) => layout.aspectRatio;

  @override
  Future<RenderedMushafPage> render(int pageNumber) =>
      Future.error(StateError('render() should not be reached'));
}

/// One page as the server describes it, at the shape a 412x915 handset gets.
///
/// The figures are the real ones, read back from the deployed renderer at
/// `w=1080&a=1.8308`: a full page runs its ink from 43.49 to 1933.51 of 1977
/// with a 127.93px line pitch, and page 1 -- eight lines, centred rather than
/// fitted -- from 453.23 to 1523.77 with a 125.22px pitch.
PageLayout _layout({
  required double inkTop,
  required double inkBottom,
  required double lineHeight,
  double width = 1080,
  double height = 1977,
}) => PageLayout(
  pageNumber: 100,
  width: width,
  height: height,
  wordBboxes: const [],
  inkTop: inkTop,
  inkBottom: inkBottom,
  lineHeight: lineHeight,
);

final _fullPage = _layout(
  inkTop: 43.49,
  inkBottom: 1933.51,
  lineHeight: 127.93,
);

/// The Fatiha spread: the block is centred, so its first line is a fifth of
/// the way down a sheet that is otherwise blank.
final _shortPage = _layout(
  inkTop: 453.23,
  inkBottom: 1523.77,
  lineHeight: 125.22,
);

const _pageKey = ValueKey('page-scan');

/// The reader's box on a 412x915 handset, after its own `SafeArea(bottom:
/// false)` has taken the 24dp status bar off the top.
const _box = Size(412, 891);
const _bottomInset = 24.0;

Future<
  ({
    Rect header,
    Rect footer,
    Rect page,
    double firstLineTop,
    double lastLineBottom,
    double lineHeight,
  })
>
_layOut(WidgetTester tester, {MushafPageStore? store, PageLayout? ink}) async {
  tester.view.physicalSize = _box;
  tester.view.devicePixelRatio = 1;
  tester.view.viewPadding = const FakeViewPadding(bottom: _bottomInset);
  tester.view.padding = const FakeViewPadding(bottom: _bottomInset);
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: QuranPageMetadata(
          pageNumber: 100,
          surahName: 'An-Nisaa',
          juzNumber: 4,
          pageStore: store,
          child: const SizedBox.expand(key: _pageKey),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  // The *content box* the bands leave. The scan inside it is fitted and
  // centred by `MushafPageSurface`, so the page rect is narrower than this box
  // is tall -- work it out the same way the widget does, rather than treating
  // the box as the page.
  final box = tester.getRect(find.byKey(_pageKey));
  final layout = ink ?? _fullPage;
  final aspect = layout.aspectRatio;
  final pageWidth = box.width * math.min(1.0, box.height * aspect / box.width);
  final pageHeight = pageWidth / aspect;
  final pageTop = box.top + (box.height - pageHeight) / 2;

  return (
    header: tester.getRect(find.text('An-Nisaa')),
    footer: tester.getRect(find.text('100')),
    page: Rect.fromLTWH(
      box.left + (box.width - pageWidth) / 2,
      pageTop,
      pageWidth,
      pageHeight,
    ),
    firstLineTop: pageTop + (layout.inkTop! / layout.height) * pageHeight,
    lastLineBottom: pageTop + (layout.inkBottom! / layout.height) * pageHeight,
    lineHeight: (layout.lineHeight! / layout.height) * pageHeight,
  );
}

/// The label's baseline, as an offset from the top of its rect.
double _ascentOf(WidgetTester tester, Rect labelRect) {
  final text = tester.widget<Text>(find.text('An-Nisaa'));
  final painter = TextPainter(
    text: TextSpan(text: '0', style: text.style),
    textDirection: TextDirection.ltr,
  )..layout();
  return painter.computeDistanceToActualBaseline(ui.TextBaseline.alphabetic);
}

void main() {
  testWidgets('a full page sets its header the stated number of lines off', (
    tester,
  ) async {
    final laid = await _layOut(tester, store: _InkStore(_fullPage));
    final baseline = laid.header.top + _ascentOf(tester, laid.header);

    // Requirement 1: the gap from the header's baseline to the top of the
    // first line is `headerGapLines` of the page's own line height.
    // ... or as close to it as the frame allows: the header is held
    // `edgeInset` off the top edge, so a page with little blank paper above
    // its first line gets less than the full gap rather than touching the
    // status bar.
    final headerGap = laid.firstLineTop - baseline;
    final headerAsked = QuranPageMetadata.headerGapLines * laid.lineHeight;
    expect(headerGap, lessThanOrEqualTo(headerAsked + 0.5));
    expect(
      (headerGap - headerAsked).abs() <= 0.5 ||
          laid.header.top >= QuranPageMetadata.edgeInset - 0.5,
      isTrue,
      reason:
          'the header should be where asked, or held edgeInset off the edge',
    );

    // Requirement 2: the folio sits the same distance below the last line --
    // or as close to it as the frame allows. A full page runs its script to
    // within a line and a bit of the bottom band, so asking for 1.2 line
    // heights below the last line would put the folio inside the gesture
    // strip; it stops at the last legal row instead, ~1.15 lines down. Stated
    // as "no further than asked, and at the floor if it fell short", because
    // raising `footerGapLines` past that has no effect on a full page.
    final footerGap = laid.footer.top - laid.lastLineBottom;
    final asked = QuranPageMetadata.footerGapLines * laid.lineHeight;
    expect(footerGap, lessThanOrEqualTo(asked + 0.5));
    final floor =
        891 - _bottomInset - laid.footer.height - QuranPageMetadata.edgeInset;
    expect(
      footerGap > asked - 0.5 || laid.footer.top >= floor - 0.5,
      isTrue,
      reason: 'the folio should be where it was asked for, or at the floor',
    );
  });

  testWidgets('a short page draws its header down to meet the script', (
    tester,
  ) async {
    // Requirement 5, and the case that motivated all of this. Page 1's block
    // is centred, so its first line is ~229px down the frame; a header left in
    // the middle of its band would sit more than four line-heights clear of
    // it.
    final laid = await _layOut(
      tester,
      store: _InkStore(_shortPage),
      ink: _shortPage,
    );
    final baseline = laid.header.top + _ascentOf(tester, laid.header);

    expect(
      laid.firstLineTop - baseline,
      moreOrLessEquals(
        QuranPageMetadata.headerGapLines * laid.lineHeight,
        epsilon: 0.5,
      ),
      reason: 'a short page should pull its header down, not strand it',
    );
    expect(
      laid.lastLineBottom - laid.footer.top,
      lessThan(0),
      reason: 'the folio belongs below the last line, not above it',
    );

    // And it genuinely moved: a band-centred header would be up at ~10px.
    expect(laid.header.top, greaterThan(100));
  });

  testWidgets('the page box is not reflowed by the labels moving', (
    tester,
  ) async {
    // Requirement 4: the labels move inward toward the script; the script does
    // not move outward. The scan's rect has to be identical with and without
    // the geometry, or the bands have stopped reserving what they used to.
    final without = await _layOut(tester);
    final with_ = await _layOut(tester, store: _InkStore(_fullPage));
    expect(with_.page, without.page);

    // Requirement 3: the horizontal inset is untouched as well.
    expect(
      with_.header.left,
      moreOrLessEquals(without.header.left, epsilon: 0.01),
    );
    expect(
      with_.footer.right,
      moreOrLessEquals(without.footer.right, epsilon: 0.01),
    );
  });

  testWidgets('a page with no geometry keeps the labels it always had', (
    tester,
  ) async {
    // The fallback: no store (or a layout from a server that predates the ink
    // fields) leaves both labels centred in their bands, which is where they
    // sat before any of this. Pinned so the widget stays correct on its own.
    final laid = await _layOut(tester);
    const band = 891 * 0.042; // 37.42, inside the 22..40 clamp

    expect(laid.header.top + laid.header.height / 2, lessThan(band));
    expect(
      laid.footer.top + laid.footer.height / 2,
      greaterThan(891 - _bottomInset - band),
    );
  });

  testWidgets('an older server without the ink fields falls back cleanly', (
    tester,
  ) async {
    final bare = PageLayout(
      pageNumber: 100,
      width: 1080,
      height: 1977,
      wordBboxes: const [],
    );
    expect(bare.inkExtent, isNull);

    final laid = await _layOut(tester, store: _InkStore(bare));
    const band = 891 * 0.042;
    expect(laid.header.top + laid.header.height / 2, lessThan(band));
  });

  // ---- the figures, for tuning -------------------------------------------

  testWidgets('report the gaps in line heights', (tester) async {
    for (final page in [('full', _fullPage), ('short', _shortPage)]) {
      final laid = await _layOut(
        tester,
        store: _InkStore(page.$2),
        ink: page.$2,
      );
      final baseline = laid.header.top + _ascentOf(tester, laid.header);
      final fallback = await _layOut(tester, ink: page.$2);
      final fallbackBaseline =
          fallback.header.top + _ascentOf(tester, fallback.header);
      // ignore: avoid_print
      print(
        '${page.$1}: line height ${laid.lineHeight.toStringAsFixed(2)}px | '
        'header gap was ${((laid.firstLineTop - fallbackBaseline) / laid.lineHeight).toStringAsFixed(2)} lines '
        '(${(laid.firstLineTop - fallbackBaseline).toStringAsFixed(1)}px), '
        'now ${((laid.firstLineTop - baseline) / laid.lineHeight).toStringAsFixed(2)} lines '
        '(${(laid.firstLineTop - baseline).toStringAsFixed(1)}px) | '
        'footer gap was ${((fallback.footer.top - laid.lastLineBottom) / laid.lineHeight).toStringAsFixed(2)} lines, '
        'now ${((laid.footer.top - laid.lastLineBottom) / laid.lineHeight).toStringAsFixed(2)} lines',
      );
    }
  });
}
