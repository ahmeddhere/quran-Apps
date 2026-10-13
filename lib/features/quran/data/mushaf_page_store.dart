import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/constants/mushaf.dart';
import '../domain/page_layout.dart';
import 'page_asset_cache.dart';
import 'quran_image_client.dart';

/// One Mushaf page as the app draws it: the decoded page image, and the word
/// geometry it was measured against.
///
/// The two always belong together. [layout]'s `wordBboxes` are pixel boxes
/// *within this exact image*, at [layout] width — so a highlight drawn from one
/// page's layout over another page's image, or over the same page at a
/// different width, would sit in the wrong place. Keeping them in one value
/// makes that impossible to get wrong.
@immutable
class RenderedMushafPage {
  final ui.Image image;
  final PageLayout layout;

  const RenderedMushafPage({required this.image, required this.layout});

  int get pageNumber => layout.pageNumber;

  /// Width ÷ height of this page. The `quran-image` server renders every page
  /// as the same golden-ratio rectangle, so this is effectively constant — but
  /// it is still read from the layout so the page image and the box drawn
  /// around it always agree.
  double get aspectRatio => layout.width / layout.height;
}

/// Fetches Mushaf pages from the `quran-image` server and keeps what it fetches.
///
/// Nothing about a page ships with the app: the server lays the glyphs out and
/// rasterizes them at the width this device draws at, and returns the image
/// plus a small JSON of per-word pixel boxes. Both are cached — in memory for
/// the pages being read, and on disk (see [PageAssetCache]) so a page already
/// seen loads with no network.
///
/// One instance per app, created by `AppDependencies.bootstrap`. It owns an
/// HTTP client and a disk cache, so it is not something to build per screen.
///
/// A page is never revalidated one by one. The disk cache is keyed by render
/// width, the fixed φ shape and the server's layout version (see
/// [PageAssetCache]) — a page is fetched at most once per device for that
/// identity. What changes a device's pages is the server's layout version:
/// `MushafDownloadController` compares it ([fetchServerLayoutVersion]) with
/// [layoutVersion] and, when they differ, downloads the new set into a
/// separate store ([openStaging]) while this one keeps serving the complete
/// old set. An `X-Fallback` response, or one rendered under a layout version
/// other than this store's, is shown but never cached.
///
/// A [ChangeNotifier] only so it can be handed out through a
/// `ChangeNotifierProvider` (which disposes it on teardown); it does not
/// broadcast page loads. A widget that needs a page's geometry awaits
/// [render] — the same coalesced fetch [renderedOrNull] short-circuits — and
/// reads [RenderedMushafPage.layout] off the result.
class MushafPageStore extends ChangeNotifier {
  /// Rendered pages held in memory, least-recently-used first.
  ///
  /// Sized to hold the reader's own prefetch window — the current page plus
  /// five either side, 11 in all (see `_prefetchAround` in
  /// `QuranReaderScreen`) — with headroom for Auto Scroll's few extra mounted
  /// leaves. At a tablet width a decoded page is several MB of RGBA; this cache
  /// is a bound on peak memory, not a target. Evicted images are dropped rather
  /// than disposed — a page can still be on screen when it falls out of this
  /// map, and `dart:ui` frees the buffer once nothing references it.
  static const int _memoryCacheSize = 16;

  /// Bounds on the width a page is fetched at. The server clamps to its own
  /// ladder too; these keep the request sane before it is even sent.
  static const int minRenderWidth = 360;
  static const int maxRenderWidth = 2048;

  /// Sent as the server's `v` query parameter on every request. The app no
  /// longer tracks a real `asset_version` — there is nothing to compare it
  /// against — so this is a fixed placeholder rather than a value read from a
  /// manifest. It is the same string the app has always sent when a manifest
  /// could not be reached, so it is a value the server already handles.
  static const String _requestVersion = 'unknown';

  /// Assigned in the constructor body rather than as initializing formals: the
  /// fields are private and the parameters share their names, which an
  /// initializing formal cannot express (Dart has no private named parameters).
  late final QuranImageClient? _client;
  PageAssetCache? _cache;

