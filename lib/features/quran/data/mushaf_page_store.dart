import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/constants/mushaf.dart';
import '../../settings/domain/mushaf_page_type.dart';
import '../domain/page_layout.dart';
import 'ayah_info_database.dart';
import 'line_info_database.dart';
import 'mushaf_width.dart';
import 'page_asset_cache.dart';
import 'page_image_set.dart';
import 'page_raster.dart';
import 'quran_image_client.dart';

/// One Mushaf page as the app draws it: its decoded line images on their grid,
/// and the word geometry measured against that same grid.
///
/// The two always belong together. [layout]'s `wordBboxes` are pixel boxes
/// *within this exact page*, at [layout] width and height — so a highlight
/// drawn from one page's layout over another page's lines, or over the same
/// page on a different grid, would sit in the wrong place. Keeping them in one
/// value makes that impossible to get wrong.
@immutable
class RenderedMushafPage {
  final PageRaster raster;
  final PageLayout layout;

  const RenderedMushafPage({required this.raster, required this.layout});

  int get pageNumber => layout.pageNumber;

  /// Width ÷ height of this page, read from the layout so the page and the box
  /// drawn around it agree.
  double get aspectRatio => layout.width / layout.height;
}

/// The Mushaf pages of this device, decoded and ready to draw.
///
/// Quran Android's model: the pages are files on disk (put there by
/// `MushafDownloadController` from the zip for this device's width), and this
/// reads them — a page's fifteen line images from `lines_<W>/<page>/<n>.png`,
/// its word boxes from `lineinfo_<W>.db`. Nothing is rendered here and nothing
/// is asked of a server to draw. A line that is somehow not on disk is fetched
/// on its own from the host and written where the zip would have put it, so a
/// damaged install repairs itself one line at a time.
///
/// The lines are stacked on a [LinePageGrid] whose shape the device chose from
/// its window: the same files make a short page on a tablet and a tall one on a
/// phone, with the script the same size on both.
///
/// One instance per app, created by `AppDependencies.bootstrap`. It owns an
/// HTTP client, the on-disk set and a few decoded pages, so it is not something
/// to build per screen.
class MushafPageStore extends ChangeNotifier {
  /// Decoded pages held in memory, least-recently-used first. Sized to hold the
  /// reader's own prefetch window — the current page plus five either side,
  /// 11 in all — with headroom for Auto Scroll's few extra mounted leaves. A
  /// decoded page is ~10 MB of RGBA at the widest set; this is a bound on peak
  /// memory, not a target. Evicted images are dropped rather than disposed — a
  /// page can still be on screen when it falls out of this map, and `dart:ui`
  /// frees the buffer once nothing references it.
  static const int _memoryCacheSize = 16;

  late final QuranImageClient? _client;
  PageAssetCache? _cache;

  /// Where the on-disk set lives; null for test/unavailable stores.
  Directory? _supportDir;

  /// False for a store that borrows another's client.
  bool _ownsClient = true;

  /// The width of the set this store reads — one of [MushafWidth.buckets].
  final int renderWidth;

  /// Where a page's fifteen lines go on this device.
  final LinePageGrid grid;

  final Map<int, RenderedMushafPage> _memory = <int, RenderedMushafPage>{};
  final Map<int, Future<RenderedMushafPage>> _inFlight =
      <int, Future<RenderedMushafPage>>{};

  Future<LineInfoDatabase?>? _lineInfo;

  /// Which printed Mushaf the pages are read from — see [usePageType].
  MushafPageType _pageType = MushafPageType.classic;

  /// The Madani set's word database, opened once while it is in use.
  Future<AyahInfoDatabase?>? _ayahInfo;

  /// Width ÷ height of a Madani page, read from the set once it is chosen.
  double? _madaniAspect;

  MushafPageStore._({
    required QuranImageClient client,
    required PageAssetCache cache,
    required double pageRatio,
    Directory? supportDir,
    bool ownsClient = true,
  }) : renderWidth = cache.width,
       grid = LinePageGrid(width: cache.width, ratio: pageRatio) {
    _client = client;
    _cache = cache;
    _supportDir = supportDir;
    _ownsClient = ownsClient;
  }

