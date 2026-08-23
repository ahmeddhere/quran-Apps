import '../db/models.dart';

/// Mutable measurement box mirroring the fields Page.pm's `_get_box` /
/// `_get_max_box` carry through the layout (`space` is dropped -- it's
/// computed but never actually read anywhere in the legacy algorithm).
class GlyphBox {
  double coordX;
  double coordY;
  double minX;
  double maxX;
  double minY;
  double maxY;
  double charUp;
  double charDown;
  double width;
  double height;

  GlyphBox({
    required this.coordX,
    required this.coordY,
    required this.minX,
    required this.maxX,
    required this.minY,
    required this.maxY,
    required this.charUp,
    required this.charDown,
    required this.width,
    required this.height,
  });

  GlyphBox copy() => GlyphBox(
        coordX: coordX,
        coordY: coordY,
        minX: minX,
        maxX: maxX,
        minY: minY,
        maxY: maxY,
        charUp: charUp,
        charDown: charDown,
        width: width,
        height: height,
      );
}

/// Port of `_get_max_box`: min_x/min_y/char_down/coord_x/coord_y take the
/// lesser value, max_x/max_y/char_up/width/height take the greater.
GlyphBox mergeMaxBox(GlyphBox a, GlyphBox b) {
  double lesser(double x, double y) => x <= y ? x : y;
  double greater(double x, double y) => x >= y ? x : y;
  return GlyphBox(
    coordX: lesser(a.coordX, b.coordX),
    coordY: lesser(a.coordY, b.coordY),
    minX: lesser(a.minX, b.minX),
    minY: lesser(a.minY, b.minY),
    charDown: lesser(a.charDown, b.charDown),
    maxX: greater(a.maxX, b.maxX),
    maxY: greater(a.maxY, b.maxY),
    charUp: greater(a.charUp, b.charUp),
    width: greater(a.width, b.width),
    height: greater(a.height, b.height),
  );
}

/// One glyph placed at an absolute pixel pen position (baseline), ready to
/// paint. [glyphPageLineId] is null for synthetic glyphs (the sura header-box
/// ornament) that have no backing `glyph_page_line` row.
class PositionedGlyph {
  final int? glyphPageLineId;
  final String fontFile;
  final int glyphCode;
  final double penX;
  final double penY;
  final double ptsize;
  final int lineNumber;
  final String? lineType;

  const PositionedGlyph({
    required this.glyphPageLineId,
    required this.fontFile,
    required this.glyphCode,
    required this.penX,
    required this.penY,
    required this.ptsize,
    required this.lineNumber,
    required this.lineType,
  });
}

class PageLayout {
  final int pageNumber;
  final double width;
  final double height;
  final double ptsize;
  final List<PositionedGlyph> glyphs;
  final List<WordBbox> wordBboxes;

  const PageLayout({
    required this.pageNumber,
    required this.width,
    required this.height,
    required this.ptsize,
    required this.glyphs,
    required this.wordBboxes,
  });
}
