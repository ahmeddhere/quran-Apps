import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/constants/mushaf.dart';
import '../domain/page_layout.dart';
import 'quran_image_config.dart';

/// Raised when the `quran-image` server could not be reached or returned
/// something unusable. `MushafDownloadController` catches this to retry a page
/// during the first-run download; `MushafPageStore` catches it to fall back to
/// the on-disk cache.
class QuranImageException implements Exception {
  final String message;
  final Object? cause;

  /// Set when the server answered `503` with a `Retry-After` — the render
  /// queue was saturated and the same request may succeed shortly.
  final Duration? retryAfter;

  const QuranImageException(this.message, {this.cause, this.retryAfter});

  @override
  String toString() => 'QuranImageException: $message';
}

/// What `GET /v1/manifest` tells the client on startup.
class PageAssetManifest {
  /// Leads every cache key, server- and device-side. A change here rotates
  /// every cached page.
  final String assetVersion;

  /// Canonical render widths the server will snap an arbitrary request up to.
  final List<int> widthLadder;

  /// Canonical page shapes (height ÷ width) the server will snap an arbitrary
  /// reading window *down* to. Down, unlike [widthLadder]: a page rendered a
  /// little shorter than its window leaves a few pixels of band, where one
  /// rendered a little taller would overflow and have to be scrolled.
  ///
  /// The first rung is the Mushaf's natural 1:φ and the last is as tall as the
  /// server's leading stretch can fill; anything outside that range clamps.
  final List<double> aspectLadder;

  final int minPage;
  final int maxPage;

  const PageAssetManifest({
    required this.assetVersion,
    required this.widthLadder,
    required this.aspectLadder,
    required this.minPage,
    required this.maxPage,
  });

  /// A usable default for a first launch with no network — the ladder and page
  /// range are fixed properties of the Madani Mushaf; only [assetVersion] is
  /// really unknown, and `'unknown'` simply means nothing is treated as
  /// immutable until a real manifest lands.
  static const PageAssetManifest fallback = PageAssetManifest(
    assetVersion: 'unknown',
    widthLadder: [
      360, 480, 540, 640, 720, 810, 900, 1000, 1080, 1170, //
      1242, 1260, 1290, 1350, 1440, 1620, 1792, 2048,
    ],
    // One rung, the natural page: a client that cannot read a real manifest
    // asks for the shape the server has always produced, so a first launch
    // with no network still fetches something the reader can lay out.
    aspectLadder: [1 / Mushaf.naturalPageAspectRatio],
    minPage: 1,
    maxPage: 604,
  );

  /// [fallback], but for [assetVersion] this device has already fully
  /// downloaded and cached — used when the manifest cannot be reached this
  /// launch but a previous launch's completed download tells us which version
  /// is (assumed) still current, so the disk cache opens the *same* directory
  /// instead of an empty `vunknown` one. See `MushafPageStore.open`.
  factory PageAssetManifest.assumedVersion(String assetVersion) =>
      PageAssetManifest(
        assetVersion: assetVersion,
        widthLadder: fallback.widthLadder,
        aspectLadder: fallback.aspectLadder,
        minPage: fallback.minPage,
        maxPage: fallback.maxPage,
      );

  factory PageAssetManifest.fromJson(Map<String, dynamic> json) {
    final pages = json['pages'] as Map<String, dynamic>? ?? const {};
    final width = json['width'] as Map<String, dynamic>? ?? const {};
    final ladder = (width['ladder'] as List<dynamic>?)
        ?.map((e) => (e as num).toInt())
        .toList();
    final aspect = json['aspect'] as Map<String, dynamic>? ?? const {};
    final aspects = (aspect['ladder'] as List<dynamic>?)
        ?.map((e) => (e as num).toDouble())
        .toList();
    return PageAssetManifest(
      assetVersion: json['asset_version'] as String? ?? 'unknown',
      widthLadder: (ladder == null || ladder.isEmpty)
          ? fallback.widthLadder
          : ladder,
      aspectLadder: (aspects == null || aspects.isEmpty)
          ? fallback.aspectLadder
          : aspects,
      minPage: (pages['min'] as num?)?.toInt() ?? 1,
      maxPage: (pages['max'] as num?)?.toInt() ?? 604,
    );
  }

