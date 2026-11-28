import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../page_fit.dart';

/// One resolved wash: the rectangles to cover, in the page's own layout-pixel
/// space, plus how much to soften them. [padding] and [radius] are applied in
/// *rendered* pixels (after the page-to-screen scale), so a mark reads the same
/// weight whatever size the page is drawn at.
@immutable
class AyahHighlightRun {
  final List<Rect> rects;
  final Color color;
  final double padding;
  final double radius;

  const AyahHighlightRun({
    required this.rects,
    required this.color,
    required this.padding,
    required this.radius,
  });

  @override
  bool operator ==(Object other) =>
      other is AyahHighlightRun &&
      other.color == color &&
      other.padding == padding &&
      other.radius == radius &&
      listEquals(other.rects, rects);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(rects), color, padding, radius);
}

/// Paints every ayah-highlight wash for one page in a single pass — the one
/// painter behind `MushafHighlightLayer`, replacing the per-mark painters that
/// used to live inside `AyahHighlightLayer`.
///
/// [runs] are drawn in order, so the caller controls stacking by ordering them
/// bottom-first (see `AyahHighlightStyle`). Each rect is drawn as a rounded
/// rectangle, softened past its tight glyph box so it reads as ink laid under
/// the line rather than a box drawn around it.
class AyahHighlightPainter extends CustomPainter {
  final List<AyahHighlightRun> runs;

  /// The page's own layout-pixel size, which every run's rects are measured in.
  final double pageWidth;
  final double pageHeight;

  const AyahHighlightPainter({
    required this.runs,
    required this.pageWidth,
    required this.pageHeight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (pageWidth <= 0 || pageHeight <= 0) return;
    // The same rect the page image is drawn into (see [fitPageRect]), at one
    // uniform scale, so a wash sits exactly on its words.
    final page = fitPageRect(size, pageWidth, pageHeight);
    final scale = page.width / pageWidth;

    for (final run in runs) {
      final paint = Paint()..color = run.color;
      // One path per run, filled once: where two rects overlap (neighbouring
      // line strips of one ayah) the wash stays a single even tone instead of
      // doubling up.
      final path = Path();
      for (final rect in run.rects) {
        final scaled = Rect.fromLTRB(
          page.left + rect.left * scale - run.padding,
          page.top + rect.top * scale - run.padding,
          page.left + rect.right * scale + run.padding,
          page.top + rect.bottom * scale + run.padding,
        );
        path.addRRect(
          RRect.fromRectAndRadius(scaled, Radius.circular(run.radius)),
        );
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant AyahHighlightPainter oldDelegate) =>
      oldDelegate.pageWidth != pageWidth ||
      oldDelegate.pageHeight != pageHeight ||
      !listEquals(oldDelegate.runs, runs);
}
