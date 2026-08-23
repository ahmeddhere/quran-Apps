import 'package:sqlite3/sqlite3.dart';

import 'models.dart';

/// Read-only queries against the bundled reference database (glyphs, words,
/// font metrics migrated from the legacy MySQL dump -- see
/// `tool/migrate.dart`). Pure Dart (no Flutter imports) so it can be used
/// from plain `dart run`/`dart test` as well as the app.
class QuranReferenceDb {
  final Database db;

  QuranReferenceDb(this.db);

  void close() => db.close();

  /// Every glyph on [pageNumber], grouped into lines in the exact
  /// `line_number ASC, position DESC` order the legacy renderer used --
  /// this order IS the intended left-to-right pen order for these glyphs
  /// (no bidi reordering; see page_layout_engine.dart).
  ///
  /// sura/ayah membership comes from `glyph_ayah`, not `word`: an ayah line
  /// is its word glyphs *plus* one decorative 'end' marker glyph (the
  /// ayah-number roundel), and only `glyph_ayah` covers both -- `word` only
  /// maps real word glyphs (it feeds word_arabic/lemma/root/stem, which the
  /// end marker has none of). `word.position` is kept separately as the
  /// word-within-ayah index (null for the end marker, which isn't a word).
  List<RawLine> getPageLines(int pageNumber) {
    final rows = db.select('''
      SELECT gpl.glyph_page_line_id, gpl.line_number, gpl.line_type, gpl.position,
             g.font_file, g.glyph_code,
             ga.sura_number, ga.ayah_number, w.position AS word_position
      FROM glyph_page_line gpl
      JOIN glyph g ON g.glyph_id = gpl.glyph_id
      LEFT JOIN glyph_ayah ga ON ga.glyph_id = gpl.glyph_id
      LEFT JOIN word w ON w.glyph_id = gpl.glyph_id
      WHERE gpl.page_number = ?
      ORDER BY gpl.line_number ASC, gpl.position DESC
    ''', [pageNumber]);

    final lines = <int, List<RawGlyph>>{};
    final lineTypes = <int, String?>{};
    for (final row in rows) {
      final lineNumber = row['line_number'] as int;
      lineTypes[lineNumber] = row['line_type'] as String?;
      (lines[lineNumber] ??= []).add(RawGlyph(
        glyphPageLineId: row['glyph_page_line_id'] as int,
        lineNumber: lineNumber,
        position: row['position'] as int,
        lineType: row['line_type'] as String?,
        fontFile: row['font_file'] as String,
        glyphCode: row['glyph_code'] as int,
        suraNumber: row['sura_number'] as int?,
        ayahNumber: row['ayah_number'] as int?,
        wordPosition: row['word_position'] as int?,
      ));
    }

    final lineNumbers = lines.keys.toList()..sort();
    return [
      for (final n in lineNumbers) RawLine(lineNumber: n, lineType: lineTypes[n], glyphs: lines[n]!),
    ];
  }

  final Map<String, GlyphMetricRow?> _glyphMetricCache = {};

  GlyphMetricRow? getGlyphMetric(String fontFile, int glyphCode) {
    final key = '$fontFile#$glyphCode';
    return _glyphMetricCache.putIfAbsent(key, () {
      final rows = db.select(
        'SELECT units_per_em, x_min, y_min, x_max, y_max, advance_width '
        'FROM glyph_metrics WHERE font_file = ? AND glyph_code = ?',
        [fontFile, glyphCode],
      );
      if (rows.isEmpty) return null;
      final row = rows.first;
      return GlyphMetricRow(
        unitsPerEm: row['units_per_em'] as int,
        xMin: row['x_min'] as int,
        yMin: row['y_min'] as int,
        xMax: row['x_max'] as int,
        yMax: row['y_max'] as int,
        advanceWidth: row['advance_width'] as int,
      );
    });
  }

  final Map<String, FontMetricRow> _fontMetricCache = {};

  FontMetricRow getFontMetric(String fontFile) {
    return _fontMetricCache.putIfAbsent(fontFile, () {
      final rows = db.select(
        'SELECT units_per_em, ascent, descent FROM font_metrics WHERE font_file = ?',
        [fontFile],
      );
      if (rows.isEmpty) {
        throw StateError('No font_metrics row for $fontFile');
      }
      final row = rows.first;
      return FontMetricRow(
        unitsPerEm: row['units_per_em'] as int,
        ascent: row['ascent'] as int,
        descent: row['descent'] as int,
      );
    });
  }

  final Map<String, int> _ornamentCache = {};

  /// Glyph code for an ornament of the given [typeName] (e.g. 'header-box'),
  /// drawn using the *current line's* font -- see get_ornament_glyph in the
  /// legacy DB.pm and the font-resolution note in page_layout_engine.dart.
  int getOrnamentGlyphCode(String typeName) {
    return _ornamentCache.putIfAbsent(typeName, () {
      final rows = db.select('''
        SELECT g.glyph_code
        FROM glyph g, glyph_type gt, glyph_type gtp
        WHERE g.glyph_type_id = gt.glyph_type_id
          AND gt.parent_id = gtp.glyph_type_id
          AND gtp.name = 'ornament'
          AND gt.name = ?
      ''', [typeName]);
      if (rows.isEmpty) {
        throw StateError('No ornament glyph of type $typeName');
      }
      return rows.first['glyph_code'] as int;
    });
  }
}