  /// [desired] snapped up to the next ladder rung, clamped to the ladder ends —
  /// the same rule the server applies, done here so the request already asks
  /// for the width it will get and the cache key is stable.
  int snapWidth(int desired) {
    final sorted = [...widthLadder]..sort();
    if (desired <= sorted.first) return sorted.first;
    for (final rung in sorted) {
      if (rung >= desired) return rung;
    }
    return sorted.last;
  }

  /// [desired] — the height ÷ width of the window a page will be read in —
  /// snapped *down* to the nearest rung and clamped to the ladder's ends, the
  /// same rule the server applies. Done here so the request already asks for
  /// the shape it will get, and so the on-disk cache can be keyed on a rung
  /// rather than on whatever ratio this particular panel happens to have.
  double snapAspect(double desired) {
    final sorted = [...aspectLadder]..sort();
    if (!desired.isFinite || desired <= sorted.first) return sorted.first;
    if (desired >= sorted.last) return sorted.last;
    var rung = sorted.first;
    for (final candidate in sorted) {
      if (candidate > desired) break;
      rung = candidate;
    }
    return rung;
  }
}

/// One `200`/`304` answer for a page image.
class PageImageResponse {
  /// The encoded image bytes (PNG — see [QuranImageConfig.imageFormat]). Null
  /// when the server answered `304` — the
  /// caller's cached copy is still current.
  final Uint8List? bytes;

  /// Strong validator to store alongside the bytes and send back as
  /// `If-None-Match` on a revalidation.
  final String? etag;

  /// True when the server answered `304 Not Modified`.
  final bool notModified;

  const PageImageResponse({this.bytes, this.etag, this.notModified = false});
}

/// The one place the app talks to the `quran-image` server.
///
/// Modelled on [QuranEncApi] / [HttpAudioDownloader]: the [http.Client] is
/// injectable so tests stand in a `MockClient`, and every failure mode is
/// funnelled into one typed [QuranImageException]. It knows nothing about
/// caching — that is `PageAssetCache` / `MushafPageStore`.
class QuranImageClient {
  /// A page image at a tablet width is a few hundred KB; the layout JSON is a
  /// few KB. Long enough for a slow connection and a cold server-side render,
  /// short enough that one stalled request does not wedge the reader.
  static const Duration _timeout = Duration(seconds: 30);

  /// The manifest is a few hundred bytes and is on the startup path (awaited by
  /// `MushafPageStore.open` before the first frame), so it gets a much shorter
  /// leash — a server that is down should not hold the splash for 30s.
  static const Duration _manifestTimeout = Duration(seconds: 8);

  /// Base URL of the server, no trailing slash — `/v1/...` paths are resolved
  /// against it.
  final Uri baseUrl;
  final http.Client _client;

  QuranImageClient({required this.baseUrl, http.Client? client})
    : _client = client ?? http.Client();

  /// [baseUrl] + [path] + [query], **preserving any path prefix the base URL
  /// carries**.
  ///
  /// [Uri.resolve] cannot be used here: a reference beginning with `/` is
  /// absolute-from-root, so against a base of `http://host/api` it resolves to
  /// `http://host/v1/manifest` and silently drops the `/api` the deployment is
  /// mounted under — every request then 404s. Every endpoint below goes through
  /// this instead. A trailing slash on the base is tolerated so
  /// `http://host/api` and `http://host/api/` behave identically.
  Uri _endpoint(String path, [Map<String, String>? query]) {
    final basePath = baseUrl.path;
    final prefix = basePath.endsWith('/')
        ? basePath.substring(0, basePath.length - 1)
        : basePath;
    return baseUrl.replace(path: '$prefix$path', queryParameters: query);
  }