  /// Where [PageAssetCache] directories live; null for test/unavailable
  /// stores, which then cannot [retarget] or [openStaging].
  Directory? _supportDir;

  /// False for a staging store from [openStaging]: it borrows this store's
  /// client, which this store closes.
  bool _ownsClient = true;

  /// Physical pixel width every page is fetched at.
  final int renderWidth;

  /// Whether [pageNumber]'s cached image and layout are on disk **and
  /// readable** — the check the first-run download runs over all 604 pages
  /// before it declares the Mushaf ready. Falls back to [isPageCached] for an
  /// unconfigured store (tests stand in there).
  Future<bool> verifyPageReadable(int pageNumber) async {
    final cache = _cache;
    if (cache == null) return isPageCached(pageNumber);
    return cache.isReadable(Mushaf.clampPage(pageNumber));
  }

  /// Drops [pageNumber]'s on-disk entry so the next [prefetchToDisk] fetches it
  /// afresh — used by the first-run verification to replace a page that landed
  /// truncated or corrupt. A no-op for an unconfigured store.
  Future<void> evictPage(int pageNumber) async =>
      _cache?.evict(Mushaf.clampPage(pageNumber));

  /// Whether this store has a server behind it. False for
  /// [MushafPageStore.unavailable] (tests) — the initial-download flow treats
  /// that as "nothing to download".
  bool get isConfigured => _client != null && _cache != null;

  final Map<int, RenderedMushafPage> _memory = <int, RenderedMushafPage>{};
  final Map<int, Future<RenderedMushafPage>> _inFlight =
      <int, Future<RenderedMushafPage>>{};

  MushafPageStore._({
    required QuranImageClient client,
    required PageAssetCache cache,
    required this.renderWidth,
    Directory? supportDir,
    bool ownsClient = true,
  }) {
    _client = client;
    _cache = cache;
    _supportDir = supportDir;
    _ownsClient = ownsClient;
  }

  /// A store wired to an explicit client + cache, skipping the platform
  /// support directory that [open] needs. For tests that exercise the real
  /// fetch/cache paths.
  @visibleForTesting
  factory MushafPageStore.test({
    required QuranImageClient client,
    required PageAssetCache cache,
    int renderWidth = minRenderWidth,
    Directory? supportDir,
  }) => MushafPageStore._(
    client: client,
    cache: cache,
    renderWidth: renderWidth,
    supportDir: supportDir,
  );

  /// A store that fetches nothing.
  ///
  /// Every request for a page fails, which is what a page widget already
  /// degrades to when a fetch fails for any other reason: the reader still
  /// lays out and says the page is unavailable rather than taking the app
  /// down. Generative rather than a factory so a test can `extends
  /// MushafPageStore` on top of it and stand in for the server by overriding
  /// [renderedOrNull] and [render].
  MushafPageStore.unavailable()
    : _client = null,
      _cache = null,
      renderWidth = minRenderWidth;

  /// Opens the on-disk cache for this device's render width — the complete
  /// set it last finished, whatever layout version that is (see
  /// [PageAssetCache.openActive]) — and returns a store ready to serve pages.
  /// No network call is made here, so a device with a complete set opens
  /// offline at once; whether the server has moved on is checked afterwards,
  /// in the background, by `MushafDownloadController`.
  static Future<MushafPageStore> open({
    required QuranImageClient client,
  }) async {
    final renderWidth = renderWidthForDisplay();
    final supportDir = await getApplicationSupportDirectory();
    final cache = await PageAssetCache.openActive(
      supportDir: supportDir,
      renderWidth: renderWidth,
    );

    return MushafPageStore._(
      client: client,
      cache: cache,
      renderWidth: renderWidth,
      supportDir: supportDir,
    );
  }

  // ---- layout version ---------------------------------------------------- #

  /// The server layout version this store's pages were rendered under; null
  /// for an unconfigured store.
  int? get layoutVersion => _cache?.layoutVersion;

