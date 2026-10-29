import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'mushaf_width.dart';

/// One page, decoded, ready to paint: its fifteen line images and the grid they
/// go on.
///
/// Nothing here is composed into a single bitmap. A page drawn that way would be
/// as tall as the screen asks (2000 px and more on a tall phone), past the 2048
/// px texture limit some GPUs enforce; fifteen images that are each only one
/// line tall never come near it, and are drawn straight to the canvas the way
/// Quran Android's `QuranLine` does.
@immutable
class LinePageRaster {
  final LinePageGrid grid;

  /// The line images by grid row (index 0 is the top row). Null for a row that
  /// has no image — never for a real line; the eight-line opening pages have
  /// blank images in their empty rows, which decode to nothing visible.
  final List<ui.Image?> lines;

  const LinePageRaster({required this.grid, required this.lines});

  /// Pixel size of the page, in the pixels of the set — the space the word boxes
  /// are measured in.
  double get width => grid.width.toDouble();
  double get height => grid.height.toDouble();

  /// Draws the page into [dst], scaled uniformly from the set's pixels.
  ///
  /// [dst] must already be the page's own shape (see `fitPageRect`); the lines
  /// are not stretched to it.
  void paint(ui.Canvas canvas, ui.Rect dst, ui.Paint paint) {
    final scale = dst.width / width;
    for (var slot = 0; slot < lines.length; slot++) {
      final image = lines[slot];
      if (image == null) continue;
      final top = dst.top + grid.slotTop(slot) * scale;
      canvas.drawImageRect(
        image,
        ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        ui.Rect.fromLTWH(
          dst.left,
          top,
          dst.width,
          image.height * (dst.width / image.width),
        ),
        paint,
      );
    }
  }
}
