// PageRenderWorker is what moved a Mushaf page's layout off the UI isolate
// (see QuranPageImage's doc and MushafPageStore._render). This exercises the
// real thing: a real background isolate, opening the real render database
// through it, not a fake.
//
// MushafPageStore itself still can't be opened end-to-end here -- it needs
// an app support directory, a platform channel `flutter test` has no answer
// for (see mushaf_word_boxes_test.dart) -- but PageRenderWorker takes its
// database path as a plain argument, so it sidesteps that and can be driven
// directly.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf_render/mushaf_render.dart';
import 'package:quran_app/features/quran/data/page_render_worker.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final dbPath = File('mushaf_render/assets/db/quran_render.sqlite').absolute.path;

  late PageRenderWorker worker;

  setUpAll(() async {
    worker = await PageRenderWorker.spawn(dbPath: dbPath);
  });

  tearDownAll(() => worker.dispose());

  PageLayoutEngine referenceEngine() {
    final db = QuranReferenceDb(sqlite.sqlite3.open(dbPath, mode: sqlite.OpenMode.readOnly));
    addTearDown(db.close);
    return PageLayoutEngine(db);
  }

  test('lays a page out identically to the layout engine run locally', () async {
    const width = 768.0;
    final expected = referenceEngine().layout(1, width);

    final layout = await worker.layout(1, width);

    expect(layout.pageNumber, expected.pageNumber);
    expect(layout.width, expected.width);
    expect(layout.height, expected.height);
    expect(layout.ptsize, expected.ptsize);
    expect(layout.glyphs.length, expected.glyphs.length);
    for (var i = 0; i < layout.glyphs.length; i++) {
      expect(layout.glyphs[i].penX, expected.glyphs[i].penX, reason: 'glyph $i');
      expect(layout.glyphs[i].penY, expected.glyphs[i].penY, reason: 'glyph $i');
      expect(layout.glyphs[i].glyphCode, expected.glyphs[i].glyphCode, reason: 'glyph $i');
      expect(layout.glyphs[i].fontFile, expected.glyphs[i].fontFile, reason: 'glyph $i');
    }
    expect(layout.wordBboxes.length, expected.wordBboxes.length);
  });

  test('two pages requested at once do not cross-talk', () async {
    // A regression check on the request/response matching in PageRenderWorker
    // itself: every reply carries the id of the request it answers, so two
    // layouts in flight together must still resolve to the right page each.
    final results = await Future.wait([
      worker.layout(1, 768),
      worker.layout(604, 768),
    ]);

    expect(results[0].pageNumber, 1);
    expect(results[1].pageNumber, 604);
  });

  test('a page carrying a Surah header still lays out correctly', () async {
    const width = 1080.0;
    final expected = referenceEngine().layout(604, width);

    final layout = await worker.layout(604, width);

    expect(layout.height, expected.height);
    expect(layout.glyphs.length, expected.glyphs.length);
  });
}
