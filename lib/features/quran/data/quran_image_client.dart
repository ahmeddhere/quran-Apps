import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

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

/// One `200` answer for a page image.
class PageImageResponse {
  /// The encoded image bytes (PNG — see [QuranImageConfig.imageFormat]).
  final Uint8List bytes;

  /// The server answered `X-Fallback: 1`: the exact width asked for was not
  /// rendered yet, so it sent the nearest width it had and is rendering the
  /// real one in the background. Fine to show, never to keep — see
  /// `MushafPageStore`.
  final bool isFallback;

  /// The server's `X-Layout-Version`: which layout version rendered these
  /// bytes. Null from a server that predates the header.
  final int? layoutVersion;

  const PageImageResponse({
    required this.bytes,
    this.isFallback = false,
    this.layoutVersion,
  });
}

/// One `200` answer for a page's layout.
class PageLayoutResponse {
  final PageLayout layout;

  /// Same as [PageImageResponse.isFallback], for the layout endpoint.
  final bool isFallback;

  /// Same as [PageImageResponse.layoutVersion], for the layout endpoint.
  final int? layoutVersion;

  const PageLayoutResponse({
    required this.layout,
    this.isFallback = false,
    this.layoutVersion,
  });
}

/// The one place the app talks to the `quran-image` server.
///
/// Modelled on [QuranEncApi] / [HttpAudioDownloader]: the [http.Client] is
/// injectable so tests stand in a `MockClient`, and every failure mode is
/// funnelled into one typed [QuranImageException]. It knows nothing about
/// caching — that is `PageAssetCache` / `MushafPageStore`. The one thing it
/// reads from the manifest is the server's layout version
/// ([fetchLayoutVersion]), which is how a device learns its pages are out of
/// date; there is no conditional-fetch (ETag) support — a page is fetched at
/// most once per layout version.
class QuranImageClient {
  /// A page image at a tablet width is a few hundred KB; the layout JSON is a
  /// few KB. Long enough for a slow connection and a cold server-side render,
  /// short enough that one stalled request does not wedge the reader.
  static const Duration _timeout = Duration(seconds: 30);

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

  /// `GET /v1/pages/{page}?w=&fmt=png&v=`.
  ///
  /// No `a` (aspect) parameter is sent: every page is the server's fixed 1:φ
  /// shape, the same on every device, and only its width follows the screen.
  ///
  /// [exact] asks the server to render this very width now rather than answer
  /// with a nearer cached one (`X-Fallback`). The first-run download keeps what
  /// it fetches, so it must never be handed a stand-in - and without this a
  /// width the server has not warmed yet (a new device size, a new layout
  /// version) would loop on fallbacks and never finish downloading.
  Future<PageImageResponse> fetchPageImage(
    int page,
    int width, {
    required String assetVersion,
    bool exact = false,
  }) async {
    final url = _endpoint('/v1/pages/$page', {
      'w': '$width',
      'fmt': QuranImageConfig.imageFormat,
      'v': assetVersion,
      if (exact) 'exact': '1',
    });
    final response = await _get(url);
    if (response.statusCode != 200) {
      throw _statusException(url, response);
    }
    if (response.bodyBytes.isEmpty) {
      throw QuranImageException('empty image from $url');
    }
    return PageImageResponse(
      bytes: response.bodyBytes,
      isFallback: _isFallback(response),
      layoutVersion: _layoutVersion(response),
    );
  }

  /// `GET /v1/pages/{page}/layout?w=&v=` — the word boxes, in the pixel space
  /// of the image [fetchPageImage] returns for the same page and width.
  Future<PageLayoutResponse> fetchPageLayout(
    int page,
    int width, {
    required String assetVersion,
    bool exact = false,
  }) async {
    final url = _endpoint('/v1/pages/$page/layout', {
      'w': '$width',
      'v': assetVersion,
      if (exact) 'exact': '1',
    });
    final response = await _get(url);
    if (response.statusCode != 200) {
      throw _statusException(url, response);
    }
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        return PageLayoutResponse(
          layout: PageLayout.fromJson(decoded),
          isFallback: _isFallback(response),
          layoutVersion: _layoutVersion(response),
        );
      }
      throw const QuranImageException('layout was not a JSON object');
    } on FormatException catch (error) {
      throw QuranImageException(
        'malformed layout JSON from $url',
        cause: error,
      );
    }
  }

  /// `GET /v1/manifest` → its `layout_version`: the version every page the
  /// server renders right now is laid out under. A device whose cached pages
  /// carry another one downloads the new set (see `MushafDownloadController`).
  ///
  /// Throws [QuranImageException] when the server is unreachable or predates
  /// the field; the caller then keeps the pages it has.
  Future<int> fetchLayoutVersion() async {
    final url = _endpoint('/v1/manifest');
    final response = await _get(url);
    if (response.statusCode != 200) {
      throw _statusException(url, response);
    }
    try {
      final decoded = jsonDecode(response.body);
      final version = decoded is Map<String, dynamic>
          ? decoded['layout_version']
          : null;
      if (version is int) return version;
      throw QuranImageException('no layout_version in the manifest from $url');
    } on FormatException catch (error) {
      throw QuranImageException('malformed manifest from $url', cause: error);
    }
  }

  /// Whether the server marked [response] as a transient stand-in
  /// (`X-Fallback: 1`). `package:http` lower-cases header names.
  static bool _isFallback(http.Response response) =>
      response.headers['x-fallback']?.trim() == '1';

  /// The response's `X-Layout-Version`, or null if absent or unparseable.
  static int? _layoutVersion(http.Response response) =>
      int.tryParse(response.headers['x-layout-version']?.trim() ?? '');

  Future<http.Response> _get(Uri url) async {
    try {
      return await _client.get(url).timeout(_timeout);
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