  /// The layout version the server renders pages under right now, or null
  /// when it cannot be asked (offline, an older server, an unconfigured
  /// store) — the caller then keeps the pages it has.
  Future<int?> fetchServerLayoutVersion() async {
    final client = _client;
    if (client == null) return null;
    try {
      return await client.fetchLayoutVersion();
    } on QuranImageException catch (error) {
      debugPrint('MushafPageStore: layout version unavailable ($error)');
      return null;
    }
  }

  /// Points this store at [version]'s directory. Only for a first run that
  /// has no complete set to show yet, so it fetches the version the server is
  /// on rather than one that is already out of date.
  Future<void> retarget(int version) async {
    final supportDir = _supportDir;
    if (supportDir == null || version == layoutVersion) return;
    _cache = await PageAssetCache.open(
      supportDir: supportDir,
      renderWidth: renderWidth,
      layoutVersion: version,
    );
    _memory.clear();
    _setAspectRatio = null;
  }

  /// A separate store over [version]'s directory, sharing this store's client
  /// — what the background update downloads into while this store keeps
  /// serving its complete set. Null for an unconfigured store.
  Future<MushafPageStore?> openStaging(int version) async {
    final client = _client;
    final supportDir = _supportDir;
    if (client == null || supportDir == null) return null;
    return MushafPageStore._(
      client: client,
      cache: await PageAssetCache.open(
        supportDir: supportDir,
        renderWidth: renderWidth,
        layoutVersion: version,
      ),
      renderWidth: renderWidth,
      supportDir: supportDir,
      ownsClient: false,
    );
  }

  /// Makes this store's set the one the next launch opens, and records it as
  /// verified. Called once all 604 pages are downloaded and verified.
  Future<void> markActive() async => _cache?.markActive();

  /// Whether this store's set has passed full verification — false for a set
  /// a build finished before verification was recorded, which
  /// `MushafDownloadController` then verifies before trusting. True for an
  /// unconfigured store, which has no set to verify.
  bool get isSetVerified => _cache?.isVerified ?? true;

  /// Deletes every cached set except this store's (and [alsoKeep]'s): the
  /// version it superseded, partial downloads of a version the server has
  /// left, anything an older build left behind.
  Future<void> pruneOtherCaches({MushafPageStore? alsoKeep}) async {
    final cache = _cache;
    if (cache == null) return;
    await PageAssetCache.pruneExcept([cache, ?alsoKeep?._cache]);
  }

  /// Why [image] and [layout] are not one page's pair, or null if they are:
  /// both must carry `X-Layout-Version`, the *same* one, and the PNG must be
  /// exactly the pixel size the layout is measured in (same render width).
  /// A response that fails this is never shown, let alone kept.
  static String? _pairProblem(
    PageImageResponse image,
    PageLayoutResponse layout,
  ) {
    final imageVersion = image.layoutVersion;
    final layoutVersion = layout.layoutVersion;
    if (imageVersion == null || layoutVersion == null) {
      return 'the server did not say which layout version rendered the page';
    }
    if (imageVersion != layoutVersion) {
      return 'image is layout v$imageVersion but its layout is v$layoutVersion';
    }
    return PageAssetCache.pairMismatch(image.bytes, layout.layout);
  }

  /// The width pages are fetched at on this device.
  ///
  /// Taken from the *display*, not the window, so it is one stable number for
  /// the whole session that a rotation or a resized desktop window cannot
  /// change.
  ///
  /// It is the display's **shorter** physical side times [_sharpness]: in
  /// portrait the page fills exactly that width, and the extra 15 % lets the
  /// GPU downsample (crisper edges) without the weight of the longest rung.
  /// A landscape window draws the page wider than this, so it is a mild
  /// upscale there - the deliberate trade for a ~260 KB page.
  ///
  /// `Display.size` is not reliably physical: on a 1080x2408 phone the old read
  /// came back as 360 (logical), so every page was fetched at 357 px and shown
  /// ~3x upscaled. `physicalSize` is always device pixels, so the larger of
  /// the two is taken.
  @visibleForTesting
  static int renderWidthForDisplay() {
    final view = ui.PlatformDispatcher.instance.implicitView;
    final sides = <double>[
      ?view?.display.size.shortestSide,
      ?view?.physicalSize.shortestSide,
    ];
    final width = sides.isEmpty
        ? maxRenderWidth.toDouble()
        : sides.reduce((a, b) => a > b ? a : b);
    if (!width.isFinite || width <= 0) return maxRenderWidth;
    return (width * _sharpness).round().clamp(minRenderWidth, maxRenderWidth);
  }

