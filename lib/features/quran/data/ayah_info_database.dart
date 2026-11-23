import 'dart:io';

import 'package:sqflite/sqflite.dart';

import '../domain/page_layout.dart';

/// Where every word of every page is, for a whole-page set — Quran Android's
/// `AyahInfoDatabaseHandler` itself (`ayahinfo_<W>.db`, see `PageImageSet`).
///
/// The same `glyphs` table as `LineInfoDatabase`, but `min_y`/`max_y` are
/// measured from the top of the **page** image, so a box goes on the page as
/// it is — no grid, no line slots.
class AyahInfoDatabase {
  final Database _db;

  AyahInfoDatabase._(this._db);

  static Future<AyahInfoDatabase> open(File file) async {
    final db = await openDatabase(
      file.path,
      readOnly: true,
      singleInstance: false,
    );
    try {
      // A file that is not this database fails here, before it is relied on.
      await db.rawQuery('SELECT glyph_id FROM glyphs LIMIT 1');
      return AyahInfoDatabase._(db);
    } on Object {
      await db.close();
      rethrow;
    }
  }

  /// [page]'s word boxes in reading order, on a page [width] × [height]
  /// pixels of the set.
  Future<PageLayout> layoutFor(
    int page, {
    required double width,
    required double height,
  }) async {
    final rows = await _db.rawQuery(
      'SELECT line_number, sura_number, ayah_number, '
      'min_x, max_x, min_y, max_y, word_position '
      'FROM glyphs WHERE page_number = ? '
      'ORDER BY line_number, max_x DESC, position',
      [page],
    );
    return PageLayout(
      pageNumber: page,
      width: width,
      height: height,
      wordBboxes: [
        for (final r in rows)
          WordBbox(
            lineNumber: r['line_number']! as int,
            suraNumber: r['sura_number']! as int,
            ayahNumber: r['ayah_number']! as int,
            wordPosition: r['word_position']! as int,
            minX: r['min_x']! as int,
            maxX: r['max_x']! as int,
            minY: r['min_y']! as int,
            maxY: r['max_y']! as int,
          ),
      ],
    );
  }

  Future<int> glyphCount() async =>
      Sqflite.firstIntValue(
        await _db.rawQuery('SELECT COUNT(*) FROM glyphs'),
      ) ??
      0;

  Future<void> close() => _db.close();
}
