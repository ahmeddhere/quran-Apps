import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:mushaf_render/mushaf_render.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../../core/constants/mushaf.dart';
import 'page_render_worker.dart';

/// One Mushaf page as the app draws it: the rasterized glyphs, and the
/// geometry they were rasterized from.
///
/// The two always belong together. [layout] is what turns a touch into an
/// ayah — its `wordBboxes` are pixel boxes *within this exact image*, at this
/// exact width — so a highlight drawn from one page's layout over another
/// page's render, or over the same page rendered at a different width, would
/// sit in the wrong place. Keeping them in one value makes that impossible to
/// get wrong.
@immutable
class RenderedMushafPage {
  final ui.Image image;
  final PageLayout layout;

  const RenderedMushafPage({required this.image, required this.layout});

  int get pageNumber => layout.pageNumber;

  /// Width ÷ height of this page. Varies from page to page: the layout engine
  /// grows a page's canvas to fit whatever its content needs, so a page
  /// carrying three Surah headers is a good deal taller than one of solid
  /// text. See [MushafPageStore.aspectRatioOf].
  double get aspectRatio => layout.width / layout.height;
}

/// Renders Mushaf pages on demand and keeps what it renders.
///
/// Nothing about a page is shipped as an image: `mushaf_render` lays the
/// glyphs out and rasterizes them at the resolution this device actually
/// draws at, and the result is cached — in memory for the pages being read,
/// and as PNG on disk so a page already seen is never laid out twice.
///
/// One instance per app, created by `AppDependencies.bootstrap`. It holds an
/// open SQLite handle and a font cache, so it is not something to build per
/// screen.
///
/// Notifies its listeners once — when the page-shape index lands on a first
/// launch — so a reader laying pages out at the fallback shape can lay them
/// out again at their real one. Every later launch reads the index off disk
/// before this store is handed out, and no notification is ever sent.
class MushafPageStore extends ChangeNotifier {
  /// Directory under the app support dir holding everything this store
  /// generates — the PNG cache and the page-shape index.
  static const String cacheDirName = 'mushaf_pages';

  /// Filename `MushafRenderer.open` copies its bundled database out to.
  /// Restated here because the renderer does not vend the path, and the
  /// page-shape pass and [PageRenderWorker] both need to open the same file
  /// from their own background isolates.
  static const String _renderDbFileName = 'quran_render.sqlite';

  /// Bounds on the width a page is rendered at.
  ///
  /// The floor keeps the script legible on a small or low-density screen (the
  /// layout engine derives its point size from the width, so a narrow render
  /// is a small one). The ceiling is where a page stops repaying its cost: a
  /// 1440px page is already ~16MB of bitmap, and the reader can only magnify
  /// it three window-widths — see `MushafPageSurface`.
  static const int minRenderWidth = 768;
  static const int maxRenderWidth = 1440;

  /// Render widths are rounded up to a multiple of this.
  ///
  /// Layout is resolution-*dependent*, not resolution-independent: a new width
  /// is a full re-layout and a fresh 604-page cache, not a scale. So the width
  /// is quantized rather than taken raw, and every device whose screen falls in
  /// the same band shares one set of renders instead of each generating its
  /// own.
  static const int renderWidthStep = 64;

  /// Rendered pages held in memory, least-recently-used first.
  ///
  /// Small on purpose: at [maxRenderWidth] a page is around 16MB of RGBA, and
  /// the reader only ever has the current leaf and its neighbours mounted (a
  /// few more in Auto Scroll's list). Evicted images are dropped rather than
  /// disposed — a page can still be on screen when it falls out of this map,
  /// and `dart:ui` frees the buffer once nothing references it.
  static const int _memoryCacheSize = 8;

  /// Page layouts held in memory. Cheaper than the images by orders of
  /// magnitude, so more are kept: this is what a long press hit-tests
  /// against, and re-laying a page out to answer one costs milliseconds on
  /// the gesture's own thread.
  static const int _layoutCacheSize = 32;

