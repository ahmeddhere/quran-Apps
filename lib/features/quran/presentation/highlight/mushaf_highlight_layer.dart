import 'package:flutter/material.dart';

import '../../../../core/theme/mushaf_colors.dart';
import '../../domain/page_layout.dart';
import 'ayah_highlight.dart';
import 'ayah_highlight_geometry.dart';
import 'ayah_highlight_painter.dart';

/// The one way to wash ayahs on a rendered Mushaf page.
///
/// Give it the page's [layout], the [renderedSize] it is currently painted in,
/// and the list of ayahs to mark — each an [AyahHighlight] carrying its own
/// [AyahHighlightStyle] — and it resolves every one to its colour and shape and
/// paints them all in a single [AyahHighlightPainter] pass, stacked in
/// [AyahHighlightStyle] declaration order.
///
/// A verse never carries two word-box washes at once: if the same ayah is
/// passed as more than one of [AyahHighlightStyle.selection] /
/// [AyahHighlightStyle.playing] / [AyahHighlightStyle.subacUser] — a held ayah
/// that is also the one being recited — only the most significant one is
/// painted. A [AyahHighlightStyle.tag] strip is exempt: it sits under
/// everything and can mark many verses at once.
///
/// It draws nothing else: the Subac curtain, interlinear notes and the ayah
/// action toolbar are separate layers `AyahHighlightLayer` stacks alongside
/// this one. Meant to sit directly over the page image, inside whatever
/// pan/zoom transform the page is under, so a mark tracks a pinch or drag for
/// free.
class MushafHighlightLayer extends StatelessWidget {
  final PageLayout layout;

  /// The box the page is painted in right now — normally `constraints.biggest`
  /// from the [LayoutBuilder] wrapping the page image.
  final Size renderedSize;

  final List<AyahHighlight> highlights;

  const MushafHighlightLayer({
    super.key,
    required this.layout,
    required this.renderedSize,
    required this.highlights,
  });

  /// A single-word wash, for the word whose note is open.
  static const double _wordPadding = 6;
  static const double _wordRadius = 6;

  /// A line-strip wash — one continuous strip per Mushaf line — covering a
  /// whole verse: a tag, the held or recited ayah, a Subac turn.
  static const double _linePadding = 5;
  static const double _lineRadius = 8;

  AyahHighlightRun? _run(AyahHighlight highlight, MushafColors colors) {
    final (
      List<Rect> rects,
      double padding,
      double radius,
    ) = switch (highlight.style) {
      // A single noted word, on its own — never the rest of its ayah.
      AyahHighlightStyle.noteFocus => (
        AyahHighlightGeometry.wordRect(
          layout,
          highlight.surah,
          highlight.ayah,
          highlight.word ?? -1,
        ),
        _wordPadding,
        _wordRadius,
      ),
      // Every other mark covers the whole ayah as one continuous strip per
      // Mushaf line, not a box per word.
      _ => (
        AyahHighlightGeometry.ayahLines(
          layout,
          highlight.surah,
          highlight.ayah,
        ),
        _linePadding,
        _lineRadius,
      ),
    };
    if (rects.isEmpty) return null;
    final color = switch (highlight.style) {
      AyahHighlightStyle.tag => colors.tagHighlight,
      AyahHighlightStyle.selection => colors.ayahHighlight,
      AyahHighlightStyle.playing => colors.playingHighlight,
      AyahHighlightStyle.subacUser => colors.subacUserHighlight,
      AyahHighlightStyle.noteFocus => colors.noteHighlight,
    };
    return AyahHighlightRun(
      rects: rects,
      color: color,
      padding: padding,
      radius: radius,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (highlights.isEmpty ||
        !renderedSize.isFinite ||
        layout.width <= 0 ||
        layout.height <= 0) {
      return const SizedBox.shrink();
    }

    final colors = MushafColors.of(context);

    // One ayah gets one word-box wash — the most significant style, by
    // [AyahHighlightStyle] order — so a verse that is both held and being
    // recited shows a single mark rather than two stacked on the same words.
    // A tag is exempt: it is a quiet line strip painted under everything and
    // can mark many verses at once.
    final winner = <(int, int), AyahHighlightStyle>{};
    for (final highlight in highlights) {
      if (highlight.style == AyahHighlightStyle.tag) continue;
      final key = (highlight.surah, highlight.ayah);
      final current = winner[key];
      if (current == null || highlight.style.index > current.index) {
        winner[key] = highlight.style;
      }
    }

    final seen = <(int, int)>{};
    final effective = <AyahHighlight>[
      for (final highlight in highlights)
        if (highlight.style == AyahHighlightStyle.tag)
          highlight
        else if (winner[(highlight.surah, highlight.ayah)] == highlight.style &&
            seen.add((highlight.surah, highlight.ayah)))
          highlight,
    ]..sort((a, b) => a.style.index.compareTo(b.style.index));

    final runs = <AyahHighlightRun>[
      for (final highlight in effective) ?_run(highlight, colors),
    ];
    if (runs.isEmpty) return const SizedBox.shrink();

    return IgnorePointer(
      child: CustomPaint(
        size: renderedSize,
        painter: AyahHighlightPainter(
          runs: runs,
          pageWidth: layout.width,
          pageHeight: layout.height,
        ),
      ),
    );
  }
}
