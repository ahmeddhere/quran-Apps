import 'dart:typed_data';
import 'dart:ui' as ui;

import '../fonts/font_manager.dart';
import '../layout/layout_models.dart';

/// Rasterizes a [PageLayout] to a transparent-background PNG (matching the
/// legacy GD output's alpha-blended transparency, so the app UI can render
/// its own page background/paper texture underneath). Text is solid black --
/// the legacy renderer's per-glyph coloring (`_should_color`) is wired up in
/// Page.pm but its actual color-reassignment is commented out, so real
/// output there is 100% black too.
class PageRenderer {
  /// [PageLayoutEngine] measures glyphs at 96dpi (`ptsize * 96 / 72`),
  /// following the legacy GD/FreeType renderer where `ptsize` was in
  /// *points*. Skia's `fontSize` is already in pixels, so that same
  /// conversion has to be applied here -- without it every glyph paints 4/3
  /// smaller than the space the layout reserved for it, which shows up as
  /// over-wide gaps between words and lines that stop short of the
  /// justified right edge by however wide their last word happens to be.
  static const double _pointsToPixels = 96 / 72;

  /// How many glyphs [renderImage] paints between yields back to the event
  /// loop.
  ///
  /// The paint loop is otherwise fully synchronous -- no `await` anywhere
  /// inside it -- and a page can carry a couple hundred glyphs, each its own
  /// [ui.ParagraphBuilder] build, layout and draw. Run straight through on
  /// whatever isolate calls this, that monopolizes it for however long the
  /// whole page takes; on the UI isolate that reads as a dropped frame or a
  /// reader that stops responding to a swipe mid-render. Small enough that
  /// no single burst between yields is long enough to be felt, large enough
  /// that the loop is not dominated by yield overhead.
  static const int _glyphsPerYield = 24;

  final FontManager fonts;

  PageRenderer(this.fonts);

  Future<Uint8List> renderPng(PageLayout layout) async {
    final image = await renderImage(layout);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (bytes == null) {
      throw StateError('Failed to encode page ${layout.pageNumber} to PNG');
    }
    return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
  }

  Future<ui.Image> renderImage(PageLayout layout) async {
    final fontFiles = {for (final g in layout.glyphs) g.fontFile};
    await fonts.ensureLoadedAll(fontFiles);

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);

    for (var i = 0; i < layout.glyphs.length; i++) {
      _paintGlyph(canvas, layout.glyphs[i]);
      if (i % _glyphsPerYield == _glyphsPerYield - 1) {
        // See _glyphsPerYield's doc: breaks this otherwise-unbroken
        // synchronous loop into chunks small enough that whatever isolate
        // is running it stays free to do other work between them.
        await Future<void>.delayed(Duration.zero);
      }
    }

    final picture = recorder.endRecording();
    try {
      return await picture.toImage(layout.width.ceil(), layout.height.ceil());
    } finally {
      picture.dispose();
    }
  }

  void _paintGlyph(ui.Canvas canvas, PositionedGlyph glyph) {
    final builder = ui.ParagraphBuilder(ui.ParagraphStyle(
      fontFamily: fonts.familyName(glyph.fontFile),
      fontSize: glyph.ptsize * _pointsToPixels,
    ))
      ..pushStyle(ui.TextStyle(color: const ui.Color(0xFF000000)))
      ..addText(String.fromCharCode(glyph.glyphCode));

    final paragraph = builder.build()..layout(const ui.ParagraphConstraints(width: double.infinity));

    // penY is the glyph's baseline (matching GD::Image->stringFT's anchor);
    // Skia paints paragraphs from their top-left, so shift up by this exact
    // font+size's own alphabetic baseline offset -- using Skia's own metric
    // (not our hand-derived hhea ascent) keeps this consistent with however
    // Skia actually rasterizes this glyph.
    final top = glyph.penY - paragraph.alphabeticBaseline;
    canvas.drawParagraph(paragraph, ui.Offset(glyph.penX, top));
  }
}
