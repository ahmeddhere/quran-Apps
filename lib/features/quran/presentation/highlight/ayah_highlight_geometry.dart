import 'dart:math' as math;
import 'dart:ui' show Rect;

import '../../domain/page_layout.dart';

/// Turns "which ayah" into "which rectangles on the page", in the page's own
/// layout-pixel space — the shared geometry behind every highlight wash and
/// the Subac curtain.
///
/// The boxes come from the very layout the page image was rendered from — the
/// `quran-image` server returns a pixel box per word alongside each page — so a
/// mark measured here cannot drift out of step with what is on screen.
abstract final class AyahHighlightGeometry {
  const AyahHighlightGeometry._();

  /// Every word box on [layout] belonging to [surah]/[ayah].
  static List<WordBbox> wordBoxes(PageLayout layout, int surah, int ayah) => [
    for (final box in layout.wordBboxes)
      if (box.suraNumber == surah && box.ayahNumber == ayah) box,
  ];

  /// Groups [boxes] into lines by vertical overlap — words on the same Mushaf
  /// line always overlap in Y, words on different lines never do — then reduces
  /// each line to the rect spanning its first word's left edge to its last
  /// word's right edge. Used for marks that should read as one continuous strip
  /// under a line (a tag) rather than a row of separate word boxes.
  static List<Rect> lines(List<WordBbox> boxes) {
    if (boxes.isEmpty) return const [];
    final sorted = [...boxes]..sort((a, b) => a.minY.compareTo(b.minY));
    final grouped = <List<WordBbox>>[];
    for (final box in sorted) {
      final currentLine = grouped.isEmpty ? null : grouped.last;
      final sharesLine =
          currentLine != null &&
          box.minY < currentLine.map((b) => b.maxY).reduce(math.max) &&
          box.maxY > currentLine.map((b) => b.minY).reduce(math.min);
      if (sharesLine) {
        currentLine.add(box);
      } else {
        grouped.add([box]);
      }
    }
    return [
      for (final line in grouped)
        Rect.fromLTRB(
          line.map((b) => b.minX).reduce(math.min).toDouble(),
          line.map((b) => b.minY).reduce(math.min).toDouble(),
          line.map((b) => b.maxX).reduce(math.max).toDouble(),
          line.map((b) => b.maxY).reduce(math.max).toDouble(),
        ),
    ];
  }

  /// [lines] of just [surah]/[ayah]'s own words on [layout] — one strip per
  /// Mushaf line the verse occupies.
  static List<Rect> ayahLines(PageLayout layout, int surah, int ayah) =>
      lines(wordBoxes(layout, surah, ayah));

  /// [surah]/[ayah]'s word boxes on [layout] as plain [Rect]s — for a wash that
  /// paints one rounded box per word.
  static List<Rect> ayahWordRects(PageLayout layout, int surah, int ayah) => [
    for (final box in wordBoxes(layout, surah, ayah))
      Rect.fromLTRB(
        box.minX.toDouble(),
        box.minY.toDouble(),
        box.maxX.toDouble(),
        box.maxY.toDouble(),
      ),
  ];
}
