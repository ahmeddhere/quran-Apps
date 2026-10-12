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
// So the shape itself had to go. The page server now lays a page out to the
// window it will be read in (`QuranPageMetadata.readingAspectForDisplay` ->
// the server's aspect ladder), which respaces the 15 lines without touching a
// glyph: same calligraphy, same size, same x coordinates, leading solved to
// land the ink on the same margins.
//
// These tests pin what did not change: the scan still fills the width it is
// given, is never stretched to a shape that is not the page's own, and still
// letterboxes rather than overflowing when the page and the window genuinely
// disagree (a tablet, anything in landscape). And they pin what did: a page
// cut to a handset's own window now covers it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/features/quran/presentation/widgets/mushaf_page_surface.dart';
import 'package:quran_app/features/quran/presentation/widgets/quran_page_metadata.dart';

/// The scan's own key, so the page rect is measured off the widget the surface
/// lays out at the page's full size rather than off the window around it.
final _scanKey = GlobalKey();

/// Puts the test view *and its display* at [screen] logical pixels.
///
/// Both, because they are read by different things and only agreeing by
/// accident would hide a bug: the widget tree lays out against the view, while
/// [QuranPageMetadata.readingAspectForDisplay] (like
/// `MushafPageStore.renderWidthForDisplay`) deliberately reads the *display*,
/// so that the page size a device asks the server for is one stable number a
/// rotation or a resized window cannot change.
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

/// The reader's two floating bars, as the page has to allow for them.
/// [_topBarHeight] is `ReaderChromeSizes.capsuleHeight` plus
/// `ReaderChromeSizes.capsuleGap` (the capsule's own lead-in gap, which
/// pushes its bottom edge that much further down than its bare height) and
/// [_reciterBarHeight] is `ReaderReciterBar.height`, both restated here so
/// this test fails if either one or `QuranPageMetadata`'s own copy of it
/// moves alone.
const double _topBarHeight = 56;
const double _reciterBarHeight = 48;

/// The server's aspect ladder, and its snap-down rule. Restated rather than
/// imported because it lives on the server: if the two ever disagree, a page
/// would be rendered at one shape and laid out at another.
const List<double> _aspectLadder = [
  1.618033988749895, 1.6585, 1.7, 1.7425, 1.7861, 1.8308, //
  1.8766, 1.9235, 1.9716, 2.0209, 2.0714, 2.12,
];

