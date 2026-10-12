import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/constants/mushaf.dart';
import '../../../../l10n/l10n.dart';
import '../../data/mushaf_page_store.dart';
import '../../domain/page_layout.dart';

/// Fixed margin metadata framing a Mushaf page: the Surah name at the
/// top-left, the Juz' at the top-right, and the page number in the bottom
/// margin — bottom-right on odd pages, bottom-left on even ones, so the folio
/// always sits on the outer corner of the spread as it does in print.
///
/// The two bands are laid out as siblings of [child], not stacked over it: the
/// page takes the height that is left and, being drawn with [BoxFit.contain],
/// simply scales down to fit. Nothing can therefore be printed underneath the
/// metadata, whatever the page's aspect ratio.
///
/// Every measurement is derived from the space the widget is given, so the
/// margins stay proportional from a small handset to a tablet while the
/// metadata keeps the same place on every page.
class QuranPageMetadata extends StatefulWidget {
  /// 1-based Mushaf page number; its parity decides the footer's side.
  final int pageNumber;

  /// Latin transliteration of the Surah this page belongs to (e.g.
  /// "Al-Faatiha"), as recorded in the database.
  final String surahName;

  /// Juz' this page belongs to, as recorded in the database.
  final int juzNumber;

  /// Whether the Surah name, Juz' number and page number are actually drawn
  /// — the reader's "Show page info" preference.
  ///
  /// The two bands are always reserved at their usual height even when this
  /// is false, rather than collapsed to zero: the page itself, the binding
  /// rules and every geometry calculation derived from this widget's total
  /// height (see [totalHeightFor], used by Auto Scroll's fixed-extent list)
  /// stay exactly as they are whether or not the labels inside the bands are
  /// drawn, so toggling this never reflows the page underneath it.
  final bool showInfo;

  /// The page itself, given whatever height the two bands leave over.
  final Widget child;

  /// Where this page's script is, so the header and folio can be set against
  /// the first and last *line* rather than against the page box.
  ///
  /// Optional, and the widget is correct without it: given null — a caller
  /// that has no store, or a page whose layout has not landed yet — the labels
  /// sit centred in their bands, which is where they always used to sit. The
  /// store is asked rather than passed a layout because the layout arrives
  /// asynchronously and this widget has to rebuild when it does; the request
  /// is the same coalesced one `QuranPageImage` makes for the same page, so it
  /// costs no extra fetch.
  final MushafPageStore? pageStore;

  const QuranPageMetadata({
    super.key,
    required this.pageNumber,
    required this.surahName,
    required this.juzNumber,
    required this.child,
    this.showInfo = true,
    this.pageStore,
  });

  /// How far the running header's baseline sits above the first line, and the
  /// folio below the last, as a multiple of the page's own line height.
  ///
  /// A multiple of the *drawn* leading rather than a fixed dp figure, so the
  /// header keeps the same optical distance from the script whether the page
  /// was cut to a tall handset window (wide leading) or left at the Mushaf's
  /// natural shape on a tablet (tight leading).
  ///
  /// **These are the two numbers to tune.** Lower is tighter: 1.0 sets the
  /// header exactly one line off the block, as if it were a line of the page
  /// itself. See the class doc for what the figures work out to on a handset.
  static const double headerGapLines = 1.2;
  static const double footerGapLines = 1.2;

  /// Least clearance, in logical pixels, between a label and the edge of the
  /// frame it sits in. A page cut to a tall window leaves almost no blank
  /// paper above the first line, so without this the header is pinned to the
  /// very top (and the folio to the very bottom) of the screen, touching the
  /// status bar / gesture bar. Raise it to pull both further in.
  static const double edgeInset = 14;

  /// Height of one band as a fraction of the page, then clamped so the margin
  /// is neither cramped on a short screen nor wasteful on a tall one.
  static const double _bandFraction = 0.042;
  static const double _minBand = 22;
  static const double _maxBand = 40;

  /// Horizontal inset, likewise proportional and clamped.
  static const double _insetFraction = 0.05;
  static const double _minInset = 12;
  static const double _maxInset = 40;