  /// A store wired to an explicit client + cache, skipping the platform support
  /// directory that [open] needs. For tests that exercise the real read paths.
  @visibleForTesting
  factory MushafPageStore.test({
    required QuranImageClient client,
    required PageAssetCache cache,
    double pageRatio = MushafWidth.maxPageRatio,
    Directory? supportDir,
  }) => MushafPageStore._(
    client: client,
    cache: cache,
    pageRatio: pageRatio,
    supportDir: supportDir,
  );

  /// A store that reads nothing.
  ///
  /// Every request for a page fails, which is what a page widget already
  /// degrades to when a read fails for any other reason: the reader still lays
  /// out and says the page is unavailable rather than taking the app down.
  /// Generative rather than a factory so a test can `extends MushafPageStore`
  /// on top of it and stand in for the files by overriding [renderedOrNull] and
  /// [render].
  MushafPageStore.unavailable()
    : _client = null,
      _cache = null,
      renderWidth = MushafWidth.buckets.first,
      grid = LinePageGrid(
        width: MushafWidth.buckets.first,
        ratio: 1 / Mushaf.naturalPageAspectRatio,
      );

  /// Opens the set for this device's width under the app's support directory.
  /// No network call is made, so a device that has its set opens offline at
  /// once; whether the set is all there is `MushafDownloadController`'s
  /// question, asked before the reader is let in.
  static Future<MushafPageStore> open({
    required QuranImageClient client,
    required double pageRatio,
    int? width,
  }) async {
    final supportDir = await getApplicationSupportDirectory();
    final root = Directory(p.join(supportDir.path, 'mushaf'));
    final cache = PageAssetCache(
      root: root,
      width:
          width ?? PageAssetCache.pinnedWidth(root) ?? await _measuredWidth(),
    );
    debugPrint(
      'MushafPageStore: set ${cache.width}, page ratio '
      '${pageRatio.toStringAsFixed(3)}',
    );
    return MushafPageStore._(
      client: client,
      cache: cache,
      pageRatio: pageRatio,
      supportDir: supportDir,
    );
  }