  final MushafRenderer? _renderer;

  /// Lays pages out on its own background isolate — see [PageRenderWorker].
  /// Null exactly when [_renderer] is, i.e. when this store has no renderer
  /// behind it — see [MushafPageStore.unavailable].
  final PageRenderWorker? _worker;

  /// Where the PNG cache for [renderWidth] lives. Null when this store has no
  /// renderer behind it — see [MushafPageStore.unavailable].
  final Directory? _pageCacheDir;

  /// Physical pixel width every page is laid out and rasterized at.
  final int renderWidth;

  /// Width ÷ height of each page at [renderWidth], indexed by page number - 1.
  ///
  /// Empty until the index has been built. Page shape has to be known for
  /// pages that have not been drawn yet — the reader sizes the box a page will
  /// occupy before asking for it, and Auto Scroll's list needs the shape of
  /// the tallest page in the Mushaf to give every leaf one extent — so it is
  /// computed once for all 604 pages and kept on disk.
  Float64List _aspectRatios;

  /// [narrowestAspectRatio], worked out once per index rather than per call:
  /// Auto Scroll asks for it on every layout of its list.
  double? _narrowest;

  /// True once the index is known — either read from disk or built here.
  bool get hasPageShapeIndex => _aspectRatios.isNotEmpty;

  final Map<int, RenderedMushafPage> _memory = <int, RenderedMushafPage>{};
  final Map<int, PageLayout> _layouts = <int, PageLayout>{};
  final Map<int, Future<RenderedMushafPage>> _inFlight =
      <int, Future<RenderedMushafPage>>{};

  MushafPageStore._({
    required this._renderer,
    required this._worker,
    required this._pageCacheDir,
    required this.renderWidth,
    required this._aspectRatios,
  });

  /// A store that renders nothing.
  ///
  /// Every page reports the renderer's own natural shape and every request for
  /// one fails, which is what a page widget already degrades to when a render
  /// fails for any other reason: the reader still lays out, and says the page
  /// is unavailable rather than taking the app down with it.
  ///
  /// Generative rather than a factory so a test can `extends MushafPageStore`
  /// on top of it and stand in for a real renderer by overriding
  /// [renderedOrNull] and [render] — the two seams a page widget goes through.
  MushafPageStore.unavailable()
    : _renderer = null,
      _worker = null,
      _pageCacheDir = null,
      renderWidth = minRenderWidth,
      _aspectRatios = Float64List(0);

  /// Opens the renderer, spawns its render worker, and picks up the
  /// page-shape index if there is one.
  ///
  /// Startup waits for the renderer — `mushaf_render` copies its reference
  /// database out of the bundle the first time — and for the worker isolate
  /// to open its own handle onto that same (by now guaranteed to exist)
  /// database file, and for a *read* of the page-shape index, which is under
  /// 5KB. It does not wait for the index to be *built*: that is all 604
  /// pages laid out, seconds of arithmetic, and holding the first frame
  /// behind it would trade a one-off reflow for a one-off blank screen. The
  /// build runs on its own background isolate and this store notifies when
  /// it lands; until then every page reports [Mushaf.naturalPageAspectRatio].
  static Future<MushafPageStore> open() async {
    final renderer = await MushafRenderer.open();
    final supportDir = await getApplicationSupportDirectory();
    // The worker opens this same path from its own isolate — safe only once
    // `MushafRenderer.open` above has finished copying the bundled asset
    // there, which is why this is computed after awaiting it rather than
    // spawned concurrently with it.
    final renderDbPath = p.join(supportDir.path, _renderDbFileName);
    final cacheRoot = Directory(p.join(supportDir.path, cacheDirName));
    await cacheRoot.create(recursive: true);

    final width = renderWidthForDisplay();
    final pageCacheDir = Directory(p.join(cacheRoot.path, 'w$width'));
    await pageCacheDir.create(recursive: true);

    final indexFile = File(p.join(cacheRoot.path, 'aspects_$width.bin'));
    final worker = await PageRenderWorker.spawn(dbPath: renderDbPath);
    final store = MushafPageStore._(
      renderer: renderer,
      worker: worker,
      pageCacheDir: pageCacheDir,
      renderWidth: width,
      aspectRatios: await _readAspectIndex(indexFile),
    );

    if (!store.hasPageShapeIndex) {
      unawaited(
        store._buildAspectIndex(indexFile: indexFile, renderDbPath: renderDbPath),
      );
    }

    // Anything generated for a width this device no longer renders at is dead
    // weight — a 604-page PNG cache is not small — and nothing will ever come
    // looking for it again.
    unawaited(_pruneStaleCaches(cacheRoot, width));

    return store;
  }

