import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/mushaf_colors.dart';
import '../../data/mushaf_page_store.dart';

/// Renders a single Mushaf page, at whatever size it is given.
///
/// The page is not a picture that ships with the app — there are none. It is
/// laid out and rasterized on this device by `mushaf_render`, at the
/// resolution this screen actually draws at, and kept by [MushafPageStore] so
/// a page read twice is only ever drawn once. A page that cannot be produced
/// degrades to a placeholder rather than breaking the surrounding [PageView].
///
/// It fills its box exactly: the box is the *page*, sized to that page's own
/// shape by [MushafPageSurface], which is generally larger than the window the
/// reader sees it through.
///
/// The glyphs come off the renderer black on a transparent ground, so the
/// page's colour is decided here rather than baked in: light mode paints the
/// ink as it is over pale paper, dark mode recolours it to a soft off-white
/// over dark paper. Nothing is inverted — there is no white sheet in the
/// image to invert.
///
/// ### While a page is being made
/// Either the page is already in memory — in which case it is taken
/// synchronously and painted on this very frame, with no loading state at
/// all — or the leaf shows blank paper until the page replaces it. There is
/// no loading indicator; a page coming back off the disk cache or a fresh
/// render is expected to be quick enough that a blank leaf reads as a normal
/// part of turning to it rather than as something stuck.
///
/// No grace period, no fade-in, and deliberately no [AnimatedSwitcher]: a
/// cross-fade between states was tried and rejected because it would fade
/// the *paper* along with the ink switching from the blank leaf's fixed
/// light sheet (see below) to the theme's real page colour — a shift a
/// reader should never see happen. [build] just swaps the child outright, on
/// the same frame the state changes.
///
/// Laying the page out never runs on this isolate at all: [MushafPageStore]
/// hands that to a background one (see `PageRenderWorker`) precisely so that
/// heavy, synchronous, unyielding computation cannot itself be the reason a
/// frame is late or dropped. Rasterizing the laid-out page still happens
/// here, since it needs a working font loader that only this isolate has,
/// but its own synchronous stretch — painting each glyph in a plain loop —
/// now yields back to the event loop periodically instead of running
/// straight through (see `mushaf_render`'s `PageRenderer`), so it cannot
/// hold this isolate for the render's whole duration either.
///
/// Only the leaf waiting on its own page is affected. The reader, its chrome
/// and every other leaf carry on.
///
/// ### While there is nothing real to show
/// The sheet behind the blank leaf — and behind the "page unavailable"
/// message — is always [MushafColors.light]'s paper, never the ambient
/// theme's: dark mode's own page colour is a deliberately near-black ground
/// meant for ink once it exists (see [MushafColors.dark]'s own doc), and
/// painting a leaf that colour before there is anything to paint on it reads
/// as a hole in the screen rather than blank paper. Once the real page
/// lands, the sheet switches to the theme's own [MushafColors.pageBackground]
/// along with it.
class QuranPageImage extends StatefulWidget {
  final int pageNumber;

  const QuranPageImage({super.key, required this.pageNumber});

  @override
  State<QuranPageImage> createState() => _QuranPageImageState();
}

class _QuranPageImageState extends State<QuranPageImage> {
  RenderedMushafPage? _page;
  Object? _error;

  /// Bumped every time a new page is asked for, so a render that completes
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

    _error = null;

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
          setState(() {
            _page = rendered;
            _error = null;
          });
        })
        .onError((error, stackTrace) {
          if (!mounted || request != _request) return;
          setState(() {
            _page = null;
            _error = error;
          });
        });
  }

  @override
  Widget build(BuildContext context) {
    final colors = MushafColors.of(context);
    final page = _page;
    final error = _error;

    // A plain, instant swap — no AnimatedSwitcher, no fade, no keyed cross-
    // dissolve — so whichever state applies is on screen at full opacity on
    // the very frame it becomes true. See the class doc for why that matters
    // here specifically.
    final Widget content;
    final Color background;
    if (page != null) {
      content = CustomPaint(
        painter: _PagePainter(image: page.image, ink: colors.pageInk),
        child: const SizedBox.expand(),
      );
      background = colors.pageBackground;
    } else if (error != null) {
      content = _PageRenderError(pageNumber: widget.pageNumber);
      background = MushafColors.light.pageBackground;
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

/// Paints the rendered page across the whole box it is given.
///
/// Stretched to fill rather than fitted inside: the box is already this page's
/// own shape, taken from the same layout that produced the image, so the two
/// agree to within the rounding of a page-shape index built at a slightly
/// different width. Filling keeps the page and the ayah highlight drawn over
/// it in one coordinate space — see [AyahHighlightLayer], which scales its
/// word boxes against this same box — where fitting would letterbox one and
/// not the other.
class _PagePainter extends CustomPainter {
  final ui.Image image;

  /// What the rendered glyphs are painted as. The render itself is black on
  /// transparent; this recolours the ink and leaves the ground alone.
  final Color ink;

  const _PagePainter({required this.image, required this.ink});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..colorFilter = ColorFilter.mode(ink, BlendMode.srcIn);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Offset.zero & size,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _PagePainter oldDelegate) =>
      oldDelegate.image != image || oldDelegate.ink != ink;
}

/// A page taller than the window would otherwise report its own failure out
/// of sight, so this sits a fixed fraction down the page rather than centred:
/// on the Mushaf's tallest page in landscape, that keeps it inside the first
/// window-ful in either orientation.
class _PageRenderError extends StatelessWidget {
  final int pageNumber;

  const _PageRenderError({required this.pageNumber});

  /// How far down the page the message sits, as a fraction of the page's
  /// height. See the class doc.
  static const double _depth = 0.15;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: const Alignment(0, _depth * 2 - 1),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.broken_image_outlined,
              size: AppSizes.minTapTarget,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Page $pageNumber is unavailable',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
