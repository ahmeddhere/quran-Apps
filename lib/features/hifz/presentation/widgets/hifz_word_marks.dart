import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../quran/domain/page_layout.dart';
import '../../../quran/presentation/page_fit.dart';
import '../../domain/hifz_word.dart';

/// A Hifz lesson's results drawn on the Mushaf page itself: each recited
/// word's own box tinted green (correct), amber (unclear) or red (wrong or
/// missed), the word being said now in the accent colour.
///
/// Sits in `AyahHighlightLayer`'s stack in the same rendered pixel space as
/// the other page washes, so a mark tracks a pinch or drag with its word.
class HifzWordMarks extends StatelessWidget {
  final PageLayout layout;
  final Size renderedSize;

  /// Keyed by `(surah, ayah, wordPosition)` — see `HifzController.marks`.
  final Map<(int, int, int), HifzWordStatus> marks;

  const HifzWordMarks({
    super.key,
    required this.layout,
    required this.renderedSize,
    required this.marks,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    Color? colorOf(HifzWordStatus s) => switch (s) {
          HifzWordStatus.correct => colors.success,
          HifzWordStatus.unclear => colors.warning,
          HifzWordStatus.wrong || HifzWordStatus.missed => scheme.error,
          HifzWordStatus.current => scheme.primary,
          _ => null,
        };

    final rects = <(Rect, Color)>[];
    for (final box in layout.wordBboxes) {
      if (box.wordPosition <= 0) continue;
      final status = marks[(box.suraNumber, box.ayahNumber, box.wordPosition)];
      final color = status == null ? null : colorOf(status);
      if (color == null) continue;
      rects.add((
        Rect.fromLTRB(
          box.minX.toDouble(),
          box.minY.toDouble(),
          box.maxX.toDouble(),
          box.maxY.toDouble(),
        ),
        color,
      ));
    }
    if (rects.isEmpty || layout.width <= 0 || layout.height <= 0) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: CustomPaint(
        size: renderedSize,
        painter: _MarksPainter(
          rects: rects,
          page: fitPageRect(renderedSize, layout.width, layout.height),
          pageWidth: layout.width,
        ),
      ),
    );
  }
}

class _MarksPainter extends CustomPainter {
  final List<(Rect, Color)> rects;

  /// The rect the page image is drawn into (see [fitPageRect]).
  final Rect page;
  final double pageWidth;

  _MarksPainter({required this.rects, required this.page, required this.pageWidth});

  @override
  void paint(Canvas canvas, Size size) {
    final scale = page.width / pageWidth;
    for (final (rect, color) in rects) {
      final r = Rect.fromLTRB(
        page.left + rect.left * scale,
        page.top + rect.top * scale,
        page.left + rect.right * scale,
        page.top + rect.bottom * scale,
      );
      final radius = Radius.circular(r.height * 0.18);
      // A translucent wash the word stays readable through, and a firmer
      // bar under it so the colour still reads on a busy line.
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, radius),
        Paint()..color = color.withValues(alpha: 0.28),
      );
      final bar = Rect.fromLTWH(r.left, r.bottom - r.height * 0.09, r.width, r.height * 0.09);
      canvas.drawRRect(
        RRect.fromRectAndRadius(bar, Radius.circular(bar.height / 2)),
        Paint()..color = color.withValues(alpha: 0.85),
      );
    }
  }

  @override
  bool shouldRepaint(_MarksPainter old) =>
      old.page != page || old.pageWidth != pageWidth || old.rects.length != rects.length ||
      !_sameRects(old.rects, rects);

  static bool _sameRects(List<(Rect, Color)> a, List<(Rect, Color)> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
