import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import 'db/quran_reference_db.dart';
import 'fonts/font_manager.dart';
import 'layout/layout_models.dart';
import 'layout/page_layout_engine.dart';
import 'render/page_renderer.dart';

/// A laid-out page together with its rasterized PNG bytes.
class MushafPage {
  /// Geometry of the page: every glyph's pen position plus the per-word
  /// pixel bounding boxes ([PageLayout.wordBboxes]) for hit-testing.
  final PageLayout layout;

  /// The page rasterized on a transparent background, PNG-encoded.
  final Uint8List png;

  const MushafPage({required this.layout, required this.png});

  int get pageNumber => layout.pageNumber;
  int get width => layout.width.ceil();
  int get height => layout.height.ceil();
}

/// Entry point of the Mushaf rendering module: turns a page number and a
/// pixel width into laid-out glyph coordinates and, optionally, a rasterized
/// page image.
///
/// The layout is resolution-independent -- [width] is the pixel width you
/// want the page rendered at, and everything (point size, line advance, page
/// height) is derived from it. Rendering the same page at a different width
/// is a full re-layout, not a scale.
///
/// This class holds an open SQLite handle and a font cache; create one per
/// app and keep it alive, then [close] it on teardown.
class MushafRenderer {
  final QuranReferenceDb db;
  final PageLayoutEngine layoutEngine;
  final PageRenderer renderer;

  /// Number of pages in the Mushaf.
  static const int totalPages = 604;

  MushafRenderer({required this.db, required this.layoutEngine, required this.renderer});

  /// Opens the bundled read-only reference database and wires up the
  /// layout engine and renderer.
  ///
  /// The database asset cannot be opened in place (SQLite needs a real
  /// file), so it is copied once into the app support directory and reused
  /// from there on later launches.
  static Future<MushafRenderer> open({
    String dbAsset = 'packages/mushaf_render/assets/db/quran_render.sqlite',
    String fontAssetDir = 'packages/mushaf_render/assets/fonts',
  }) async {
    final supportDir = await getApplicationSupportDirectory();
    final dbFile = File(p.join(supportDir.path, p.basename(dbAsset)));

    if (!dbFile.existsSync()) {
      final bytes = await rootBundle.load(dbAsset);
      await dbFile.writeAsBytes(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        flush: true,
      );
    }

    final reference = QuranReferenceDb(sqlite3.open(dbFile.path, mode: OpenMode.readOnly));
    return MushafRenderer(
      db: reference,
      layoutEngine: PageLayoutEngine(reference),
      renderer: PageRenderer(FontManager(fontAssetDir: fontAssetDir)),
    );
  }

  /// Computes the geometry of [pageNumber] at [width] pixels without
  /// rasterizing anything. Cheap enough to call for coordinates alone
  /// (e.g. to hit-test taps against [PageLayout.wordBboxes]).
  PageLayout layoutPage(int pageNumber, double width) => layoutEngine.layout(pageNumber, width);

  /// Rasterizes an already-computed [layout] to a `dart:ui` image.
  Future<ui.Image> renderImage(PageLayout layout) => renderer.renderImage(layout);

  /// Rasterizes an already-computed [layout] to PNG bytes.
  Future<Uint8List> renderPng(PageLayout layout) => renderer.renderPng(layout);

  /// Lays out and rasterizes [pageNumber] at [width] pixels in one step.
  Future<MushafPage> generatePage(int pageNumber, int width) async {
    final layout = layoutPage(pageNumber, width.toDouble());
    return MushafPage(layout: layout, png: await renderer.renderPng(layout));
  }

  void close() => db.close();
}