  /// See [renderWidthForDisplay]. 1080 px x 1.15 = 1242, which snaps up to the
  /// server's 1260 rung.
  static const double _sharpness = 1.15;

  // ---- page shape --------------------------------------------------------- #

  /// Width ÷ height of [pageNumber] — exactly the pixel shape of its image.
  ///
  /// Every page of a set is rendered at one width at the server's fixed φ
  /// shape, so all 604 share one exact `width / height`; it is read once from
  /// the set's own cached layouts ([PageAssetCache.pageAspectRatio]), which
  /// makes the box right from the first frame, before the page itself has
  /// been decoded. Only with nothing cached at all (never true once the reader
  /// is open) does it fall back to the natural 1:φ. Never the window's shape:
  /// the page is drawn at its own proportions and any height the window has
  /// beyond them is left as background — see `fitPageRect`, which keeps a
  /// page unstretched even if a box and an image ever disagree.
  double aspectRatioOf(int pageNumber) =>
      layoutOf(pageNumber)?.aspectRatio ??
      _setAspect ??
      Mushaf.naturalPageAspectRatio;

  /// The shape Auto Scroll's list gives every leaf: the set's one shape.
  double get narrowestAspectRatio =>
      _setAspect ?? Mushaf.naturalPageAspectRatio;

  /// See [aspectRatioOf]. Cached once found; retried while nothing is cached.
  double? get _setAspect => _setAspectRatio ??= _cache?.pageAspectRatio();
  double? _setAspectRatio;

  // ---- geometry ---------------------------------------------------------- #

  /// [pageNumber]'s word geometry if the page is already decoded in memory —
  /// synchronous, null otherwise. A caller that must have it awaits [render]
  /// instead; this is the fast path for a page already on screen (a long
  /// press hit-test, a tracker reveal).
  PageLayout? layoutOf(int pageNumber) {
    final page = Mushaf.clampPage(pageNumber);
    return _memory[page]?.layout;
  }

  // ---- fetching -------------------------------------------------------- #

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

  /// Whether [pageNumber]'s image and layout are already on disk — a cheap
  /// existence check the initial-download flow uses to resume. Always false
  /// for an unconfigured store.
  bool isPageCached(int pageNumber) {
    final cache = _cache;
    if (cache == null) return false;
    return cache.has(Mushaf.clampPage(pageNumber));
  }

  /// Fetches [pageNumber]'s image + layout from the server and writes them to
  /// the disk cache, without decoding the image or touching the in-memory
  /// cache — the initial download of all 604 pages must not leave hundreds of
  /// decoded bitmaps in memory. A no-op if the page is already on disk or the
  /// store has no server.
  ///
  /// A clean return means the bytes were fetched and handed to the cache — not
  /// that they are on disk and readable ([PageAssetCache.write] is best effort).
  /// `MushafDownloadController` re-reads every page afterwards
  /// ([verifyPageReadable]) and re-fetches any that did not land.
  ///
  /// Throws [QuranImageException] on a network/server failure so the caller
  /// (see `MushafDownloadController`) can retry it.
  Future<void> prefetchToDisk(int pageNumber) async {
    final client = _client;
    final cache = _cache;
    if (client == null || cache == null) return;
    final page = Mushaf.clampPage(pageNumber);
    if (cache.has(page)) return;

    final (image, layout) = await _fetch(client, page, exact: true);
    if (image.isFallback || layout.isFallback) {
      // The server sent a stand-in at another width while it renders this
      // one. Keeping it would make it this page for good; failing the attempt
      // makes the download controller come back for the real one.
      throw const QuranImageException(
        'server returned a fallback render',
        retryAfter: Duration(seconds: 2),
      );
    }
    final problem = _pairProblem(image, layout);
    if (problem != null) {
      throw QuranImageException('page $page refused: $problem');
    }
    if (image.layoutVersion != cache.layoutVersion) {
      // The server moved to another layout version mid-download. Writing this
      // page here would mix two versions in one set; failing it makes the
      // controller re-read the server's version and start that set instead.
      throw QuranImageException(
        'server now renders layout version ${image.layoutVersion}, '
        'not ${cache.layoutVersion}',
      );
    }
    await cache.write(page, imageBytes: image.bytes, layout: layout.layout);
  }