  /// The width pages are rendered at on this device.
  ///
  /// Taken from the *display*, not from the window: it has to be one number
  /// for the whole session, since changing it throws away every page already
  /// rendered. The display's longest side is the one measurement a rotation
  /// cannot change and a resized desktop window cannot either, and it is an
  /// upper bound on how wide a page will ever be drawn — so a page is never
  /// magnified past the detail it holds.
  @visibleForTesting
  static int renderWidthForDisplay() {
    final display = ui.PlatformDispatcher.instance.implicitView?.display;
    final longest = display == null
        ? maxRenderWidth.toDouble()
        : display.size.longestSide;
    if (!longest.isFinite || longest <= 0) return maxRenderWidth;
    final stepped = (longest / renderWidthStep).ceil() * renderWidthStep;
    return stepped.clamp(minRenderWidth, maxRenderWidth);
  }

  // ---- page shape ---------------------------------------------------------

  /// Width ÷ height of [pageNumber] as it will be rendered.
  ///
  /// Falls back to [Mushaf.naturalPageAspectRatio] for a page the index does
  /// not cover, so a reader still gets a page-shaped box rather than nothing.
  double aspectRatioOf(int pageNumber) {
    final page = Mushaf.clampPage(pageNumber);
    final laidOut = _layouts[page];
    if (laidOut != null) return laidOut.width / laidOut.height;
    final index = page - Mushaf.firstPage;
    if (index < 0 || index >= _aspectRatios.length) {
      return Mushaf.naturalPageAspectRatio;
    }
    return _aspectRatios[index];
  }

  /// The shape of the tallest page in the Mushaf — the smallest width ÷ height
  /// of the 604.
  ///
  /// Auto Scroll's list gives every leaf one extent, so that extent has to be
  /// the one that fits them all; a shorter page is centred in it, exactly as
  /// the paginated view centres a page in a window taller than it.
  double get narrowestAspectRatio => _narrowest ??= _aspectRatios.isEmpty
      ? Mushaf.naturalPageAspectRatio
      : _aspectRatios.reduce((a, b) => a < b ? a : b);

  // ---- geometry -----------------------------------------------------------

  /// [pageNumber]'s geometry at [renderWidth], laid out now if it has not been
  /// already. Null when there is no renderer behind this store.
  ///
  /// Synchronous, and a few milliseconds cold — call it when the answer is
  /// needed rather than ahead of time. A page that has been drawn has its
  /// layout here already, since drawing it is what produced it.
  PageLayout? layoutOf(int pageNumber) {
    final renderer = _renderer;
    if (renderer == null) return null;
    final page = Mushaf.clampPage(pageNumber);
    final cached = _layouts.remove(page);
    if (cached != null) return _layouts[page] = cached;
    final layout = renderer.layoutPage(page, renderWidth.toDouble());
    _layouts[page] = layout;
    _evictOldest(_layouts, _layoutCacheSize);
    return layout;
  }

  // ---- rendering ----------------------------------------------------------

