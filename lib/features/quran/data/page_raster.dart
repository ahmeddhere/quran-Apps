import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'mushaf_width.dart';

/// One Mushaf page, decoded and ready to paint, in the pixels of its set — the
/// space its word boxes are measured in. The page painter only needs this, so
/// a line-by-line page and a whole-page image draw the same way.
abstract interface class PageRaster {
  double get width;
  double get height;

  /// Whether the page carries colours of its own (the Madani print's green
  /// Surah frames and blue verse markers) that must survive the reader's
  /// ink — see [inkFilter]. A plain black-on-transparent page is tinted whole.
  bool get isColoured;

  /// Draws the page into [dst], scaled uniformly. [dst] is already the page's
  /// own shape (see `fitPageRect`).
  void paint(ui.Canvas canvas, ui.Rect dst, ui.Paint paint);
}

/// The matrix behind [inkFilter] for a coloured page, in
/// `ColorFilter.matrix` form (offsets 0–255).
///
/// **Day** (a dark ink): black is moved to the ink and every colour lifted by
/// the same amount — `out = in × (1 − ink) + ink` — so white stays white and
/// the blue and green of the print stay as printed.
///
/// **Night** (a light ink): the page's *lightness* is turned over and its hue
/// kept — `out = ink × (in − 2·L + 1)`, `L` the colour's luminance — so black
/// becomes the ink, and a pale colour becomes a dark one of the same hue. That
/// is what keeps an ayah marker readable: its pale-blue disc goes deep blue
/// behind light digits, where a lift alone left light digits on a light disc.
/// Green frames and blue rings come out as lighter tones of themselves.
List<double> inkMatrix(ui.Color ink) {
  final r = ink.r, g = ink.g, b = ink.b;
  final lightness = 0.2126 * r + 0.7152 * g + 0.0722 * b;
  if (lightness < 0.5) {
    return <double>[
      1 - r, 0, 0, 0, r * 255, //
      0, 1 - g, 0, 0, g * 255, //
      0, 0, 1 - b, 0, b * 255, //
      0, 0, 0, 1, 0, //
    ];
  }
  const lr = 2 * 0.2126, lg = 2 * 0.7152, lb = 2 * 0.0722;
  return <double>[
    r * (1 - lr), -r * lg, -r * lb, 0, r * 255, //
    -g * lr, g * (1 - lg), -g * lb, 0, g * 255, //
    -b * lr, -b * lg, b * (1 - lb), 0, b * 255, //
    0, 0, 0, 1, 0, //
  ];
}

/// How [raster] takes the reader's [ink]: a plain page is recoloured whole
/// (`srcIn`); a coloured one through [inkMatrix].
ui.ColorFilter inkFilter(PageRaster raster, ui.Color ink) {
  if (!raster.isColoured) {
    return ui.ColorFilter.mode(ink, ui.BlendMode.srcIn);
  }
  return ui.ColorFilter.matrix(inkMatrix(ink));
}

/// A page that is one image — the Madani set (Quran Android's own format):
/// ink on a transparent ground, as tall as the printed page.
@immutable
class WholePageRaster implements PageRaster {
  final ui.Image image;

  const WholePageRaster(this.image);

  @override
  double get width => image.width.toDouble();

  @override
  double get height => image.height.toDouble();

  @override
  bool get isColoured => true;

  @override
  void paint(ui.Canvas canvas, ui.Rect dst, ui.Paint paint) {
    canvas.drawImageRect(
      image,
      ui.Rect.fromLTWH(0, 0, width, height),
      dst,
      paint,
    );
  }
}

/// One page, decoded, ready to paint: its fifteen line images and the grid they
/// go on.
///
/// Nothing here is composed into a single bitmap. A page drawn that way would be
/// as tall as the screen asks (2000 px and more on a tall phone), past the 2048
/// px texture limit some GPUs enforce; fifteen images that are each only one
/// line tall never come near it, and are drawn straight to the canvas the way
/// Quran Android's `QuranLine` does.
@immutable
class LinePageRaster implements PageRaster {
  final LinePageGrid grid;

  /// The line images by grid row (index 0 is the top row). Null for a row that
  /// has no image — never for a real line; the eight-line opening pages have
  /// blank images in their empty rows, which decode to nothing visible.
  final List<ui.Image?> lines;

  const LinePageRaster({required this.grid, required this.lines});

  /// Pixel size of the page, in the pixels of the set — the space the word boxes
  /// are measured in.
  @override
  double get width => grid.width.toDouble();
  @override
  double get height => grid.height.toDouble();

  @override
  bool get isColoured => false;

  /// Draws the page into [dst], scaled uniformly from the set's pixels.
  ///
  /// [dst] must already be the page's own shape (see `fitPageRect`); the lines
  /// are not stretched to it.
  @override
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