  /// Type size as a fraction of the band, so the text scales with the margin
  /// it sits in rather than overflowing it on a small screen.
  static const double _fontFraction = 0.42;
  static const double _minFontSize = 11;
  static const double _maxFontSize = 16;

  /// Gap keeping a long Surah name clear of the Juz' label.
  static const double _labelGap = 12;

  /// The total height a box needs if this widget is to leave exactly
  /// [contentHeight] for [child] once its own two bands are taken out — the
  /// inverse of the `constraints.maxHeight -> band` calculation [build]
  /// performs, for a caller (a fixed-extent list, primarily) that has to
  /// commit to an item's total height before the content it will wrap is
  /// known to fit inside it.
  static double totalHeightFor(double contentHeight) {
    // Solved directly rather than iterated: within the clamp's own range,
    // `total = content + 2 * (total * _bandFraction)` has one linear fixed
    // point; outside it, the band is simply the clamp's own bound, and total
    // follows from that directly. Checking the unclamped fixed point against
    // the bounds is equivalent to checking the clamped total's own band
    // against them, so this is exact, not an approximation.
    final unclamped = contentHeight * _bandFraction / (1 - 2 * _bandFraction);
    final band = unclamped.clamp(_minBand, _maxBand);
    return contentHeight + 2 * band;
  }

  /// The height left for [child] inside a box of [totalHeight] — the same
  /// `maxHeight -> band` calculation [build] performs, exposed so a caller
  /// that has to know the reading window *before* laying it out agrees with
  /// what [build] will actually do.
  ///
  /// [bottomInset] must be the same `MediaQuery.viewPaddingOf(context).bottom`
  /// [build] reads: the *bottom* band is a band plus that inset, so a caller
  /// that left it out would think the page had more height than it gets — by
  /// as much as the whole gesture strip on a 3-button device.
  static double contentHeightFor(
    double totalHeight, {
    double bottomInset = 0,
  }) =>
      totalHeight -
      2 * (totalHeight * _bandFraction).clamp(_minBand, _maxBand) -
      bottomInset;

  /// The reader's top bar, as tall as it is where it crosses the page —
  /// [ReaderChromeSizes.capsuleHeight] plus [ReaderChromeSizes.capsuleGap].
  ///
  /// `ReaderTopBar` floats a glass capsule rather than filling a full-width
  /// toolbar, so its footprint is not [kToolbarHeight] but the capsule's own
  /// height. The gap *below* the capsule is not added — the page is fully
  /// visible there, nothing floats over it — but the gap *above* it is: the
  /// capsule's `Padding` pushes it down by that same gap from the top of the
  /// reader's `SafeArea(bottom: false)`, so the capsule's own lowest pixel
  /// sits one gap further into the page than its bare height alone would
  /// suggest. Leaving that gap out of this figure is what used to let the
  /// capsule's bottom edge dip into the first line on a short band. The
  /// status-bar inset itself is still not added, for the reason it never
  /// was: the page's box already starts below the status bar, so only the
  /// capsule (and its own lead-in gap) overlaps it.
  ///
  /// Spelled here as a literal rather than importing `ReaderChromeSizes` so
  /// this widget does not depend on the screen that uses it; kept equal to
  /// it by `mushaf_page_geometry_test.dart`.
  static const double _topBarHeight = 56;

  /// The reciter bar at the foot of the reader — `ReaderReciterBar.height`.
  ///
  /// Kept as a literal for the same reason, and pinned against the real one by
  /// `mushaf_page_geometry_test.dart` so the two cannot drift apart. The
  /// gesture inset below it is not added for the mirror of the reason above:
  /// the bar keeps its own safe padding inside that strip.
  static const double _bottomBarHeight = 48;

