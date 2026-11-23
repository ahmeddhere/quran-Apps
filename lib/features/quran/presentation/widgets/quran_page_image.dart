import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/mushaf_colors.dart';
import '../../../settings/domain/mushaf_page_type.dart';
import '../../data/mushaf_page_store.dart';
import '../../data/page_raster.dart';
import '../page_fit.dart';

/// Renders a single Mushaf page, at whatever size it is given.
///
/// The page is not a picture that ships with the app — there are none. Every
/// page is fetched from the `quran-image` server and cached on disk; by the
/// time the reader can open, the first-run download has put all 604 pages
/// there (see `MushafDownloadController`), so [MushafPageStore.render] is a
/// disk read and a decode — fast, and effectively never a failure.
///
/// It fills its box exactly: the box is the *page*, sized to that page's own
/// shape by [MushafPageSurface], which is generally larger than the window the
/// reader sees it through.
///
/// The glyphs come off the server black on a transparent ground, so the
/// page's colour is decided here rather than baked in: light mode paints the
/// ink as it is over pale paper, dark mode recolours it to a soft off-white
/// over dark paper. Nothing is inverted — there is no white sheet in the
/// image to invert.
///
/// ### While a page is being decoded
/// Either the page is already in memory — in which case it is taken
/// synchronously and painted on this very frame — or the leaf shows blank
/// paper until the decoded page replaces it. A disk read + PNG decode lands
/// in a few milliseconds, so there is nothing here to narrate, and no error
/// state: a page that genuinely cannot be produced shows blank paper rather
/// than a message the reader can do nothing useful about.
///
/// No fade-in, and deliberately no [AnimatedSwitcher]: a cross-fade between
/// states was tried and rejected because it would fade the *paper* along
/// with the ink switching from the blank state's fixed light sheet (see
/// below) to the theme's real page colour — a shift a reader should never
/// see happen. [build] just swaps the child outright, on the same frame the
/// state changes.
///
/// ### While there is nothing real to show
/// The sheet behind the blank leaf is always [MushafColors.light]'s paper,
/// never the ambient theme's: dark mode's own page colour is a deliberately
/// near-black ground meant for ink once it exists (see [MushafColors.dark]'s
/// own doc), and painting a leaf that colour before there is anything to
/// paint on it reads as a hole in the screen rather than blank paper. Once
/// the real page lands, the sheet switches to the theme's own
/// [MushafColors.pageBackground] along with it.
class QuranPageImage extends StatefulWidget {
  final int pageNumber;

  const QuranPageImage({super.key, required this.pageNumber});

  @override
  State<QuranPageImage> createState() => _QuranPageImageState();
}

class _QuranPageImageState extends State<QuranPageImage> {
  RenderedMushafPage? _page;

  /// The Mushaf [_page] was read from. When the reader picks another on the
  /// Page Type screen, the store's [MushafPageStore.pageType] changes and
  /// this leaf reads its page again from the new set.
  MushafPageType? _pageType;

  /// Bumped every time a new page is asked for, so a decode that completes
  /// after the reader has already swiped on cannot paint itself over the page
  /// that replaced it.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant QuranPageImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageNumber != widget.pageNumber) _load();
  }

  /// Settles this page's state, without [setState]: every caller is either
  /// [initState] or already inside a rebuild.
  void _load() {
    final store = context.read<MushafPageStore>();
    final request = ++_request;
    final pageNumber = widget.pageNumber;

    // A page still in memory is taken synchronously and painted on this very
    // frame: swiping back to the page just left would otherwise blank while a
    // Future that was always going to complete immediately resolved.
    final ready = store.renderedOrNull(pageNumber);
    _page = ready;
    if (ready != null) return;

    // Everything else shows blank paper from the frame the request goes out.
    store
        .render(pageNumber)
        .then((rendered) {
          if (!mounted || request != _request) return;
          setState(() => _page = rendered);
        })
        .onError((error, stackTrace) {
          // Pages are on disk after the first-run download; a failure here is
          // a corrupt cache entry with the server also unreachable. Nothing
          // the reader can act on — leave the blank sheet rather than a
          // message. `render` will try again the next time this leaf mounts.
          debugPrint('QuranPageImage: page $pageNumber unavailable ($error)');
          if (!mounted || request != _request) return;
          setState(() => _page = null);
        });
  }

  @override
  Widget build(BuildContext context) {
    final pageType = context.select<MushafPageStore, MushafPageType>(
      (store) => store.pageType,
    );
    if (_pageType != pageType) {
      if (_pageType != null) _load();
      _pageType = pageType;
    }
    final colors = MushafColors.of(context);
    final page = _page;

    // A plain, instant swap — no AnimatedSwitcher, no fade, no keyed cross-
    // dissolve — so whichever state applies is on screen at full opacity on
    // the very frame it becomes true. See the class doc for why that matters
    // here specifically.
    final Widget content;
    final Color background;
    if (page != null) {
      // The page raster is its own compositor layer, kept apart from the ayah
      // highlight, the Subac curtain and the selection toolbar that
      // [AyahHighlightLayer] stacks over it. Those repaint several times a
      // second while audio is playing (the highlight tracks the recited ayah,
      // its download ring animates); without this boundary each of those
      // repaints would re-run [_PagePainter] — a full `drawImageRect` of a
      // multi-megabyte bitmap through a colour filter — on the same layer,
      // which shows up as a flicker the moment recitation starts. `isComplex`
      // also lets the raster cache hold the drawn page between frames instead
      // of re-painting it each time.
      content = RepaintBoundary(
        child: CustomPaint(
          painter: _PagePainter(raster: page.raster, ink: colors.pageInk),
          isComplex: true,
          child: const SizedBox.expand(),
        ),
      );
      background = colors.pageBackground;
    } else {
      content = const SizedBox.shrink();
      background = MushafColors.light.pageBackground;
    }

    return ColoredBox(
      color: background,
      child: SizedBox.expand(child: content),
    );
  }
}

/// Paints the rendered page into the box it is given, at its own proportions —
/// never stretched.
///
/// The box is already this page's exact shape (see
/// `MushafPageStore.aspectRatioOf`), so in practice the page fills it.
/// [fitPageRect] is what guarantees it regardless: the ayah washes and the
/// Subac curtain place themselves with the same function, so the page and
/// everything drawn over it stay in one coordinate space either way.
class _PagePainter extends CustomPainter {
  final PageRaster raster;

  /// What the rendered glyphs are painted as. The lines are black on
  /// transparent; this recolours the ink and leaves the ground alone.
  final Color ink;

  const _PagePainter({required this.raster, required this.ink});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final paint = Paint()
      ..filterQuality = FilterQuality.high
      ..colorFilter = inkFilter(raster, ink);
    raster.paint(canvas, fitPageRect(size, raster.width, raster.height), paint);
  }

  @override
  bool shouldRepaint(covariant _PagePainter oldDelegate) =>
      oldDelegate.raster != raster || oldDelegate.ink != ink;
}
