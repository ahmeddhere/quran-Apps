import 'dart:math' as math;
import 'dart:ui' show Rect;

import '../../domain/page_layout.dart';

/// Turns "which ayah" into "which rectangles on the page", in the page's own
/// layout-pixel space — the shared geometry behind every highlight wash and
/// the Subac curtain.
///
/// The boxes come from the same set the page image does — `ayahinfo_<W>.db`
/// holds a pixel box per word in the pixels of that width's images — so a mark
/// measured here cannot drift out of step with what is on screen.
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
  ///
  /// Each strip is clipped so it never reaches into a word of another ayah on
  /// the same line. A few ayah-end roundels in the line sets carry a box far
  /// wider than the roundel (page 3 line 2: ayah 6's roundel spans 161 px and
  /// covers ayah 7's first word), which would otherwise pull the neighbour's
  /// word into the wash.
  static List<Rect> ayahLines(PageLayout layout, int surah, int ayah) {
    final strips = lines(wordBoxes(layout, surah, ayah));
    if (strips.isEmpty) return strips;
    // Only real words of other ayahs (word position 1…): a neighbour's
    // roundel may be the very box that is too wide, and clipping against it
    // would cut this ayah's own first word instead.
    final others = [
      for (final box in layout.wordBboxes)
        if ((box.suraNumber != surah || box.ayahNumber != ayah) &&
            box.wordPosition > 0)
          box,
    ];
    return [for (final strip in strips) _clipToOwn(strip, others)];
  }

  /// Pulls [strip]'s left or right edge back to the edge of any word box in
  /// [others] that it overlaps on its own line — the side the neighbour lies
  /// on, judged by centres.
  static Rect _clipToOwn(Rect strip, List<WordBbox> others) {
    var left = strip.left;
    var right = strip.right;
    for (final box in others) {
      final minX = box.minX.toDouble();
      final maxX = box.maxX.toDouble();
      final sameLine = box.minY < strip.bottom && box.maxY > strip.top;
      if (!sameLine || minX >= right || maxX <= left) continue;
      if ((minX + maxX) / 2 < (left + right) / 2) {
        left = math.max(left, maxX);
      } else {
        right = math.min(right, minX);
      }
    }
    // A neighbour box that swallows the whole strip leaves nothing sensible to
    // clip to: keep the strip as the data gave it.
    if (right <= left) return strip;
    return Rect.fromLTRB(left, strip.top, right, strip.bottom);
  }

  /// The one word [wordPosition] of [surah]/[ayah] on [layout], as a [Rect].
  static List<Rect> wordRect(
    PageLayout layout,
    int surah,
    int ayah,
    int wordPosition,
  ) => [
    for (final box in wordBoxes(layout, surah, ayah))
      if (box.wordPosition == wordPosition)
        Rect.fromLTRB(
          box.minX.toDouble(),
          box.minY.toDouble(),
          box.maxX.toDouble(),
          box.maxY.toDouble(),
        ),
  ];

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
