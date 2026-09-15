import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/mushaf_colors.dart';
import '../../../quran/domain/page_layout.dart';
import '../../domain/word_note.dart';

/// Paints a reader's interlinear word notes over a Mushaf page — the digital
/// version of a pencilled reminder between two lines of script.
///
/// Sits inside `AyahHighlightLayer`'s [Stack], in the very same pixel space
/// its highlight washes and action toolbar are placed in: coordinates come
/// from the page's own layout ([PageLayout.wordBboxes]) scaled to the size the
/// page is currently rendered at, so a note tracks a pinch or a drag for free
/// and — crucially — nothing here ever changes where a glyph of the Quran
/// sits. A page with no notes is not touched at all.
///
/// Each note renders as a single short line in the gap *above* the line its
/// word is on, centred over that word — no pointer or connector beneath it.
class WordNotesLayer extends StatelessWidget {
  final List<WordNote> notes;

  /// The page's own layout — where every word's pixel box comes from.
  final PageLayout layout;

  /// The size the page (and this overlay) is currently laid out at.
  final Size renderedSize;

  const WordNotesLayer({
    super.key,
    required this.notes,
    required this.layout,
    required this.renderedSize,
  });

  @override
  Widget build(BuildContext context) {
    if (notes.isEmpty ||
        layout.width <= 0 ||
        layout.height <= 0 ||
        !renderedSize.isFinite ||
        renderedSize.shortestSide <= 0) {
      return const SizedBox.shrink();
    }

    final scaleX = renderedSize.width / layout.width;
    final scaleY = renderedSize.height / layout.height;
    // The page keeps its aspect ratio, but against the book's *shared*
    // narrowest ratio — so a page with a slightly taller native ratio is drawn
    // with scaleY > scaleX. A wash rides that out (it just follows glyph
    // boxes); a line of text has one size and would balloon on those pages if
    // sized off scaleY. Size it off the smaller axis instead: identical weight
    // on every device and page, and it never outgrows the interline gap.
    final textScale = math.min(scaleX, scaleY);
    final noteInk = MushafColors.of(context).noteInk;

    // Every line that carries text, as a sorted list of line numbers, plus the
    // vertical band each one spans — so a note can find the gap between its
    // own line and the one above it.
    final lineBounds = _lineBounds();
    final lineNumbers = lineBounds.keys.toList()..sort();

    final placed = <_PlacedNote>[];
    for (final note in notes) {
      final box = _boxFor(note);
      if (box == null) continue;
      final anchorLine = box.lineNumber;
      final band = lineBounds[anchorLine];
      if (band == null) continue;

      // The line directly above this one on the page, if any.
      double gapTopPx = 0;
      for (final ln in lineNumbers) {
        if (ln >= anchorLine) break;
        gapTopPx = lineBounds[ln]!.$2 * scaleY;
      }
      final wordTopPx = band.$1 * scaleY;
      // Uniform-scaled line height — drives the note's text size only, so it
      // stays even across pages and devices (see [textScale]).
      final lineExtentPx = (band.$2 - band.$1) * textScale;
      final centerXPx = ((box.minX + box.maxX) / 2) * scaleX;

      placed.add(
        _PlacedNote(
          text: note.text,
          anchorLine: anchorLine,
          centerXPx: centerXPx,
          gapTopPx: gapTopPx,
          wordTopPx: wordTopPx,
          fontSize: (lineExtentPx * 0.6).clamp(8.0, 15.0),
        ),
      );
    }

    if (placed.isEmpty) return const SizedBox.shrink();

    // Keep notes on the same line from sitting on top of one another (Step 5):
    // cap each note's width at the distance to its nearer neighbour's word.
    _spreadNeighbours(placed);

    return IgnorePointer(
      child: Stack(
        clipBehavior: Clip.none,
        children: [for (final p in placed) _noteWidget(p, noteInk)],
      ),
    );
  }

  /// One note's text, positioned in the gap just above its word.
  Widget _noteWidget(_PlacedNote p, Color ink) {
    final textHeight = p.fontSize * 1.3;

    // The text sits just above the word, and is not allowed to climb into the
    // line above.
    var textTop = p.wordTopPx - 2 - textHeight;
    if (textTop < p.gapTopPx) textTop = p.gapTopPx;

    final maxWidth = p.maxWidthPx ?? (renderedSize.width * 0.6);
    final left = (p.centerXPx - maxWidth / 2)
        .clamp(0.0, math.max(0.0, renderedSize.width - maxWidth))
        .toDouble();

    return Positioned(
      left: left,
      top: textTop,
      width: maxWidth,
      child: Text(
        p.text,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: p.fontSize,
          height: 1.1,
          color: ink,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  /// One entry per line that carries text: its (minY, maxY) in layout pixels.
  Map<int, (double, double)> _lineBounds() {
    final bounds = <int, (double, double)>{};
    for (final box in layout.wordBboxes) {
      final existing = bounds[box.lineNumber];
      if (existing == null) {
        bounds[box.lineNumber] = (box.minY.toDouble(), box.maxY.toDouble());
      } else {
        bounds[box.lineNumber] = (
          math.min(existing.$1, box.minY.toDouble()),
          math.max(existing.$2, box.maxY.toDouble()),
        );
      }
    }
    return bounds;
  }

  WordBbox? _boxFor(WordNote note) {
    for (final box in layout.wordBboxes) {
      if (box.suraNumber == note.surahNumber &&
          box.ayahNumber == note.ayahNumber &&
          box.wordPosition == note.wordIndex) {
        return box;
      }
    }
    return null;
  }

  /// Caps the width of notes that share a line so two adjacent ones ellipsize
  /// rather than overlap. Secondary polish — the common case is one note in a
  /// gap, which this leaves alone.
  void _spreadNeighbours(List<_PlacedNote> placed) {
    final byLine = <int, List<_PlacedNote>>{};
    for (final p in placed) {
      (byLine[p.anchorLine] ??= []).add(p);
    }
    for (final line in byLine.values) {
      if (line.length < 2) continue;
      line.sort((a, b) => a.centerXPx.compareTo(b.centerXPx));
      for (var i = 0; i < line.length; i++) {
        double? gapToNeighbour;
        if (i > 0) {
          gapToNeighbour = (line[i].centerXPx - line[i - 1].centerXPx).abs();
        }
        if (i < line.length - 1) {
          final right = (line[i + 1].centerXPx - line[i].centerXPx).abs();
          gapToNeighbour = gapToNeighbour == null
              ? right
              : math.min(gapToNeighbour, right);
        }
        if (gapToNeighbour != null) {
          line[i].maxWidthPx = math.max(24.0, gapToNeighbour - 6);
        }
      }
    }
  }
}

class _PlacedNote {
  final String text;
  final int anchorLine;
  final double centerXPx;
  final double gapTopPx;
  final double wordTopPx;
  final double fontSize;
  double? maxWidthPx;

  _PlacedNote({
    required this.text,
    required this.anchorLine,
    required this.centerXPx,
    required this.gapTopPx,
    required this.wordTopPx,
    required this.fontSize,
  });
}