  /// Height kept clear at *each* end of the page for the reader's bars, beyond
  /// what the metadata band at that end already provides.
  ///
  /// The bars float over the page rather than taking a band of their own (see
  /// the reader's `_immersiveOverlayAppBar`), so what they need is somewhere to
  /// float that is not script. The band is already blank, so only the shortfall
  /// has to come out of the page — and on a display whose band is taller than
  /// its bars, nothing does.
  ///
  /// The same figure at both ends, taken from whichever bar needs more, because
  /// `_PageMetrics.offsetFor` *centres* a page that does not fill its window:
  /// the leftover height is split evenly whatever we ask for, so reserving the
  /// two shortfalls separately would leave the bigger of them short by half
  /// their difference. Reserving the larger twice is what actually clears both.
  static double _chromeAllowance(double band) =>
      math.max(0, math.max(_topBarHeight, _bottomBarHeight) - band);

  /// Height ÷ width of the window one page is actually read in on this
  /// display, which is the shape the page server should cut a page to.
  ///
  /// Not the panel's own ratio. Two things are height the page will never be
  /// given, and asking for a page as tall as the whole screen would simply push
  /// the overflow back out as the scroll the letterbox replaced:
  ///
  ///  * the two metadata bands, which are laid out beside the page, and
  ///  * the reader's own bars, which are not — they float over the page, so
  ///    what they need is somewhere to float that is not script. Reserving it
  ///    here is what keeps the top bar and the reciter bar clear of the first
  ///    and last line once the page covers its window (before the page was cut
  ///    to the window there was 85px of letterbox at each end for them to sit
  ///    in, and nobody had to think about it). See [_chromeAllowance].
  ///
  /// Taken from the *display* and from its portrait orientation — longest side
  /// upright, shortest side across — for the same reason
  /// [MushafPageStore.renderWidthForDisplay] is: it has to be one stable number
  /// per device that a rotation cannot change, because the page shape is part
  /// of the disk cache's identity. Landscape is the squat case the server
  /// floors at the natural page shape anyway.
  ///
  /// Read through [WidgetsBinding] rather than `ui.PlatformDispatcher.instance`
  /// so a test can put it on a real handset's display; the binding is up well
  /// before the only caller (`AppDependencies.bootstrap`) runs.
  static double readingAspectForDisplay() {
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    final display = view?.display;
    final size = display?.size;
    final dpr = display?.devicePixelRatio ?? 1.0;
    if (size == null || dpr <= 0 || !size.isFinite || size.shortestSide <= 0) {
      return 1 / Mushaf.naturalPageAspectRatio;
    }
    final logicalWidth = size.shortestSide / dpr;
    final logicalHeight = size.longestSide / dpr;

    // The reader's own `SafeArea(bottom: false)` takes the status bar off the
    // top before this widget is measured, so the box it is laid out in is that
    // much shorter than the panel. Insets are reported in physical pixels, and
    // for the panel as it is held; the shape is decided in portrait, so the
    // status bar is the top inset.
    final padding = view!.viewPadding;
    final boxHeight = math.max(0.0, logicalHeight - padding.top / dpr);
    final band = (boxHeight * _bandFraction).clamp(_minBand, _maxBand);

    final window =
        contentHeightFor(boxHeight, bottomInset: padding.bottom / dpr) -
        2 * _chromeAllowance(band);
    if (window <= 0) return 1 / Mushaf.naturalPageAspectRatio;
    return window / logicalWidth;
  }

  @override
  State<QuranPageMetadata> createState() => _QuranPageMetadataState();
}

class _QuranPageMetadataState extends State<QuranPageMetadata> {
  PageInkExtent? _ink;

