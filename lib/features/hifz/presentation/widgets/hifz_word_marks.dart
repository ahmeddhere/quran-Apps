import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../quran/domain/page_layout.dart';
import '../../../quran/presentation/page_fit.dart';
import '../../domain/hifz_lesson.dart';
import '../../domain/hifz_word.dart';

/// The "almost" yellow. The theme's own warning colour is a dark brown-gold
/// that reads as brown under a translucent wash; the reader asked for yellow.
const Color macalinYellow = Color(0xFFE6A800);

/// A Macalin lesson's results drawn on the Mushaf page itself:
///
///  * each recited word highlighted — green (correct), yellow (unclear) or
///    red (wrong or missed), the word being said now in light blue;
///  * once the lesson is done with an ayah, a ring round its number — green
///    (right every time), yellow (right after a retry) or red (still weak).
///
/// Sits in `AyahHighlightLayer`'s stack in the same rendered pixel space as
/// the other page washes, so the marks track a drag with their words.
class HifzWordMarks extends StatelessWidget {
  final PageLayout layout;
  final Size renderedSize;

  /// Keyed by `(surah, ayah, wordPosition)` — see `HifzController.marks`.
  final Map<(int, int, int), HifzWordStatus> marks;

  /// Keyed by `(surah, ayah)` — see `HifzController.grades`.
  final Map<(int, int), HifzAyahGrade> grades;

  const HifzWordMarks({
    super.key,
    required this.layout,
    required this.renderedSize,
    required this.marks,
    this.grades = const {},
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    Color? wordColor(HifzWordStatus s) => switch (s) {
          HifzWordStatus.correct => colors.success,
          HifzWordStatus.unclear => macalinYellow,
          HifzWordStatus.wrong || HifzWordStatus.missed => scheme.error,
          HifzWordStatus.current => scheme.primary,
          _ => null,
        };
    Color ringColor(HifzAyahGrade g) => switch (g) {
          HifzAyahGrade.good => colors.success,
          HifzAyahGrade.retried => macalinYellow,
          HifzAyahGrade.weak => scheme.error,
        };

    final words = <(Rect, Color)>[];
    final roundels = <(int, int), List<WordBbox>>{};
    final lastWords = <(int, int), WordBbox>{};
    for (final box in layout.wordBboxes) {
      final key = (box.suraNumber, box.ayahNumber);
      if (box.wordPosition <= 0) {
        if (grades.containsKey(key)) (roundels[key] ??= []).add(box);
        continue;
      }
      final last = lastWords[key];
      if (last == null || box.wordPosition > last.wordPosition) lastWords[key] = box;
      final status = marks[(box.suraNumber, box.ayahNumber, box.wordPosition)];
      final color = status == null ? null : wordColor(status);
      if (color != null) words.add((_rectOf(box), color));
    }

    final rings = <(Rect, Color)>[
      for (final entry in grades.entries)
        if (roundelOf(roundels[entry.key], lastWords[entry.key]) case final box?)
          (_rectOf(box), ringColor(entry.value)),
    ];

    if ((words.isEmpty && rings.isEmpty) || layout.width <= 0 || layout.height <= 0) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: CustomPaint(
        size: renderedSize,
        painter: _MarksPainter(
          words: words,
          rings: rings,
          page: fitPageRect(renderedSize, layout.width, layout.height),
          pageWidth: layout.width,
        ),
      ),
    );
  }

  static Rect _rectOf(WordBbox box) => Rect.fromLTRB(
        box.minX.toDouble(),
        box.minY.toDouble(),
        box.maxX.toDouble(),
        box.maxY.toDouble(),
      );

  /// An ayah's number roundel, from its position-0 boxes. A page puts more
  /// than the roundel at position 0 — Surah headers, the basmala line, and
  /// small marks such as a stop sign above a word — so the roundel is the
  /// *largest, roughly round* one; of equals, the one on the line of the
  /// ayah's last word (a roundel closes its ayah).
  static WordBbox? roundelOf(List<WordBbox>? candidates, WordBbox? lastWord) {
    if (candidates == null || candidates.isEmpty) return null;
    double roundness(WordBbox b) {
      final w = (b.maxX - b.minX).toDouble(), h = (b.maxY - b.minY).toDouble();
      if (w <= 0 || h <= 0) return 0;
      return w < h ? w / h : h / w;
    }

    final round = candidates.where((b) => roundness(b) >= 0.6).toList();
    final pool = round.isEmpty ? candidates : round;
    WordBbox best = pool.first;
    int area(WordBbox b) => (b.maxX - b.minX) * (b.maxY - b.minY);
    for (final box in pool.skip(1)) {
      final bigger = area(box) > area(best);
      final same = area(box) == area(best);
      final onLastLine = lastWord != null && box.lineNumber == lastWord.lineNumber;
      if (bigger || (same && onLastLine)) best = box;
    }
    return best;
  }
}

class _MarksPainter extends CustomPainter {
  final List<(Rect, Color)> words;
  final List<(Rect, Color)> rings;

  /// The rect the page image is drawn into (see [fitPageRect]).
  final Rect page;
  final double pageWidth;

  _MarksPainter({
    required this.words,
    required this.rings,
    required this.page,
    required this.pageWidth,
  });

  Rect _onScreen(Rect rect) {
    final scale = page.width / pageWidth;
    return Rect.fromLTRB(
      page.left + rect.left * scale,
      page.top + rect.top * scale,
      page.left + rect.right * scale,
      page.top + rect.bottom * scale,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    // A highlighter wash behind each word: translucent, so the word reads
    // through it in its own ink.
    for (final (rect, color) in words) {
      final r = _onScreen(rect).inflate(1);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(r.height * 0.22)),
        Paint()..color = color.withValues(alpha: 0.32),
      );
    }
    for (final (rect, color) in rings) {
      final r = _onScreen(rect);
      final radius = r.longestSide / 2 * 1.08;
      canvas.drawCircle(
        r.center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (radius * 0.16).clamp(1.5, 4.0)
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_MarksPainter old) =>
      old.page != page ||
      old.pageWidth != pageWidth ||
      !_same(old.words, words) ||
      !_same(old.rings, rings);

  static bool _same(List<(Rect, Color)> a, List<(Rect, Color)> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