  /// [pageNumber] if it is already in memory, without rendering anything.
  ///
  /// This is what lets a page the reader swipes back to appear on the very
  /// frame it is asked for, rather than blanking while a `Future` that was
  /// always going to complete immediately resolves.
  RenderedMushafPage? renderedOrNull(int pageNumber) {
    final page = Mushaf.clampPage(pageNumber);
    final cached = _memory.remove(page);
    if (cached == null) return null;
    return _memory[page] = cached;
  }

  /// [pageNumber], from memory, from the disk cache, or freshly rendered.
  ///
  /// Concurrent calls for the same page share one render: the reader can ask
  /// for a page it is already waiting on — a rebuild mid-swipe does exactly
  /// that — and laying the same page out twice at once would be pure waste.
  Future<RenderedMushafPage> render(int pageNumber) {
    final page = Mushaf.clampPage(pageNumber);
    final ready = renderedOrNull(page);
    if (ready != null) return SynchronousFuture(ready);
    // The callback has a block body on purpose: `Map.remove` hands back the
    // entry it removed, which here is this very future — and `whenComplete`
    // waits on a future its callback returns, so an expression body would
    // leave the render waiting on itself, forever.
    return _inFlight[page] ??= _render(page).whenComplete(() {
      _inFlight.remove(page);
    });
  }

  /// Lays [pageNumber] out on [_worker]'s background isolate, then
  /// rasterizes it on this one -- from the disk cache if there is a matching
  /// PNG already, or freshly through `mushaf_render`'s [PageRenderer]
  /// otherwise.
  ///
  /// The layout half is exactly the piece that used to run synchronously
  /// with no `await` ahead of it — before the widget asking for this page
  /// had painted so much as a loading badge — so it is the one moved off
  /// this isolate; see [PageRenderWorker]. Rasterizing stays here, since it
  /// needs font loading that only works with the UI isolate's full Flutter
  /// binding behind it, but its own hazard — the per-glyph paint loop
  /// running fully synchronously — is fixed at the source instead, by
  /// having that loop yield periodically (see `mushaf_render`'s
  /// `PageRenderer`), so it no longer holds the UI isolate for its whole
  /// duration in one unbroken stretch either.
  Future<RenderedMushafPage> _render(int pageNumber) async {
    final renderer = _renderer;
    final worker = _worker;
    if (renderer == null || worker == null) {
      throw StateError('The Mushaf renderer is not available');
    }

    final layout = await worker.layout(pageNumber, renderWidth.toDouble());
    _layouts[pageNumber] = layout;
    _evictOldest(_layouts, _layoutCacheSize);
    final file = _cacheFileFor(pageNumber);

    final ui.Image image;
    final cached = await _decodeCached(file, layout);
    if (cached != null) {
      image = cached;
    } else {
      image = await renderer.renderImage(layout);
      // Written after the page has been handed back, not before: the reader
      // is waiting on the image, and PNG-encoding a 1440px page is the
      // expensive half of the whole operation.
      unawaited(_writeCache(file, image));
    }

    final rendered = RenderedMushafPage(image: image, layout: layout);
    _memory[pageNumber] = rendered;
    _evictOldest(_memory, _memoryCacheSize);
    return rendered;
  }

  File? _cacheFileFor(int pageNumber) {
    final dir = _pageCacheDir;
    return dir == null ? null : File(p.join(dir.path, '$pageNumber.png'));
  }

  /// The cached PNG for a page, or null when there is none — or when the one
  /// on disk does not match [layout], which is how a cache left behind by an
  /// older build of the layout engine is discarded rather than drawn.
  Future<ui.Image?> _decodeCached(File? file, PageLayout layout) async {
    if (file == null || !file.existsSync()) return null;
    try {
      final bytes = await file.readAsBytes();
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      if (descriptor.width != layout.width.ceil() ||
          descriptor.height != layout.height.ceil()) {
        descriptor.dispose();
        unawaited(file.delete().catchError((Object _) => file));
        return null;
      }
      final codec = await descriptor.instantiateCodec();
      final frame = await codec.getNextFrame();
      codec.dispose();
      descriptor.dispose();
      return frame.image;
    } on Object catch (error) {
      debugPrint('MushafPageStore: unreadable cache ${file.path} ($error)');
      return null;
    }
  }

