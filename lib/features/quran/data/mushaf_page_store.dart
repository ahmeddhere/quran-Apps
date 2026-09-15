import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/mushaf.dart';
import '../../settings/domain/preference_keys.dart';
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
/// Once the first-run download has fetched and verified every page,
/// `MushafDownloadController` calls [sealOffline]: from then on the reader is
/// served entirely from disk and no page is revalidated against the server. The
/// one request still made per launch is the manifest fetch in [open], which is
/// how an `asset_version` change is noticed and the download re-armed.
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

  /// Assigned in the constructor body rather than as initializing formals: the
  /// fields are private and the parameters share their names, which an
  /// initializing formal cannot express (Dart has no private named parameters).
  late final QuranImageClient? _client;

  /// The disk cache for the current [_assetVersion]. Reassigned by
  /// [refreshManifest] when a store that opened offline finally reaches the
  /// server and learns the real version.
  late PageAssetCache? _cache;

  /// `asset_version` from the server's manifest — leads every cache key and
  /// decides whether a fetched image is treated as immutable. When the
  /// manifest could not be read this launch, this is the last version this
  /// device fully downloaded ([PreferenceKeys.mushafDownloadedVersion]) rather
  /// than `'unknown'` — see [_versionConfirmed] — so the disk cache still opens
  /// the directory that version's pages are actually in. `'unknown'` only when
  /// neither the manifest nor a prior completed download is available (a
  /// genuine first launch offline). [refreshManifest] can resolve the real
  /// version later without an app restart.
  late String _assetVersion;

  /// Whether [_assetVersion] came from a manifest this session actually
  /// fetched, as opposed to being assumed from a previous launch's completed
  /// download. An unconfirmed version is never pruned away and is re-checked
  /// against the server (see [refreshManifest]) before the first-run download
  /// trusts it.
  bool _versionConfirmed = false;

  /// See [_versionConfirmed].
  bool get versionConfirmed => _versionConfirmed;

  /// Physical pixel width every page is fetched at, snapped to the server's
  /// width ladder.
  final int renderWidth;

  /// Height ÷ width every page is *laid out* to, snapped to the server's aspect
  /// ladder — the shape of the window this device reads a page in, so the page
  /// covers it instead of being letterboxed inside it. The Mushaf's natural
  /// 1:φ when the manifest offers no ladder, or on a device squatter than that.
  ///
  /// It is part of the disk cache's identity alongside [renderWidth], and one
  /// stable number for the whole session for the same reason that is.
  final double pageAspect;

  /// Set once the first-run download has fetched **and verified** all 604
  /// pages for [_assetVersion] (see `MushafDownloadController`). While sealed
  /// the reader serves every page straight from the disk cache and never
  /// revalidates one against the server — the Mushaf is offline, and an
  /// `asset_version` change (picked up by the manifest fetch on the next
  /// launch) is the only thing that re-opens the network path.
  bool _sealed = false;

  /// Marks the Mushaf fully cached and offline — see [_sealed]. Idempotent.
  void sealOffline() => _sealed = true;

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

  /// The server's `asset_version` these pages belong to — what the
  /// initial-download completion flag is keyed on. `'unknown'` when the
  /// manifest could not be read; call [refreshManifest] to try again.
  String get assetVersion => _assetVersion;

  /// Re-attempts the manifest fetch when this store opened without one (no
  /// connectivity at launch), re-pointing the disk cache at the real version.
  ///
  /// Returns whether a real version is now known. A no-op — and an immediate
  /// `true` — once one already is. Used by `MushafDownloadController` so that
  /// starting the server and tapping Retry works without relaunching the app.
  Future<bool> refreshManifest() async {
    final client = _client;
    if (client == null) return false;
    if (_versionConfirmed) return true;
    try {
      final manifest = await client.fetchManifest();
      if (manifest.assetVersion == 'unknown') return false;
      final supportDir = await getApplicationSupportDirectory();
      _cache = await PageAssetCache.open(
        supportDir: supportDir,
        assetVersion: manifest.assetVersion,
        renderWidth: renderWidth,
        pageAspect: pageAspect,
      );
      _assetVersion = manifest.assetVersion;
      _versionConfirmed = true;
      return true;
    } on QuranImageException catch (error) {
      debugPrint('MushafPageStore: manifest refresh failed ($error)');
      return false;
    }
  }

  final Map<int, RenderedMushafPage> _memory = <int, RenderedMushafPage>{};
  final Map<int, Future<RenderedMushafPage>> _inFlight =
      <int, Future<RenderedMushafPage>>{};

  MushafPageStore._({
    required QuranImageClient client,
    required PageAssetCache cache,
    required String assetVersion,
    required bool versionConfirmed,
    required this.renderWidth,
    required this.pageAspect,
  }) {
    _client = client;
    _cache = cache;
    _assetVersion = assetVersion;
    _versionConfirmed = versionConfirmed;
  }

  /// A store wired to an explicit client + cache, skipping the manifest fetch
  /// and the platform support directory that [open] needs. For tests that
  /// exercise the real fetch/cache/seal paths.
  @visibleForTesting
  factory MushafPageStore.test({
    required QuranImageClient client,
    required PageAssetCache cache,
    String assetVersion = 'v1',
    int renderWidth = minRenderWidth,
    double pageAspect = 1 / Mushaf.naturalPageAspectRatio,
  }) => MushafPageStore._(
    client: client,
    cache: cache,
    assetVersion: assetVersion,
    versionConfirmed: true,
    renderWidth: renderWidth,
    pageAspect: pageAspect,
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
      _assetVersion = 'unknown',
      _versionConfirmed = false,
      renderWidth = minRenderWidth,
      pageAspect = 1 / Mushaf.naturalPageAspectRatio;

  /// Reads the server manifest, opens the on-disk cache for this device's
  /// render width, and returns a store ready to serve pages.
  ///
  /// The manifest fetch is best effort: when it fails (no network, server
  /// down, timeout) the store falls back to the version this device last
  /// *fully* downloaded ([PreferenceKeys.mushafDownloadedVersion] in [prefs]),
  /// so it opens the disk cache that version's pages actually live in instead
  /// of an empty `vunknown` directory — and so the completed download isn't
  /// mistaken for missing and re-fetched, or pruned as a stale version. Only a
  /// genuine first launch with no network and nothing downloaded yet falls
  /// back to [PageAssetManifest.fallback] (`'unknown'`). Either way,
  /// [versionConfirmed] is false until a manifest is actually read, so
  /// `MushafDownloadController` still tries to confirm the real version (via
  /// [refreshManifest]) before trusting the assumption long-term.
  static Future<MushafPageStore> open({
    required QuranImageClient client,
    required double readingAspect,
    required SharedPreferences prefs,
  }) async {
    final renderWidth = renderWidthForDisplay();

    PageAssetManifest manifest;
    var versionConfirmed = true;
    try {
      manifest = await client.fetchManifest();
    } on QuranImageException catch (error) {
      debugPrint('MushafPageStore: manifest unavailable ($error)');
      versionConfirmed = false;
      final lastKnownVersion = prefs.getString(
        PreferenceKeys.mushafDownloadedVersion,
      );
      manifest = lastKnownVersion == null
          ? PageAssetManifest.fallback
          : PageAssetManifest.assumedVersion(lastKnownVersion);
    }

    final snappedWidth = manifest.snapWidth(renderWidth);
    final snappedAspect = manifest.snapAspect(readingAspect);
    final supportDir = await getApplicationSupportDirectory();
    final cache = await PageAssetCache.open(
      supportDir: supportDir,
      assetVersion: manifest.assetVersion,
      renderWidth: snappedWidth,
      pageAspect: snappedAspect,
    );

    return MushafPageStore._(
      client: client,
      cache: cache,
      assetVersion: manifest.assetVersion,
      versionConfirmed: versionConfirmed,
      renderWidth: snappedWidth,
      pageAspect: snappedAspect,
    );
  }

  /// The width pages are fetched at on this device.
  ///
  /// Taken from the *display*, not the window, so it is one stable number for
  /// the whole session (the disk cache is per width) that a rotation or a
  /// resized desktop window cannot change.
  ///
  /// It is the display's **shorter** side, not its longer one: a Mushaf page is
  /// read in portrait, filling the window's width, and that width is the screen's
  /// shorter dimension. Rendering to the longer side (e.g. 2048 on a 1080×2408
  /// phone) quadrupled the server's work and the on-disk size for detail only a
  /// rare deep pinch-zoom could use — and the glyph source has little more to
  /// give past this anyway (see `MushafPageSurface._maxZoom`). A slight
  /// softening at maximum zoom is the deliberate trade.
  @visibleForTesting
  static int renderWidthForDisplay() {
    final display = ui.PlatformDispatcher.instance.implicitView?.display;
    final width = display?.size.shortestSide ?? maxRenderWidth.toDouble();
    if (!width.isFinite || width <= 0) return maxRenderWidth;
    return width.round().clamp(minRenderWidth, maxRenderWidth);
  }

  // ---- page shape --------------------------------------------------------- #

  /// Width ÷ height of every page — the reciprocal of [pageAspect], which is
  /// the unit the server and the cache state the shape in.
  ///
  /// The same for all 604: the server lays every page out to the one shape this
  /// device asked for. It stays a method rather than a constant at the call
  /// sites so the shape has one owner, and so a page whose own layout has
  /// arrived could report its real shape here without touching the reader.
  double aspectRatioOf(int pageNumber) => 1 / pageAspect;

  /// The shape of the "tallest" page — identical to every other page, but Auto
  /// Scroll's list still asks for it to give every leaf one extent.
  double get narrowestAspectRatio => 1 / pageAspect;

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

    final results = await Future.wait([
      client.fetchPageImage(
        page,
        renderWidth,
        assetVersion: _assetVersion,
        aspect: pageAspect,
      ),
      client.fetchPageLayout(
        page,
        renderWidth,
        assetVersion: _assetVersion,
        aspect: pageAspect,
      ),
    ]);
    final imageResponse = results[0] as PageImageResponse;
    final layout = results[1] as PageLayout?;
    final bytes = imageResponse.bytes;
    if (bytes == null || layout == null) {
      throw QuranImageException('incomplete response for page $page');
    }
    await cache.write(
      page,
      imageBytes: bytes,
      layout: layout,
      imageEtag: imageResponse.etag,
    );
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
      // Revalidate in the background so a changed page is picked up without
      // ever blocking the reader on it — but not once the Mushaf is [sealed]
      // offline, where the disk copy is authoritative until the asset version
      // itself changes.
      if (!_sealed) unawaited(_revalidate(pageNumber, cached));
      return rendered;
    }

    final results = await Future.wait([
      client.fetchPageImage(
        pageNumber,
        renderWidth,
        assetVersion: _assetVersion,
        aspect: pageAspect,
      ),
      client.fetchPageLayout(
        pageNumber,
        renderWidth,
        assetVersion: _assetVersion,
        aspect: pageAspect,
      ),
    ]);
    final imageResponse = results[0] as PageImageResponse;
    final layout = results[1] as PageLayout?;
    final bytes = imageResponse.bytes;
    if (bytes == null || layout == null) {
      // Only possible if the server 304s a request we sent no ETag on.
      throw QuranImageException('incomplete response for page $pageNumber');
    }

    final image = await _decode(bytes);
    final rendered = RenderedMushafPage(image: image, layout: layout);
    _remember(pageNumber, rendered);
    unawaited(
      cache.write(
        pageNumber,
        imageBytes: bytes,
        layout: layout,
        imageEtag: imageResponse.etag,
      ),
    );
    return rendered;
  }

  /// A background `If-None-Match` check for a page served from disk. A `304`
  /// leaves everything as-is; a `200` refreshes the disk cache (the in-memory
  /// copy is left for the next open, to avoid swapping a page out from under a
  /// reader looking at it).
  Future<void> _revalidate(int pageNumber, CachedPageAssets cached) async {
    final client = _client;
    final cache = _cache;
    if (client == null || cache == null) return;
    if (cached.imageEtag == null) return;
    try {
      final response = await client.fetchPageImage(
        pageNumber,
        renderWidth,
        assetVersion: _assetVersion,
        aspect: pageAspect,
        etag: cached.imageEtag,
      );
      if (response.notModified || response.bytes == null) return;
      final layout =
          await client.fetchPageLayout(
            pageNumber,
            renderWidth,
            assetVersion: _assetVersion,
            aspect: pageAspect,
          ) ??
          cached.layout;
      await cache.write(
        pageNumber,
        imageBytes: response.bytes!,
        layout: layout,
        imageEtag: response.etag,
      );
    } on QuranImageException catch (error) {
      debugPrint(
        'MushafPageStore: revalidate page $pageNumber failed ($error)',
      );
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
    _client?.close();
    super.dispose();
  }
}
