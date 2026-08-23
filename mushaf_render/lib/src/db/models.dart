/// One row of `glyph_page_line` joined with `glyph` (for font_file/glyph_code)
/// and `word` (for sura/ayah/word position, only present on 'ayah' lines).
class RawGlyph {
  final int glyphPageLineId;
  final int lineNumber;
  final int position;
  final String? lineType;
  final String fontFile;
  final int glyphCode;
  final int? suraNumber;
  final int? ayahNumber;
  final int? wordPosition;

  const RawGlyph({
    required this.glyphPageLineId,
    required this.lineNumber,
    required this.position,
    required this.lineType,
    required this.fontFile,
    required this.glyphCode,
    required this.suraNumber,
    required this.ayahNumber,
    required this.wordPosition,
  });
}

/// One line of a page: its glyphs, in the exact `line_number ASC, position
/// DESC` fetch order used by the legacy renderer (no bidi reordering).
class RawLine {
  final int lineNumber;
  final String? lineType;
  final List<RawGlyph> glyphs;

  const RawLine({required this.lineNumber, required this.lineType, required this.glyphs});
}

/// A single glyph's ink bounding box + advance in font design units, scaled
/// by `ptsize/unitsPerEm` (see PageLayoutEngine) to get pixels.
class GlyphMetricRow {
  final int unitsPerEm;
  final int xMin;
  final int yMin;
  final int xMax;
  final int yMax;
  final int advanceWidth;

  const GlyphMetricRow({
    required this.unitsPerEm,
    required this.xMin,
    required this.yMin,
    required this.xMax,
    required this.yMax,
    required this.advanceWidth,
  });
}

/// Whole-font vertical metrics, constant across every glyph of that font.
class FontMetricRow {
  final int unitsPerEm;
  final int ascent;
  final int descent;

  const FontMetricRow({required this.unitsPerEm, required this.ascent, required this.descent});
}

/// One rendered word's pixel bounding box for a given page + render width,
/// persisted on-device for tap hit-testing and ayah highlighting.
class WordBbox {
  final int glyphPageLineId;
  final int lineNumber;
  final int suraNumber;
  final int ayahNumber;
  final int wordPosition;
  final int minX;
  final int maxX;
  final int minY;
  final int maxY;

  const WordBbox({
    required this.glyphPageLineId,
    required this.lineNumber,
    required this.suraNumber,
    required this.ayahNumber,
    required this.wordPosition,
    required this.minX,
    required this.maxX,
    required this.minY,
    required this.maxY,
  });

  bool contains(double x, double y) => x >= minX && x <= maxX && y >= minY && y <= maxY;
}
