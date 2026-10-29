import 'dart:io';

import 'package:sqflite/sqflite.dart';

import '../domain/page_layout.dart';
import 'mushaf_width.dart';

/// Where every word of every page is, for one set — Quran Android's
/// `AyahInfoDatabaseHandler`, for the line-by-line Mushaf.
///
/// One SQLite file per width (`lineinfo_<W>.db`):
///
/// ```
/// glyphs(glyph_id, page_number, line_number, sura_number, ayah_number,
///        position, min_x, max_x, min_y, max_y, word_position)
/// line_slots(page_number, line_number, slot)
/// ```
///
/// Unlike a whole-page set, `min_y`/`max_y` are measured **from the top of the
/// glyph's own line image**, because a page has no height of its own: the
/// screen decides how far apart the lines go. `min_x`/`max_x` are pixels of the
/// line image, which is as wide as the page. `line_slots` says which of the
/// fifteen grid rows a line is drawn in — the line's number minus one on a full
/// page, and the middle rows on the eight-line opening pages.
///
/// A box's place on the page is then the top of its row on the [LinePageGrid]
/// plus its own `y`, which is why a highlight lands on the script on a tall
/// phone and a short tablet alike.
///
/// `position` counts **every** glyph of an ayah in recitation order — pause
/// marks included, the ayah-number roundel last. `word_position` is what the
/// word-level features (word notes, the selection toolbar, Hifz marks) are
/// addressed by: 0 for the roundel and the glyphs that are not words, 1… for
/// the words.
class LineInfoDatabase {
  final Database _db;
  final LinePageGrid grid;
  final Map<(int, int), int> _slots;

  LineInfoDatabase._(this._db, this.grid, this._slots);

  /// Opens [file] for reading, for pages drawn on [grid].
  static Future<LineInfoDatabase> open(
    File file, {
    required LinePageGrid grid,
  }) async {
    final db = await openDatabase(
      file.path,
      readOnly: true,
      singleInstance: false,
    );
    // Not a SQLite file at all fails here, after the handle is open: close it
    // before leaving, or the file cannot be deleted and fetched again.
    try {
      final slots = <(int, int), int>{};
      for (final r in await db.rawQuery(
        'SELECT page_number, line_number, slot FROM line_slots',
      )) {
        slots[(r['page_number']! as int, r['line_number']! as int)] =
            r['slot']! as int;
      }
      if (slots.isEmpty) {
        throw StateError('${file.path} has no line_slots');
      }
      return LineInfoDatabase._(db, grid, slots);
    } on Object {
      await db.close();
      rethrow;
    }
  }

  /// The grid row of line [line] of [page] (0 … 14).
  int slotOf(int page, int line) =>
      _slots[(page, line)] ?? (line - 1).clamp(0, MushafWidth.linesPerPage - 1);

  /// [page]'s word boxes, in reading order, in the pixels of [grid]'s page.
  ///
  /// Carries no ink extent: Quran Android draws a page's running header and
  /// folio at fixed places at the top and bottom of the page, not against the
  /// script, and so does this app (see `QuranPageMetadata`, which centres a
  /// label in its band when a layout has none).
  Future<PageLayout> layoutFor(int page) async {
    final rows = await _db.rawQuery(
      'SELECT line_number, sura_number, ayah_number, '
      'min_x, max_x, min_y, max_y, word_position '
      'FROM glyphs WHERE page_number = ? '
      'ORDER BY line_number, max_x DESC, position',
      [page],
    );
    return PageLayout(
      pageNumber: page,
      width: grid.width.toDouble(),
      height: grid.height.toDouble(),
      wordBboxes: [for (final r in rows) _box(page, r)],
    );
  }

  WordBbox _box(int page, Map<String, Object?> r) {
    final line = r['line_number']! as int;
    final top = grid.slotTop(slotOf(page, line));
    return WordBbox(
      lineNumber: line,
      suraNumber: r['sura_number']! as int,
      ayahNumber: r['ayah_number']! as int,
      wordPosition: r['word_position']! as int,
      minX: r['min_x']! as int,
      maxX: r['max_x']! as int,
      minY: top + (r['min_y']! as int),
      maxY: top + (r['max_y']! as int),
    );
  }

  /// How many glyph rows the database holds — a whole set has Quran Android's
  /// 88,246.
  Future<int> glyphCount() async =>
      Sqflite.firstIntValue(
        await _db.rawQuery('SELECT COUNT(*) FROM glyphs'),
      ) ??
      0;

  Future<void> close() => _db.close();
}
