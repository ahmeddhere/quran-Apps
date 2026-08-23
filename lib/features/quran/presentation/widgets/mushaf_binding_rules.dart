import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/mushaf_colors.dart';

/// The rule printed down the spine edge of a Mushaf leaf, which is what makes
/// a single page on a screen read as one half of an open book rather than as
/// a picture of a page.
///
/// A Mushaf is bound right-to-left, so odd pages are rectos: they sit on the
/// **right** of the spread with the spine down their **left** edge, and even
/// pages mirror them. The right page of a facing pair carries a **filled
/// bar**, and the left page carries a single **line**:
///
///     left page (verso)             right page (recto)
///     |                   |     ||                     |
///     |             (line)|     ||(bar)                |
///
/// The sides therefore follow the parity of [pageNumber] and nothing else. The
/// reader builds one of these per page inside its `PageView`, so the rule is
/// part of the leaf: it travels with it as it is flipped, and a page arrived
/// at by swipe, edge tap or search hit is ruled the same way as one opened
/// directly.
///
/// Drawn *over* the page image rather than under it. The scan is opaque paper
/// edge to edge, so a rule painted beneath it would never be seen; it is laid
/// in the outer margin the scan leaves blank, clear of the script.
class MushafBindingRules extends StatelessWidget {
  /// 1-based Mushaf page number. Its parity decides which edge is the spine
  /// and which of the two treatments this page gets.
  final int pageNumber;

  /// The margin the page's own labels are inset by. The rule is drawn at a
  /// fraction of it ([_insetFraction]) so it stays outboard of the Surah,
  /// Juz' and folio text instead of running through it — and clear of the
  /// script the scan itself leaves blank in its own margin.
  final double labelInset;

  /// System gesture-bar inset at the bottom of the screen. The rule stops
  /// above it, so it ends on the leaf rather than under the navigation bar.
  final double bottomInset;

  const MushafBindingRules({
    super.key,
    required this.pageNumber,
    required this.labelInset,
    this.bottomInset = 0,
  });

  /// How far in from the page edge the rule sits, as a fraction of
  /// [labelInset]. Under a half, so there is visibly more room between the
  /// rule and the text than between the rule and the edge — the rule belongs
  /// to the margin, not to the text block. Comfortably wider than the bar
  /// itself, so the thicker of the two treatments never crowds the script.
  static const double _insetFraction = 0.45;

  /// Weight of the left page's single line.
  static const double _lineWidth = 1.0;

  /// Weight of the right page's filled bar — two lines' worth, with the gap
  /// between them filled solid rather than left as two separate hairlines.
  static const double _barWidth = 4.0;

  /// How far short of the top and bottom edges the rule stops. A rule running
  /// clean off both ends reads as a screen divider; stopping short of the trim
  /// is what makes it read as printed on a leaf.
  static const double _endFraction = 0.018;
  static const double _minEnd = 6;
  static const double _maxEnd = 18;

  /// True when [pageNumber] is the right page of its facing pair — the
  /// recto, which sits on the right of an open spread with the spine, and so
  /// the filled bar, down its own left edge.
  static bool isRightPageFor(int pageNumber) => pageNumber.isOdd;

  /// The one rule [pageNumber] carries, within [size]: a thin line on its
  /// right edge if it is the left page of its pair, or a thick filled bar on
  /// its left edge if it is the right page.
  ///
  /// Pure geometry, so the layout can be asserted directly in a test instead
  /// of through a golden of a single hairline.
  static Rect ruleFor({
    required Size size,
    required int pageNumber,
    required double labelInset,
    double bottomInset = 0,
  }) {
    final edge = labelInset * _insetFraction;
    final end = (size.height * _endFraction).clamp(_minEnd, _maxEnd);
    final top = end;
    // max(): on a viewport too short to hold both margins the rule collapses
    // to nothing rather than inverting into a rect with a negative height.
    final bottom = math.max(top, size.height - bottomInset - end);

    final isRightPage = isRightPageFor(pageNumber);
    final width = isRightPage ? _barWidth : _lineWidth;
    // Right page: spine (and the bar) on its left edge. Left page: spine
    // (and the line) on its right edge.
    final left = isRightPage ? edge : size.width - edge - width;
    return Rect.fromLTRB(left, top, left + width, bottom);
  }

  @override
  Widget build(BuildContext context) {
    // IgnorePointer rather than relying on CustomPaint's default hit
    // behaviour: the rule lies across the reader's edge tap zones, and a page
    // that stopped turning along an invisible strip would be a mystery.
    return IgnorePointer(
      child: CustomPaint(
        painter: _BindingRulePainter(
          pageNumber: pageNumber,
          labelInset: labelInset,
          bottomInset: bottomInset,
          color: MushafColors.of(context).bindingRule,
          // The rule is snapped to whole device pixels; one that lands on a
          // half pixel is drawn as two grey ones.
          devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
        ),
      ),
    );
  }
}

class _BindingRulePainter extends CustomPainter {
  final int pageNumber;
  final double labelInset;
  final double bottomInset;
  final Color color;
  final double devicePixelRatio;

  const _BindingRulePainter({
    required this.pageNumber,
    required this.labelInset,
    required this.bottomInset,
    required this.color,
    required this.devicePixelRatio,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // A filled rect with anti-aliasing off, not drawLine: once a rule is on
    // the pixel grid there is nothing left to smooth, and anti-aliasing would
    // only bleed its edge back out into a soft grey band.
    final paint = Paint()
      ..color = color
      ..isAntiAlias = false;

    final rule = MushafBindingRules.ruleFor(
      size: size,
      pageNumber: pageNumber,
      labelInset: labelInset,
      bottomInset: bottomInset,
    );
    canvas.drawRect(_snapped(rule), paint);
  }

  /// Pulls the rule onto whole device pixels, keeping it at least one pixel
  /// wide so a sub-pixel hairline is drawn crisply rather than rounded away.
  Rect _snapped(Rect rule) {
    final left = (rule.left * devicePixelRatio).roundToDouble();
    final width = math.max(1, (rule.width * devicePixelRatio).round());
    return Rect.fromLTRB(
      left / devicePixelRatio,
      rule.top,
      (left + width) / devicePixelRatio,
      rule.bottom,
    );
  }

  @override
  bool shouldRepaint(_BindingRulePainter old) =>
      // pageNumber, not just its parity: the reader keys a frame per page, so
      // a change here means the leaf itself changed.
      old.pageNumber != pageNumber ||
      old.labelInset != labelInset ||
      old.bottomInset != bottomInset ||
      old.color != color ||
      old.devicePixelRatio != devicePixelRatio;
}