double _snapDownToRung(double asked) {
  if (asked <= _aspectLadder.first) return _aspectLadder.first;
  if (asked >= _aspectLadder.last) return _aspectLadder.last;
  var rung = _aspectLadder.first;
  for (final candidate in _aspectLadder) {
    if (candidate > asked) break;
    rung = candidate;
  }
  return rung;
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
  // ---- the contract with the page server ---------------------------------

  test('the natural page shape is the one the server falls back to', () {
    // Still the shape of a page the server is asked for nothing about: its
    // manifest's `aspect.min` and the first rung of its ladder are both PHI,
    // and `height = floor(width * aspect)` gives 1080x1747. This constant is
    // what the app asks for when it cannot read a manifest, so the two have to
    // agree.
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

  // ---- a page cut to the window covers it, less the room the bars need ----

  testWidgets('a page cut to the handset window all but covers it', (
    tester,
  ) async {
    // What the reader actually gets. A 412x915 handset with a 24dp status bar
    // is laid out in an 891 box (the reader's own `SafeArea(bottom: false)`
    // takes the status bar off first), leaving 816.16 after the two bands and
    // 779 after the room kept for the bars -- 1.891 window-widths, which snaps
    // down to the 1.8766 rung. (No gesture inset here; the device cases that
    // carry one are covered by the bar-clearance test below.)
    const screen = Size(412, 915);
    const rung = 1.8766;
    final laid = await _layOutPage(tester, screen, aspectRatio: 1 / rung);

    // The page fills the width, and most of the height.
    expect(laid.page.width, moreOrLessEquals(412, epsilon: 0.01));
    expect(laid.page.height, moreOrLessEquals(412 * rung, epsilon: 0.5));

    // It must not have gone the other way: a page taller than its window would
    // turn a leaf that sits still into one that has to be scrolled, which is
    // why the aspect ladder snaps down rather than up.
    expect(laid.page.height, lessThanOrEqualTo(laid.window.height + 0.01));

    // And it is a long way from where it started -- pinned as a comparison so
    // the number this change exists to move is stated, not just implied.
    final phi = await _layOutPage(tester, screen);
    expect(
      phi.page.top - phi.window.top,
      moreOrLessEquals(85.75, epsilon: 0.05),
    );
    expect(laid.page.height / phi.page.height, greaterThan(1.15));
  });

  testWidgets('the bars have somewhere to sit that is not script', (
    tester,
  ) async {
    // The reason the page stops short of its window at all. The top bar and
    // the reciter bar float *over* the page rather than taking a band of their
    // own, so the blank left at each end has to be at least as tall as the
    // taller of them -- otherwise showing the menus puts them on the first and
    // last line of the scan.
    //
    // Checked on several handsets because the three quantities that decide it
    // (the status inset the reader's SafeArea removes, the metadata band, and
    // the ladder rung the window snaps to) all move independently.
    for (final device in const [
      (Size(412, 915), 24.0, 24.0), // Pixel 7
      (Size(393, 852), 59.0, 34.0), // iPhone 15, notch and home indicator
      (Size(360, 800), 24.0, 48.0), // small Android, 3-button nav
    ]) {
      final (screen, topInset, bottomInset) = device;
      _sizeTo(tester, screen, topInset: topInset, bottomInset: bottomInset);

      final asked = QuranPageMetadata.readingAspectForDisplay();
      // The box the reader lays the page out in, once its SafeArea has taken
      // the status bar off the top.
      final box = Size(screen.width, screen.height - topInset);
      final laid = await _layOutPage(
        tester,
        box,
        aspectRatio: 1 / _snapDownToRung(asked),
        topInset: topInset,
        bottomInset: bottomInset,
      );

      // Blank from the edge of that box to the first pixel of page: the
      // metadata band, plus this end's share of the letterbox.
      expect(
        laid.page.top,
        greaterThanOrEqualTo(_topBarHeight),
        reason: '$screen: the top bar would cover the first line',
      );
      expect(
        box.height - laid.page.bottom,
        greaterThanOrEqualTo(_reciterBarHeight),
        reason: '$screen: the reciter bar would cover the last line',
      );
    }
  });

  testWidgets('the shape the app asks for is the shape it lays out', (
    tester,
  ) async {
    // The whole chain in one assertion: the height this display actually
    // leaves a page is what gets asked for, and a page laid out at that shape
    // is that tall. If `readingAspectForDisplay` ever stopped agreeing with
    // what `QuranPageMetadata` does in `build` -- or with the reader's
    // SafeArea, or with the bars -- the request would be for a shape the
    // reader never shows, and the band would quietly come back.
    const screen = Size(412, 915);
    const topInset = 24.0;
    _sizeTo(tester, screen, topInset: topInset, bottomInset: 24);

    final asked = QuranPageMetadata.readingAspectForDisplay();
    // 891 box -> 792.16 after the two bands and the gesture inset the bottom
    // one carries -> 755.0 after twice the 18.58 either bar needs beyond its
    // band (both ends reserve the *top* bar's own 56, being the taller of
    // the two) -> / 412.
    expect(asked, moreOrLessEquals(755.0 / 412, epsilon: 0.01));

    final laid = await _layOutPage(
      tester,
      Size(screen.width, screen.height - topInset),
      aspectRatio: 1 / asked,
      topInset: topInset,
      bottomInset: 24,
    );
    expect(laid.page.width, moreOrLessEquals(laid.window.width, epsilon: 0.01));

    // The page is shorter than its window by exactly the room kept for the
    // bars, and by nothing else. Stated as that subtraction rather than as a
    // number, so the test says *why* the page stops where it does: the band on
    // this box is 37.42, the taller (top) bar needs 56, so 18.58 comes out at
    // each end.
    const band = 891 * 0.042; // 37.42, inside the 22..40 clamp
    const allowance = _topBarHeight - band;
    expect(
      laid.window.height - laid.page.height,
      moreOrLessEquals(2 * allowance, epsilon: 0.5),
      reason: 'the page should stop exactly where the bars need it to',
    );
  });

  testWidgets('a squat window is left at the natural page shape', (
    tester,
  ) async {
    // A tablet and every landscape window ask for less height per width than a
    // phi page already has, and the server floors the ladder at phi: pulling
    // the 15 lines *together* to fill a short wide window would make the Mushaf
    // denser than the calligraphy's own metrics want. Such a window has height
    // to spare anyway, so it letterboxes at the sides -- the case the
    // height-bound test above covers.
    expect(
      QuranPageMetadata.contentHeightFor(1194) / 834,
      lessThan(1 / Mushaf.naturalPageAspectRatio),
    );
  });
}