  Future<(PageImageResponse, PageLayoutResponse)> _fetch(
    QuranImageClient client,
    int page, {
    bool exact = false,
  }) async {
    final results = await Future.wait([
      client.fetchPageImage(
        page,
        renderWidth,
        assetVersion: _requestVersion,
        exact: exact,
      ),
      client.fetchPageLayout(
        page,
        renderWidth,
        assetVersion: _requestVersion,
        exact: exact,
      ),
    ]);
    return (results[0] as PageImageResponse, results[1] as PageLayoutResponse);
  }

  /// [pageNumber], from memory, from the disk cache, or from the server.
  ///
  /// Concurrent calls for the same page share one fetch: the reader can ask
  /// for a page it is already waiting on — a rebuild mid-swipe does exactly
  /// that.
  Future<RenderedMushafPage> render(int pageNumber) {
    final page = Mushaf.clampPage(pageNumber);
    final ready = renderedOrNull(page);
    if (ready != null) return SynchronousFuture(ready);
    return _inFlight[page] ??= _load(page).whenComplete(() {
      _inFlight.remove(page);
    });
  }

  Future<RenderedMushafPage> _load(int pageNumber) async {
    final client = _client;
    final cache = _cache;
    if (client == null || cache == null) {
      throw const QuranImageException(
        'the Mushaf page server is not configured',
      );
    }

    final cached = await cache.read(pageNumber);
    if (cached != null) {
      final image = await _decode(cached.imageBytes);
      final rendered = RenderedMushafPage(image: image, layout: cached.layout);
      _remember(pageNumber, rendered);
      return rendered;
    }

    final (imageResponse, layoutResponse) = await _fetch(client, pageNumber);
    final problem = _pairProblem(imageResponse, layoutResponse);
    if (problem != null) {
      // A PNG and a layout that are not one pair would put every highlight
      // and tap in the wrong place: not shown, not kept.
      throw QuranImageException('page $pageNumber refused: $problem');
    }
    final layout = layoutResponse.layout;
    final image = await _decode(imageResponse.bytes);

    if (imageResponse.isFallback ||
        layoutResponse.isFallback ||
        imageResponse.layoutVersion != cache.layoutVersion) {
      // A coherent pair, so it can be shown — but kept nowhere: a fallback is
      // replaced by the exact width on the next open, and a page of another
      // layout version must not join this set.
      return RenderedMushafPage(image: image, layout: layout);
    }

    final rendered = RenderedMushafPage(image: image, layout: layout);
    _remember(pageNumber, rendered);
    final write = cache.write(
      pageNumber,
      imageBytes: imageResponse.bytes,
      layout: layout,
    );
    _writes.add(write);
    unawaited(write.whenComplete(() => _writes.remove(write)));
    return rendered;
  }

  /// Disk writes started by [render] and not yet finished. A render never
  /// waits for its own write — the page is shown first.
  final Set<Future<void>> _writes = {};

  /// Completes once every disk write [render] has started has landed, so a
  /// test can end without its temp folder being deleted under a write.
  @visibleForTesting
  Future<void> get writesSettled async {
    while (_writes.isNotEmpty) {
      await Future.wait(_writes.toList());
    }
  }

  Future<ui.Image> _decode(Uint8List bytes) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final codec = await ui.instantiateImageCodecFromBuffer(buffer);
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  void _remember(int pageNumber, RenderedMushafPage rendered) {
    _setAspectRatio ??= rendered.aspectRatio;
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
  /// gone for good — the next open renders it again, from the disk cache.
  void trimMemory() => _memory.clear();

  @override
  void dispose() {
    if (_ownsClient) _client?.close();
    super.dispose();
  }
}