  /// `GET /v1/manifest`.
  Future<PageAssetManifest> fetchManifest() async {
    final url = _endpoint('/v1/manifest');
    final http.Response response;
    try {
      response = await _client.get(url).timeout(_manifestTimeout);
    } on TimeoutException catch (error) {
      throw QuranImageException('timed out fetching manifest', cause: error);
    } catch (error) {
      throw QuranImageException('could not reach $url', cause: error);
    }
    if (response.statusCode != 200) {
      throw QuranImageException(
        'manifest responded with status ${response.statusCode}',
      );
    }
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        return PageAssetManifest.fromJson(decoded);
      }
      throw const QuranImageException('manifest was not a JSON object');
    } on FormatException catch (error) {
      throw QuranImageException('malformed manifest JSON', cause: error);
    }
  }

  /// `GET /v1/pages/{page}?w=&a=&fmt=png&v=`. Pass [etag] to revalidate a
  /// cached copy — a `304` comes back as [PageImageResponse.notModified].
  ///
  /// [aspect] is the height ÷ width of the window the page will be read in,
  /// and asks the server to lay the page out in that shape rather than its
  /// natural 1:φ — which is what stops a tall phone panel letterboxing the
  /// page. The server snaps it to a rung of its own ladder and floors it at
  /// the natural shape, so any value is safe; null asks for the natural page.
  Future<PageImageResponse> fetchPageImage(
    int page,
    int width, {
    required String assetVersion,
    double? aspect,
    String? etag,
  }) async {
    final url = _endpoint('/v1/pages/$page', {
      'w': '$width',
      if (aspect != null) 'a': _aspectParam(aspect),
      'fmt': QuranImageConfig.imageFormat,
      'v': assetVersion,
    });
    final response = await _get(url, etag: etag);
    if (response.statusCode == 304) {
      return const PageImageResponse(notModified: true);
    }
    if (response.statusCode != 200) {
      throw _statusException(url, response);
    }
    if (response.bodyBytes.isEmpty) {
      throw QuranImageException('empty image from $url');
    }
    return PageImageResponse(
      bytes: response.bodyBytes,
      etag: response.headers['etag'],
    );
  }

  /// `GET /v1/pages/{page}/layout?w=&a=&v=`. A `304` (when [etag] is supplied)
  /// throws nothing and returns null — the caller keeps its cached layout.
  ///
  /// [aspect] must be the same value the image was fetched with: the boxes are
  /// in the image's own pixel space, and a layout built for a differently
  /// shaped page would put every highlight on the wrong line.
  Future<PageLayout?> fetchPageLayout(
    int page,
    int width, {
    required String assetVersion,
    double? aspect,
    String? etag,
  }) async {
    final url = _endpoint('/v1/pages/$page/layout', {
      'w': '$width',
      if (aspect != null) 'a': _aspectParam(aspect),
      'v': assetVersion,
    });
    final response = await _get(url, etag: etag);
    if (response.statusCode == 304) return null;
    if (response.statusCode != 200) {
      throw _statusException(url, response);
    }
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) return PageLayout.fromJson(decoded);
      throw const QuranImageException('layout was not a JSON object');
    } on FormatException catch (error) {
      throw QuranImageException(
        'malformed layout JSON from $url',
        cause: error,
      );
    }
  }

  /// The `a` query parameter, at a fixed precision.
  ///
  /// Fixed rather than whatever `toString` gives, because this string is part
  /// of the URL the server's HTTP cache and our own ETags are keyed on: two
  /// requests for the same window must spell the aspect the same way, and six
  /// decimal places is far finer than the server's own ladder step.
  static String _aspectParam(double aspect) => aspect.toStringAsFixed(6);

  Future<http.Response> _get(Uri url, {String? etag}) async {
    try {
      return await _client
          .get(url, headers: etag == null ? null : {'If-None-Match': etag})
          .timeout(_timeout);
    } on TimeoutException catch (error) {
      throw QuranImageException('timed out fetching $url', cause: error);
    } on QuranImageException {
      rethrow;
    } catch (error) {
      throw QuranImageException('could not reach $url', cause: error);
    }
  }

  QuranImageException _statusException(Uri url, http.Response response) {
    Duration? retryAfter;
    final header = response.headers['retry-after'];
    if (header != null) {
      final seconds = int.tryParse(header.trim());
      if (seconds != null) retryAfter = Duration(seconds: seconds);
    }
    return QuranImageException(
      '$url responded with status ${response.statusCode}',
      retryAfter: retryAfter,
    );
  }

  void close() => _client.close();
}