  /// Bumped per request so a layout that lands after the reader has swiped on
  /// cannot place this leaf's labels against another page's script.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _loadInk();
  }

  @override
  void didUpdateWidget(covariant QuranPageMetadata oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageNumber != widget.pageNumber ||
        oldWidget.pageStore != widget.pageStore) {
      _loadInk();
    }
  }

  /// Settles this page's ink geometry, without [setState]: every caller is
  /// either [initState] or already inside a rebuild.
  void _loadInk() {
    final store = widget.pageStore;
    final request = ++_request;
    if (store == null) {
      _ink = null;
      return;
    }

    // Already decoded — take it on this very frame, so turning back to a page
    // just left does not flash its labels from the fallback position to the
    // fitted one.
    final ready = store.layoutOf(widget.pageNumber)?.inkExtent;
    _ink = ready;
    if (ready != null) return;

    store
        .render(widget.pageNumber)
        .then((rendered) {
          if (!mounted || request != _request) return;
          final ink = rendered.layout.inkExtent;
          if (ink == null) return; // an older server: keep the fallback
          setState(() => _ink = ink);
        })
        .onError((error, stackTrace) {
          // The page itself reports its own failure (see `QuranPageImage`);
          // here it only means the labels stay where they always sat.
          if (!mounted || request != _request) return;
          setState(() => _ink = null);
        });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // viewPadding, not padding: it keeps the gesture-bar inset while the
    // keyboard is open, where padding collapses to zero and the footer would
    // jump down onto the system bar as the reader's search field opens.
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return LayoutBuilder(
      builder: (context, constraints) {
        final band = (constraints.maxHeight * QuranPageMetadata._bandFraction)
            .clamp(QuranPageMetadata._minBand, QuranPageMetadata._maxBand);
        final inset = (constraints.maxWidth * QuranPageMetadata._insetFraction)
            .clamp(QuranPageMetadata._minInset, QuranPageMetadata._maxInset);
        final style = theme.textTheme.bodySmall?.copyWith(
          fontSize: (band * QuranPageMetadata._fontFraction).clamp(
            QuranPageMetadata._minFontSize,
            QuranPageMetadata._maxFontSize,
          ),
          fontWeight: FontWeight.w500,
          // The band is a fixed height and holds one line, so the type scale's
          // own leading would only push the label off centre inside it.
          height: 1.1,
          // The scheme's muted ink rather than a translucent onSurface: it
          // holds 4.5:1 against the page at this size, an alpha does not.
          color: theme.colorScheme.onSurfaceVariant,
        );

        final places = _placeLabels(
          constraints: constraints,
          band: band,
          bottomInset: bottomInset,
          style: style,
        );

        return Stack(
          // The rules are the only positioned-by-fill layer; the metadata
          // column is sized by the stack itself, exactly as it was before.
          fit: StackFit.expand,
          children: [
            // The bands are still *reserved* here, as siblings of the page, so
            // the page box is the same rectangle it has always been and the
            // labels moving toward it cannot reflow it. They are empty now:
            // the labels themselves are positioned over the stack below, which
            // is what lets them sit against the script rather than against the
            // page boundary.
            Column(
              children: [
                SizedBox(height: band),
                Expanded(child: widget.child),
                SizedBox(height: band + bottomInset),
              ],
            ),
            if (widget.showInfo) ...[
              Positioned(
                left: inset,
                right: inset,
                top: places.headerTop,
                child: Row(
                  // Physical left/right, fixed by an explicit direction: the
                  // Surah name stays at the left edge and the Juz' at the
                  // right however the surrounding app is laid out.
                  textDirection: TextDirection.ltr,
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          widget.surahName,
                          textDirection: TextDirection.ltr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: style,
                        ),
                      ),
                    ),
                    const SizedBox(width: QuranPageMetadata._labelGap),
                    Text(
                      context.l10n.commonJuzNumber(widget.juzNumber),
                      style: style,
                    ),
                  ],
                ),
              ),
              Positioned(
                left: inset,
                right: inset,
                top: places.footerTop,
                child: Align(
                  // Unchanged: the folio keeps the outer corner of the spread,
                  // bottom-right on odd pages and bottom-left on even, the way
                  // it is set in print. Only its *height* moves here.
                  alignment: widget.pageNumber.isOdd
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Text('${widget.pageNumber}', style: style),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  /// Where the running header and the folio go, as the `top` of each label.
  ///
  /// With this page's ink geometry known, both are set against the script:
  /// the header's *baseline* sits [QuranPageMetadata.headerGapLines] line
  /// heights above the first line, and the folio's cap top the same distance
  /// below the last. Because the gap is measured from the line rather than
  /// from the page boundary, a short page — the Fatiha spread, whose block is
  /// centred with blank paper above and below it — draws its header lower down
  /// rather than stranding it at the top of the sheet.
  ///
  /// Without it, both fall back to the centre of their own band, which is
  /// where they sat before any of this.
  _LabelPlacement _placeLabels({
    required BoxConstraints constraints,
    required double band,
    required double bottomInset,
    required TextStyle? style,
  }) {
    // The label's own metrics, so "baseline" means the baseline and not the
    // top of the text box. Measured rather than guessed at from the font size:
    // the two differ by several pixels at this scale, which is a quarter of
    // the gap being set here.
    final probe = TextPainter(
      text: TextSpan(text: '0', style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final ascent = probe.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    final labelHeight = probe.height;

    // Centred in the bands: the fallback, and the shape of what we are moving
    // away from.
    final fallbackHeaderTop = (band - labelHeight) / 2;
    final fallbackFooterTop =
        constraints.maxHeight - bottomInset - (band + labelHeight) / 2;

    final ink = _ink;
    if (ink == null || !constraints.hasBoundedHeight) {
      return _LabelPlacement(fallbackHeaderTop, fallbackFooterTop);
    }

    // Where the page is actually drawn, at rest. The same rule
    // `MushafPageSurface` resolves: as wide as the window unless that would
    // make it taller than the window, in which case it fits the height and
    // letterboxes at the sides. A reader who has pinched in is deliberately
    // not tracked — the labels belong to the leaf, not to the magnifier.
    final contentTop = band;
    final contentHeight = constraints.maxHeight - 2 * band - bottomInset;
    if (contentHeight <= 0 || constraints.maxWidth <= 0) {
      return _LabelPlacement(fallbackHeaderTop, fallbackFooterTop);
    }
    // Width / height, the unit `MushafPageStore.aspectRatioOf` already
    // answers in -- not inverted again.
    final aspect = _pageAspect();
    final pageWidth =
        constraints.maxWidth *
        math.min(1.0, contentHeight * aspect / constraints.maxWidth);
    final pageHeight = pageWidth / aspect;
    final pageTop = contentTop + (contentHeight - pageHeight) / 2;

    final firstLineTop = pageTop + ink.topFraction * pageHeight;
    final lastLineBottom = pageTop + ink.bottomFraction * pageHeight;
    final lineHeight = ink.lineHeightFraction * pageHeight;

    // The header by its baseline, the folio by its cap top -- the visual
    // mirror of each other around the block.
    var headerTop =
        firstLineTop - QuranPageMetadata.headerGapLines * lineHeight - ascent;
    var footerTop =
        lastLineBottom + QuranPageMetadata.footerGapLines * lineHeight;

    // Both are free to move as far *inward* as the script asks -- that is the
    // point of measuring from the line rather than from the page boundary, and
    // what a short page needs. They are held off only two things: the edge of
    // the frame, and the script itself.
    const edge = QuranPageMetadata.edgeInset;
    headerTop = headerTop.clamp(
      edge,
      math.max(edge, firstLineTop - labelHeight),
    );
    final footerFloor =
        constraints.maxHeight - bottomInset - labelHeight - edge;
    footerTop = footerTop.clamp(
      math.min(math.max(0.0, lastLineBottom), math.max(0.0, footerFloor)),
      math.max(0.0, footerFloor),
    );
    return _LabelPlacement(headerTop, footerTop);
  }

  /// This page's width ÷ height, taken from the store when it is known so the
  /// label placement and the scan agree even if the two ever disagree about
  /// the page shape.
  double _pageAspect() =>
      widget.pageStore?.aspectRatioOf(widget.pageNumber) ??
      Mushaf.naturalPageAspectRatio;
}

/// The `top` of each label, in the coordinate space of the whole frame.
@immutable
class _LabelPlacement {
  final double headerTop;
  final double footerTop;

  const _LabelPlacement(this.headerTop, this.footerTop);
}
