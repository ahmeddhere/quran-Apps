// The geometry of one Mushaf page on screen: how much of the window the scan
// actually covers, and where any blank space around it comes from.
//
// The reader used to leave a wide blank band above and below every page, and
// it was assumed to be padding someone had left in the Flutter tree. It was
// not, and the measurement that settled it is worth keeping here because every
// number below follows from it:
//
//   * The bitmap is dense. Over all 604 pages at w=1080, the ink covers a
//     median 90.1% of the canvas width and 95.9% of its height, and reaches
//     within ~4.5% of the edge on the tightest page -- so the band was never
//     inside the image, and there was no blank margin to crop instead.
//   * The band was arithmetic. A page whose width/height is 1/phi, drawn as
//     wide as a window more than 1.618 window-widths tall, cannot also be as
//     tall as it; `_PageMetrics.offsetFor` splits the remainder evenly. On a
//     412x915 handset that was 85.75px at each end, and it was the *minimum*
//     for a phi page drawn whole at full width.
//
// Quran Android's answer is not to reshape the page at all: every page, at
// every width, is the same 1 : phi rectangle, and a device draws it as large as
// fits and centres it (FIT_CENTER). A window taller than that - a phone -
// leaves an even band above and below; one shorter - a tablet - leaves it at
// the sides. The page itself is never stretched, cropped or respaced.
//
// These tests pin that: the scan fills the width it is given when the window is
// taller than the page, fills the height when it is shorter (a tablet,
// anything in landscape), and is never stretched to a shape that is not the
// page's own.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/features/quran/presentation/widgets/mushaf_page_surface.dart';
import 'package:quran_app/features/quran/presentation/widgets/quran_page_metadata.dart';

/// The scan's own key, so the page rect is measured off the widget the surface
/// lays out at the page's full size rather than off the window around it.
final _scanKey = GlobalKey();

/// Puts the test view *and its display* at [screen] logical pixels.
void _sizeTo(
  WidgetTester tester,
  Size screen, {
  double topInset = 0,
  double bottomInset = 0,
}) {
  tester.view.physicalSize = screen;
  tester.view.devicePixelRatio = 1;
  tester.view.display.size = screen;
  tester.view.display.devicePixelRatio = 1;
  tester.view.viewPadding = FakeViewPadding(top: topInset, bottom: bottomInset);
  tester.view.padding = FakeViewPadding(top: topInset, bottom: bottomInset);
  addTearDown(tester.view.reset);
  addTearDown(tester.view.display.reset);
}

/// Lays one page out in a [screen]-sized window, framed exactly as the reader
/// frames it, and hands back the window the metadata bands leave and the rect
/// the scan is drawn into.
Future<({Rect window, Rect page})> _layOutPage(
  WidgetTester tester,
  Size screen, {
  double aspectRatio = Mushaf.naturalPageAspectRatio,
  double topInset = 0,
  double bottomInset = 0,
}) async {
  _sizeTo(tester, screen, topInset: topInset, bottomInset: bottomInset);

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: QuranPageMetadata(
          pageNumber: 50,
          surahName: 'Al-Anaam',
          juzNumber: 7,
          child: MushafPageSurface(
            position: MushafPagePosition(),
            zoom: ValueNotifier<double?>(null),
            aspectRatio: aspectRatio,
            child: SizedBox.expand(key: _scanKey),
          ),
        ),
      ),
    ),
  );

  return (
    window: tester.getRect(find.byType(MushafPageSurface)),
    page: tester.getRect(find.byKey(_scanKey)),
  );
}

void main() {
  // ---- the page shape -----------------------------------------------------

  test('every page, at every width, is 1 : phi', () {
    // The sets are published as `height = floor(width * phi)` (1080x1747 at
    // 1080), and this constant is what a page is laid out as before its image
    // has been read. The two have to agree.
    expect(Mushaf.naturalPageAspectRatio, closeTo(1080 / 1747, 0.0005));
    expect((1080 * 1.618033988749895).floor(), 1747);
  });

  // ---- which axis binds ---------------------------------------------------

  testWidgets('a window taller than the page is width-bound, and letterboxes', (
    tester,
  ) async {
    // Every handset in portrait: more than 1.618 window-widths of height, so
    // the page runs out of height to fill before it runs out of width.
    for (final screen in const [
      Size(412, 915), // Pixel 7
      Size(393, 852), // iPhone 15
      Size(360, 800), // small Android
      Size(430, 932), // iPhone 15 Pro Max
    ]) {
      final laid = await _layOutPage(tester, screen);

      expect(
        laid.page.width,
        moreOrLessEquals(laid.window.width, epsilon: 0.01),
        reason: '$screen: the scan should use the whole width it is given',
      );
      expect(
        laid.page.height,
        lessThan(laid.window.height),
        reason: '$screen: a 1:phi page cannot fill a window this tall',
      );

      // Split evenly, which is what makes the gap read as a margin rather
      // than as the page having slipped.
      final top = laid.page.top - laid.window.top;
      final bottom = laid.window.bottom - laid.page.bottom;
      expect(top, moreOrLessEquals(bottom, epsilon: 0.01));
      expect(
        top * 2,
        moreOrLessEquals(laid.window.height - laid.page.height, epsilon: 0.02),
      );
    }
  });

  testWidgets('a window shorter than the page is height-bound instead', (
    tester,
  ) async {
    // A tablet, and every landscape window: here the page fills the height and
    // the blank space moves to the sides. Pinned alongside the portrait case
    // because the two are the same expression resolving the other way, and a
    // change that fixes one by hand usually breaks the other.
    final laid = await _layOutPage(tester, const Size(834, 1194));

    expect(
      laid.page.height,
      moreOrLessEquals(laid.window.height, epsilon: 0.01),
    );
    expect(laid.page.width, lessThan(laid.window.width));
    expect(
      laid.page.left - laid.window.left,
      moreOrLessEquals(laid.window.right - laid.page.right, epsilon: 0.01),
    );
  });

  // ---- the scan is never reshaped to close the gap ------------------------

  testWidgets('the scan keeps the page own shape in every window', (
    tester,
  ) async {
    // The one thing that must never be traded for a denser-looking screen:
    // stretching the rect the scan is painted into distorts the script,
    // because `_PagePainter` draws the bitmap across the whole box it is
    // given rather than fitting inside it.
    for (final screen in const [
      Size(412, 915),
      Size(360, 800),
      Size(834, 1194),
      Size(915, 412), // landscape
    ]) {
      final laid = await _layOutPage(tester, screen);
      expect(
        laid.page.width / laid.page.height,
        moreOrLessEquals(Mushaf.naturalPageAspectRatio, epsilon: 0.001),
        reason: '$screen: the scan was reshaped to fit its window',
      );
    }
  });

  testWidgets('a squat window is left at the natural page shape', (
    tester,
  ) async {
    // A tablet and every landscape window have less height per width than a
    // phi page does, so the page is bound by height and the blank space moves
    // to the sides -- the case the height-bound test above covers. It is not
    // respaced to fill the window: that would make the Mushaf denser than the
    // calligraphy's own metrics want.
    expect(
      QuranPageMetadata.contentHeightFor(1194) / 834,
      lessThan(1 / Mushaf.naturalPageAspectRatio),
    );
  });
}