  Future<void> _writeCache(File? file, ui.Image image) async {
    if (file == null) return;
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return;
      await file.writeAsBytes(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        flush: true,
      );
    } on Object catch (error) {
      // A cache that cannot be written is a slower reader, not a broken one.
      debugPrint('MushafPageStore: could not cache ${file.path} ($error)');
    }
  }

  @override
  void dispose() {
    _renderer?.close();
    _worker?.dispose();
    super.dispose();
  }

  /// Drops the least-recently-used entries until [cache] is within [limit].
  ///
  /// Insertion order is the LRU order: every read re-inserts its entry at the
  /// end (see [renderedOrNull] and [layoutOf]), so the oldest key is always
  /// the first one.
  static void _evictOldest(Map<int, Object?> cache, int limit) {
    while (cache.length > limit) {
      cache.remove(cache.keys.first);
    }
  }

  // ---- the page-shape index ----------------------------------------------

  /// The index as it was left on disk, or empty when there is none to read.
  static Future<Float64List> _readAspectIndex(File file) async {
    const expectedBytes = Mushaf.pageCount * 8;
    if (!file.existsSync()) return Float64List(0);
    try {
      if (await file.length() != expectedBytes) return Float64List(0);
      final bytes = await file.readAsBytes();
      return bytes.buffer.asFloat64List(bytes.offsetInBytes, Mushaf.pageCount);
    } on Object catch (error) {
      debugPrint('MushafPageStore: unreadable page-shape index ($error)');
      return Float64List(0);
    }
  }

  /// Lays every page out on a background isolate to learn its shape, adopts
  /// the result and tells listeners, then leaves it on disk for next time.
  ///
  /// A failure here is not fatal: every page keeps reporting the renderer's
  /// natural shape, which is right for a page whose content fits it and a
  /// slightly short box for one whose does not. A reader still reads.
  Future<void> _buildAspectIndex({
    required File indexFile,
    required String renderDbPath,
  }) async {
    final width = renderWidth.toDouble();
    try {
      final ratios = await Isolate.run(
        () => _layOutEveryPage(renderDbPath, width),
      );
      _aspectRatios = ratios;
      _narrowest = null;
      notifyListeners();
      await indexFile.writeAsBytes(ratios.buffer.asUint8List(), flush: true);
    } on Object catch (error) {
      debugPrint('MushafPageStore: could not build page-shape index ($error)');
    }
  }

  /// Lays out all 604 pages and reports each one's width ÷ height.
  ///
  /// Runs on a background isolate, so it opens its own handle to the reference
  /// database — a `sqlite3` connection belongs to the isolate that opened it —
  /// and touches nothing else.
  static Float64List _layOutEveryPage(String dbPath, double width) {
    final db = QuranReferenceDb(sqlite3.open(dbPath, mode: OpenMode.readOnly));
    try {
      final engine = PageLayoutEngine(db);
      final ratios = Float64List(Mushaf.pageCount);
      for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
        final layout = engine.layout(page, width);
        ratios[page - Mushaf.firstPage] = layout.width / layout.height;
      }
      return ratios;
    } finally {
      db.close();
    }
  }

  /// Deletes renders and indexes generated for any width but [width].
  static Future<void> _pruneStaleCaches(Directory cacheRoot, int width) async {
    try {
      await for (final entity in cacheRoot.list()) {
        final name = p.basename(entity.path);
        if (entity is Directory && name.startsWith('w') && name != 'w$width') {
          await entity.delete(recursive: true);
        } else if (entity is File &&
            name.startsWith('aspects_') &&
            name != 'aspects_$width.bin') {
          await entity.delete();
        }
      }
    } on Object catch (error) {
      debugPrint('MushafPageStore: could not prune stale caches ($error)');
    }
  }
}