  /// [MushafWidth.forDisplay], once the window has a size. This runs before
  /// `runApp`, when Android may not have reported the window yet; measured
  /// then, only `Display.size` is left, and on some phones that is in logical
  /// pixels, so a 1080-wide screen would choose the 483 set.
  static Future<int> _measuredWidth() async {
    for (var i = 0; i < 20; i++) {
      final view = ui.PlatformDispatcher.instance.implicitView;
      if (view == null || !view.physicalSize.isEmpty) break;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    return MushafWidth.forDisplay();
  }

  /// Whether this store has a host and a disk behind it. False for
  /// [MushafPageStore.unavailable] (tests) — the first-run download treats that
  /// as "nothing to download".
  bool get isConfigured => _client != null && _cache != null;

  /// The on-disk set; null for an unconfigured store.
  PageAssetCache? get cache => _cache;

  /// The host's client; null for an unconfigured store.
  QuranImageClient? get client => _client;

  // ---- page shape --------------------------------------------------------- #

  /// Width ÷ height of [pageNumber]. Every page on a device is the same shape
  /// (the grid's), so this does not depend on what has been read.
  double aspectRatioOf(int pageNumber) =>
      _pageType == MushafPageType.madani && _madaniAspect != null
      ? _madaniAspect!
      : grid.width / grid.height;

  // ---- page type ---------------------------------------------------------- #

  /// The printed Mushaf the pages are read from now.
  MushafPageType get pageType => _pageType;

  /// The Madani 1441 set for this device — the width it already downloaded,
  /// else the one its screen calls for. Null for an unconfigured store.
  PageImageSet? get madaniSet {
    final supportDir = _supportDir;
    if (supportDir == null) return null;
    final root = Directory(p.join(supportDir.path, 'mushaf_1441'));
    final pinned = PageImageSet.pinnedWidth(root);
    if (pinned != null) {
      final set = PageImageSet(root: root, width: pinned);
      // A retired width is read while it is here, never downloaded again.
      if (set.isCurrent || set.isInstalled) return set;
    }
    return PageImageSet(root: root, width: madaniWidthForScreen);
  }

  /// The current Madani width this device's screen calls for.
  int get madaniWidthForScreen {
    final shortest = MushafWidth.displayShortestSide();
    return shortest == null
        ? PageImageSet.widths.last
        : PageImageSet.forShortestSide(shortest);
  }

  /// Reads the pages from [type] from now on. False — and nothing changes —
  /// when that Mushaf is not on this device yet (see
  /// `PageImageSet.isInstalled`): the reader keeps the pages it has rather
  /// than showing none.
  Future<bool> usePageType(MushafPageType type) async {
    if (type == _pageType) return true;
    double? aspect;
    if (type == MushafPageType.madani) {
      final set = madaniSet;
      if (set == null || !set.isInstalled) return false;
      final height = await set.pageHeight();
      if (height == null || height <= 0) return false;
      aspect = set.width / height;
    }
    _pageType = type;
    _madaniAspect = aspect;
    await _closeAyahInfo();
    _memory.clear();
    notifyListeners();
    return true;
  }

  /// Puts [next] — a newer Madani set the host published, downloaded whole
  /// beside the one on this device — in its place, and reads the new pages
  /// from now on: the reader redraws the page it is on in the new print.
  Future<void> replaceMadaniSet(PageImageSet next) async {
    final set = madaniSet;
    if (set == null) return;
    await _closeAyahInfo();
    await set.replaceWith(next);
    _previews.remove(MushafPageType.madani);
    // The width may have changed with it (a retired set replaced).
    final placed = madaniSet ?? set;
    if (_pageType == MushafPageType.madani) {
      final height = await placed.pageHeight();
      if (height != null && height > 0) _madaniAspect = placed.width / height;
      _memory.clear();
    }
    notifyListeners();
  }

  /// Width of the Madani page the Page Type screen previews before the set is
  /// downloaded: enough for a phone-sized card, a fraction of a full page.
  static const int _previewWidth = 479;

  final Map<MushafPageType, PageRaster> _previews = {};

  /// [page] as [type] draws it, whichever Mushaf is in use — for the Page Type
  /// screen to show the two side by side. The classic page and an installed
  /// Madani page come from disk; a Madani page not yet downloaded is fetched
  /// on its own, small. Kept for the session once read, never written to
  /// disk; a failed read (offline) is tried again next time.
  Future<PageRaster> previewPage(MushafPageType type, int page) async {
    final cached = _previews[type];
    if (cached != null) return cached;
    final cache = _cache;
    final client = _client;
    if (cache == null || client == null) {
      throw const QuranImageException('the Mushaf pages are not configured');
    }
    final PageRaster raster;
    switch (type) {
      case MushafPageType.classic:
        final lines = await Future.wait([
          for (var line = 1; line <= MushafWidth.linesPerPage; line++)
            _decodeLine(cache, page, line),
        ]);
        raster = LinePageRaster(grid: grid, lines: lines);
      case MushafPageType.madani:
        final set = madaniSet;
        raster = WholePageRaster(
          set != null && set.isInstalled
              ? await _decodeWholePage(set, page)
              : await _decode(await client.fetchPageImage(_previewWidth, page)),
        );
    }
    return _previews[type] = raster;
  }

  Future<void> _closeAyahInfo() async {
    final open = _ayahInfo;
    _ayahInfo = null;
    if (open != null) await (await open)?.close();
  }

  Future<AyahInfoDatabase?> _openAyahInfo(PageImageSet set) {
    return _ayahInfo ??= () async {
      if (!set.hasAyahInfo) return null;
      try {
        return await AyahInfoDatabase.open(set.ayahInfoFile);
      } on Object catch (error) {
        debugPrint('MushafPageStore: ayahinfo unreadable ($error)');
        return null;
      }
    }();
  }

  /// The shape Auto Scroll's list gives every leaf: the set's one shape.
  double get narrowestAspectRatio => aspectRatioOf(Mushaf.firstPage);

  // ---- geometry ----------------------------------------------------------- #

  /// [pageNumber]'s word geometry if the page is already decoded in memory —
  /// synchronous, null otherwise. A caller that must have it awaits [render]
  /// instead; this is the fast path for a page already on screen (a long press
  /// hit-test, a tracker reveal).
  PageLayout? layoutOf(int pageNumber) {
    final page = Mushaf.clampPage(pageNumber);
    return _memory[page]?.layout;
  }

  /// The word positions database, opened once and kept. Null when it is not
  /// there or cannot be read — pages then draw without word geometry rather
  /// than not at all (Quran Android's behaviour: its page shows and only the
  /// ayah highlight is unavailable).
  Future<LineInfoDatabase?> _openLineInfo() {
    return _lineInfo ??= () async {
      final cache = _cache;
      if (cache == null || !cache.hasLineInfo) return null;
      try {
        return await LineInfoDatabase.open(cache.lineInfoFile, grid: grid);
      } on Object catch (error) {
        debugPrint('MushafPageStore: lineinfo unreadable ($error)');
        return null;
      }
    }();
  }

  /// Drops what was read from the files — the word database handle and every
  /// decoded page — so the next read sees files that were just replaced (a
  /// download, a patch). Call after the set on disk changes.
  Future<void> reloadFromDisk() async {
    final open = _lineInfo;
    _lineInfo = null;
    _memory.clear();
    if (open != null) {
      final db = await open;
      await db?.close();
    }
    await _closeAyahInfo();
    notifyListeners();
  }

  /// Deletes what an earlier build left in `mushaf_pages/` — pages rendered one
  /// by one by a server, in sets this build no longer reads. Best effort; only
  /// called once the new set is whole, so a device is never left with nothing.
  Future<void> removeLegacyPages() async {
    final supportDir = _supportDir;
    if (supportDir == null) return;
    final legacy = Directory(p.join(supportDir.path, 'mushaf_pages'));
    try {
      if (await legacy.exists()) await legacy.delete(recursive: true);
    } on FileSystemException catch (error) {
      debugPrint('MushafPageStore: could not remove old pages ($error)');
    }
  }

  // ---- reading ----------------------------------------------------------- #

  /// [pageNumber] if it is already decoded in memory, without any I/O.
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

  /// Whether [pageNumber]'s files, in the Mushaf in use, are on this device —
  /// so [render] would not have to fetch any.
  bool isOnDisk(int pageNumber) {
    final cache = _cache;
    if (cache == null) return false;
    final page = Mushaf.clampPage(pageNumber);
    if (_pageType == MushafPageType.madani) {
      return madaniSet?.pageFile(page).existsSync() ?? false;
    }
    for (var line = 1; line <= MushafWidth.linesPerPage; line++) {
      if (!cache.hasLine(page, line)) return false;
    }
    return true;
  }

  /// [pageNumber], from memory or from disk.
  ///
  /// Concurrent calls for the same page share one read: the reader can ask for
  /// a page it is already waiting on — a rebuild mid-swipe does exactly that.
  Future<RenderedMushafPage> render(int pageNumber) {
    final page = Mushaf.clampPage(pageNumber);
    final ready = renderedOrNull(page);
    if (ready != null) return SynchronousFuture(ready);
    return _inFlight[page] ??= _load(page).whenComplete(() {
      _inFlight.remove(page);
    });
  }

  Future<RenderedMushafPage> _load(int pageNumber) async {
    final cache = _cache;
    if (cache == null || _client == null) {
      throw const QuranImageException('the Mushaf pages are not configured');
    }
    if (_pageType == MushafPageType.madani) {
      final set = madaniSet;
      if (set != null) return _loadWholePage(set, pageNumber);
    }

    // The word boxes are read alongside the line images rather than after
    // them: opening the word database is its own wait on the first page.
    final layoutFuture = _layoutFor(cache, pageNumber);
    final lines = await Future.wait([
      for (var line = 1; line <= MushafWidth.linesPerPage; line++)
        _decodeLine(cache, pageNumber, line),
    ]);
    final layout = await layoutFuture;
    final rendered = RenderedMushafPage(
      raster: LinePageRaster(grid: grid, lines: lines),
      layout: layout,
    );
    _remember(pageNumber, rendered);
    return rendered;
  }

  /// A Madani page: its image from disk (or, when it is missing or will not
  /// decode, fetched on its own and put back), and its words from
  /// `ayahinfo_<W>.db`.
  Future<RenderedMushafPage> _loadWholePage(PageImageSet set, int page) async {
    final type = _pageType;
    final image = await _decodeWholePage(set, page);
    final width = image.width.toDouble();
    final height = image.height.toDouble();
    PageLayout? layout;
    final db = await _openAyahInfo(set);
    if (db != null) {
      try {
        layout = await db.layoutFor(page, width: width, height: height);
      } on Object catch (error) {
        debugPrint('MushafPageStore: no word boxes for page $page ($error)');
      }
    }
    final rendered = RenderedMushafPage(
      raster: WholePageRaster(image),
      layout:
          layout ??
          PageLayout(
            pageNumber: page,
            width: width,
            height: height,
            wordBboxes: const [],
          ),
    );
    // Switched back to the classic set while this page was loading: keep it
    // out of a memory that now belongs to the other set.
    if (type == _pageType) _remember(page, rendered);
    return rendered;
  }

  Future<ui.Image> _decodeWholePage(PageImageSet set, int page) async {
    final file = set.pageFile(page);
    if (await file.exists()) {
      try {
        return await _decode(await file.readAsBytes());
      } on Object catch (error) {
        debugPrint('MushafPageStore: Madani page $page unreadable ($error)');
        await file.delete();
      }
    }
    final bytes = await _client!.fetchPageImage(set.width, page);
    final size = PageAssetCache.pngSize(bytes);
    if (size == null || size.$1 != set.width) {
      throw QuranImageException('Madani page $page from the host is unusable');
    }
    final image = await _decode(bytes);
    try {
      await file.parent.create(recursive: true);
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename(file.path);
    } on Object catch (error) {
      debugPrint('MushafPageStore: could not keep Madani page $page ($error)');
    }
    return image;
  }

  /// One line's image: from disk, or — if it is missing, or is there but will
  /// not decode — fetched on its own, written to disk, and decoded.
  ///
  /// Quran Android's `QuranDisplayHelper.getQuranPage`: file first, then the
  /// network for that one file. A damaged file is removed first, so the repair
  /// replaces it rather than being shadowed by it.
  Future<ui.Image> _decodeLine(PageAssetCache cache, int page, int line) async {
    if (cache.hasLine(page, line)) {
      try {
        return await _decode(await cache.lineFile(page, line).readAsBytes());
      } on Object catch (error) {
        debugPrint(
          'MushafPageStore: page $page line $line unreadable ($error), '
          'repairing',
        );
        await cache.deleteLine(page, line);
      }
    }
    final bytes = await _client!.fetchLine(cache.width, page, line);
    final problem = _fetchedLineProblem(cache, bytes);
    if (problem != null) {
      throw QuranImageException('page $page line $line from the host $problem');
    }
    final image = await _decode(bytes);
    try {
      await cache.writeLine(page, line, bytes);
    } on Object catch (error) {
      // Shown anyway; the next open of this page asks the host again.
      debugPrint(
        'MushafPageStore: could not keep page $page line $line ($error)',
      );
    }
    return image;
  }

  /// Why [bytes] are not a line image of [cache]'s set, or null if they are.
  static String? _fetchedLineProblem(PageAssetCache cache, Uint8List bytes) {
    final size = PageAssetCache.pngSize(bytes);
    if (size == null) return 'is not a PNG';
    if (size.$1 != cache.width || size.$2 != cache.lineHeight) {
      return 'is ${size.$1}x${size.$2}, not ${cache.width}x${cache.lineHeight}';
    }
    return null;
  }

  Future<PageLayout> _layoutFor(PageAssetCache cache, int page) async {
    final db = await _openLineInfo();
    if (db != null) {
      try {
        return await db.layoutFor(page);
      } on Object catch (error) {
        debugPrint('MushafPageStore: no word boxes for page $page ($error)');
      }
    }
    return PageLayout(
      pageNumber: page,
      width: grid.width.toDouble(),
      height: grid.height.toDouble(),
      wordBboxes: const [],
    );
  }

  Future<ui.Image> _decode(Uint8List bytes) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final codec = await ui.instantiateImageCodecFromBuffer(buffer);
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  void _remember(int pageNumber, RenderedMushafPage rendered) {
    _memory[pageNumber] = rendered;
    while (_memory.length > _memoryCacheSize) {
      _memory.remove(_memory.keys.first);
    }
  }

  /// Drops every decoded page bitmap this store is holding.
  ///
  /// A page already on screen is unaffected: its `QuranPageImage` holds its own
  /// reference to the [ui.Image] it painted. What this frees is every bitmap
  /// kept only for a *future* build — the rest of the prefetch window. Called
  /// when the platform reports memory pressure (see
  /// `QuranReaderScreen.didHaveMemoryPressure`). A page dropped here is not
  /// gone for good — the next open reads it again from disk.
  void trimMemory() => _memory.clear();

  @override
  void dispose() {
    if (_ownsClient) _client?.close();
    unawaited(_lineInfo?.then((db) => db?.close()) ?? Future<void>.value());
    unawaited(_closeAyahInfo());
    super.dispose();
  }
}
