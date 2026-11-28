import 'dart:math' as math;
import 'dart:ui' as ui;

/// How a device picks its set of Mushaf images, and how the fifteen line
/// images of a page are laid out on its screen — Quran Android's line-by-line
/// Mushaf (the 1441 print), ported.
///
/// A page is not one picture. It is fifteen: one image per Mushaf line, all the
/// same width and all [lineHeightRatio] as tall as they are wide, each with the
/// script on the same baseline. The app stacks them on a grid whose spacing it
/// chooses from the window it has, so one set of files fits a short wide tablet
/// and a tall narrow phone alike: the script is the same size on every screen
/// and only the gaps between the lines change. That is the whole of how one
/// Mushaf fills a screen whatever its shape.
abstract final class MushafWidth {
  /// The widths a set is published in, narrowest first. The widest is as near
  /// as a multiple of 21 gets to Quran Android's own 1440 (its 1441 print is
  /// 1440 wide, 232 tall); the others are for screens that would only
  /// downscale it, so a device never downloads more pixels than it can show.
  ///
  /// Every one is a **multiple of 21**, which is what keeps the script the same
  /// size in every set: the page server sets it at `int(width / 21)` whole
  /// points, which is exactly a twenty-first of the width only when the width
  /// divides by 21. On 480 or 900 it rounded down and the script came out 1-3 %
  /// smaller than on 1080 (measured), so two phones showed the same line at
  /// different sizes.
  static const List<int> buckets = [378, 483, 546, 735, 903, 1092, 1449];

  /// The width for a screen whose **shorter** physical side is [shortestSidePx]:
  /// the smallest set at least as wide as the screen, or the widest. Chosen
  /// from physical pixels (not dp, not density) and once, so one set serves
  /// portrait and landscape and a rotation never asks for another download.
  static int forShortestSide(double shortestSidePx) {
    for (final width in buckets) {
      if (shortestSidePx <= width) return width;
    }
    return buckets.last;
  }

  /// The width for the screen this app is running on.
  ///
  /// `Display.size` is not reliably physical on every embedder (on one phone it
  /// answered in logical pixels), while `physicalSize` always is, so the larger
  /// of the two shortest sides is taken.
  static int forDisplay() {
    final shortest = displayShortestSide();
    return shortest == null ? buckets.last : forShortestSide(shortest);
  }

  /// The screen's shorter physical side, in pixels, or null when it cannot be
  /// told — what every set chooses its width from.
  static double? displayShortestSide() {
    final view = ui.PlatformDispatcher.instance.implicitView;
    final sides = <double>[
      ?view?.display.size.shortestSide,
      ?view?.physicalSize.shortestSide,
    ];
    if (sides.isEmpty) return null;
    final shortest = sides.reduce(math.max);
    if (!shortest.isFinite || shortest <= 0) return null;
    return shortest;
  }

  /// Lines on a page. The two opening pages have eight and sit in the middle of
  /// the fifteen rows; their other rows are blank images.
  static const int linesPerPage = 15;

  /// A line image's height as a fraction of its width: 174 / 1080, Quran
  /// Android's own (its lines are 1440 x 232).
  static const double lineHeightRatio = 174 / 1080;

  static int lineHeightFor(int width) => (width * lineHeightRatio).round();

  /// The shortest and tallest a page may be drawn, as height ÷ width. Quran
  /// Android lets a page run from 1.60 to 1.84; below the least, the lines would
  /// be pushed closer together than the script was drawn for, and above the
  /// most they would drift apart until the page stops reading as a page.
  /// [maxPageRatio] is a little taller than Quran Android's so that a tall
  /// phone is filled rather than left with a band at each end.
  static const double minPageRatio = 1.60;
  static const double maxPageRatio = 2.10;

  /// The shape to draw a page in for a reading window of height ÷ width
  /// [windowRatio]: as tall as the window allows, within the limits above.
  static double pageRatioFor(double windowRatio) {
    if (!windowRatio.isFinite) return minPageRatio;
    return windowRatio.clamp(minPageRatio, maxPageRatio);
  }
}

/// Where the fifteen lines of a page go, for one set [width] and one page shape
/// [ratio] — Quran Android's `QuranLineLayout`.
///
/// One value used by both the painter and the word geometry, so a highlight
/// drawn over a line can never be measured against a different grid than the
/// line itself was drawn on.
class LinePageGrid {
  /// Width of the set's line images, and of the page.
  final int width;

  /// Height ÷ width of the page.
  final double ratio;

  const LinePageGrid({required this.width, required this.ratio});

  /// Height of the page, in the pixels of the set.
  int get height => (width * ratio).floor();

  int get lineHeight => MushafWidth.lineHeightFor(width);

  /// Top of grid row [slot] (0 … 14): the rows are spread evenly from the top of
  /// the page to the bottom of its last line, so neighbouring lines overlap
  /// when [lineHeight] is more than the gap between rows — which is how the
  /// script's tall marks are never clipped at a line's edge.
  int slotTop(int slot) =>
      ((height - lineHeight) / (MushafWidth.linesPerPage - 1) * slot).floor();

  @override
  bool operator ==(Object other) =>
      other is LinePageGrid && other.width == width && other.ratio == ratio;

  @override
  int get hashCode => Object.hash(width, ratio);
}
