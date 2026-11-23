import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'page_asset_cache.dart';
import 'page_image_set.dart';

/// Raised when the host could not be reached or returned something unusable.
/// `MushafDownloadController` catches it to retry; `MushafPageStore` to fall
/// back to the cache.
class QuranImageException implements Exception {
  final String message;
  final Object? cause;

  /// Set when the host answered `503` with a `Retry-After`.
  final Duration? retryAfter;

  /// True for an HTTP `404`: the file is not published (a patch that was never
  /// made, say) — retrying will not help, falling back to another file might.
  final bool notFound;

  /// True when trying again cannot change the outcome (the disk is full).
  final bool fatal;

  const QuranImageException(
    this.message, {
    this.cause,
    this.retryAfter,
    this.notFound = false,
    this.fatal = false,
  });

  @override
  String toString() => 'QuranImageException: $message';
}

/// The one place the app talks to the host of the Mushaf files.
///
/// Quran Android's `QuranDownloadService` and `QuranFileUtils`, in Dart: it
/// builds the URLs of a set's files and downloads them. A download is
/// **resumable** — written to `<file>.part`, continued with a `Range` request
/// after an interruption, renamed only when it is complete — and retried a few
/// times. It knows nothing about what is in a file; unzipping, versions and
/// verification live in `MushafDownloadController` and `PageAssetCache`.
///
/// The [http.Client] is injectable so tests stand in a `MockClient`.
class QuranImageClient {
  /// Attempts at one file before giving up, as in Quran Android.
  static const int attempts = 3;

  /// A page is a few hundred KB, so this is generous; a zip is tens of MB, but
  /// the timeout is on each response's silence (see [download]), not its total
  /// time, so a slow connection is not cut off while it is still delivering.
  static const Duration _timeout = Duration(seconds: 30);

  final Uri baseUrl;
  final http.Client _client;

  /// Pause between attempts at one file. Quran Android waits 15 s; injectable
  /// so a test does not.
  final Duration retryWait;

  QuranImageClient({
    required this.baseUrl,
    http.Client? client,
    this.retryWait = const Duration(seconds: 15),
  }) : _client = client ?? http.Client();

  // ---- URLs -------------------------------------------------------------- #

  /// [baseUrl] + [path], **keeping any path prefix the base carries**.
  /// `Uri.resolve` cannot do this: a reference beginning with `/` is
  /// absolute-from-root, so against `http://host/data` it would drop `/data`.
  Uri _endpoint(String path) {
    final basePath = baseUrl.path;
    final prefix = basePath.endsWith('/')
        ? basePath.substring(0, basePath.length - 1)
        : basePath;
    return baseUrl.replace(path: '$prefix/$path');
  }

  /// Every line of every page of the set of width [width], in one zip.
  Uri zipUrl(int width) =>
      _endpoint('${PageAssetCache.hostPrefix}/zips/lines_$width.zip');

  /// Where the words are, for the set of width [width].
  Uri lineInfoUrl(int width) => _endpoint(
    '${PageAssetCache.hostPrefix}/databases/lineinfo/lineinfo_$width.zip',
  );

  /// Only the lines that changed in image version [version].
  Uri patchUrl(int width, int version) => _endpoint(
    '${PageAssetCache.hostPrefix}/patches/v$version/'
    'patch_lines_${width}_v$version.zip',
  );

  /// One line image — the repair path for a line that is missing or damaged.
  /// [line] is its grid row, 1 … 15 (the file's own name).
  Uri lineUrl(int width, int page, int line) =>
      _endpoint('${PageAssetCache.hostPrefix}/lines_$width/$page/$line.png');

  /// The whole-page Madani set of width [width], in one zip.
  Uri imagesZipUrl(int width) =>
      _endpoint('${PageImageSet.hostPrefix}/zips/images_$width.zip');

  /// Where the words are, for that set.
  Uri ayahInfoUrl(int width) => _endpoint(
    '${PageImageSet.hostPrefix}/databases/ayahinfo/ayahinfo_$width.zip',
  );

  /// One page of that set — a preview, or the repair of one damaged page.
  Uri pageImageUrl(int width, int page) => _endpoint(
    '${PageImageSet.hostPrefix}/$width/'
    'page${page.toString().padLeft(3, '0')}.png',
  );

  // ---- one file ---------------------------------------------------------- #

  /// The bytes of one line image, or throws [QuranImageException].
  Future<Uint8List> fetchLine(int width, int page, int line) =>
      _fetchBytes(lineUrl(width, page, line));

  /// The bytes of one page of the whole-page set, or throws
  /// [QuranImageException].
  Future<Uint8List> fetchPageImage(int width, int page) =>
      _fetchBytes(pageImageUrl(width, page));

  Future<Uint8List> _fetchBytes(Uri url) async {
    final response = await _get(url);
    if (response.statusCode != 200) throw _statusException(url, response);
    if (response.bodyBytes.isEmpty) {
      throw QuranImageException('empty file from $url');
    }
    return response.bodyBytes;
  }

  /// The size in bytes of the file at [url], as the host declares it, or null
  /// when it does not say or cannot be reached — what a download offers to
  /// cost before it starts.
  Future<int?> sizeOf(Uri url) async {
    try {
      final response = await _client.head(url).timeout(_timeout);
      if (response.statusCode != 200) return null;
      return int.tryParse(response.headers['content-length'] ?? '');
    } on Object {
      return null;
    }
  }

  /// When the host last changed the file at [url] (its `Last-Modified`), or
  /// null when it does not say or cannot be reached — how a set on the device
  /// learns the host has published a new one at the same address.
  Future<DateTime?> lastModifiedOf(Uri url) async {
    try {
      final response = await _client.head(url).timeout(_timeout);
      if (response.statusCode != 200) return null;
      final header = response.headers['last-modified'];
      return header == null ? null : HttpDate.parse(header);
    } on Object {
      return null;
    }
  }

  // ---- a file, resumable -------------------------------------------------- #

  /// Downloads [url] to [target], resuming a partial `<target>.part`, and
  /// retrying up to [attempts] times. [onProgress] is `(bytesSoFar, total)`;
  /// total is 0 when the host does not say.
  ///
  /// Returns once [target] holds the complete file. Throws
  /// [QuranImageException] otherwise, leaving the `.part` for the next call to
  /// continue from — which is what makes a connection that keeps dropping
  /// still finish.
  ///
  /// [onTotal] is told the size of the whole file once the host has said it,
  /// before anything is written — Quran Android's free-space check. It may
  /// throw a `fatal` [QuranImageException] to refuse the download.
  Future<void> download(
    Uri url,
    File target, {
    void Function(int received, int total)? onProgress,
    Future<void> Function(int totalBytes)? onTotal,
    bool Function()? isCancelled,
  }) async {
    Object? last;
    for (var attempt = 0; attempt < attempts; attempt++) {
      if (attempt > 0) await Future<void>.delayed(retryWait);
      if (isCancelled?.call() ?? false) {
        throw const QuranImageException('download cancelled');
      }
      try {
        await _downloadOnce(url, target, onProgress, onTotal, isCancelled);
        return;
      } on QuranImageException catch (error) {
        last = error;
        // Nothing to retry at an address that has no file, or on a full disk.
        if (error.notFound || error.fatal) rethrow;
      } on Object catch (error) {
        last = error;
      }
    }
    if (last is QuranImageException) throw last;
    throw QuranImageException('could not download $url', cause: last);
  }

  Future<void> _downloadOnce(
    Uri url,
    File target,
    void Function(int received, int total)? onProgress,
    Future<void> Function(int totalBytes)? onTotal,
    bool Function()? isCancelled,
  ) async {
    await target.parent.create(recursive: true);
    final part = File('${target.path}.part');
    final have = await part.exists() ? await part.length() : 0;

    final request = http.Request('GET', url);
    if (have > 0) request.headers['Range'] = 'bytes=$have-';

    final response = await _client.send(request).timeout(_timeout);
    try {
      if (response.statusCode == 416) {
        // The .part is not a prefix of what the host holds (it changed, or the
        // .part is longer than it) — start the file again.
        await response.stream.drain<void>();
        if (await part.exists()) await part.delete();
        throw QuranImageException('stale partial download of $url');
      }
      if (response.statusCode == 404) {
        await response.stream.drain<void>();
        throw QuranImageException('$url not found', notFound: true);
      }
      if (response.statusCode != 200 && response.statusCode != 206) {
        await response.stream.drain<void>();
        throw QuranImageException(
          '$url responded with status ${response.statusCode}',
        );
      }

      // 206 continues the .part. A 200 to a Range request means the host
      // ignored it and is sending the whole file: appending that to the .part
      // would corrupt it, so start over.
      final resumed = response.statusCode == 206 && have > 0;
      final offset = resumed ? have : 0;
      final total = (response.contentLength ?? 0) + offset;
      if (onTotal != null && total > 0) {
        try {
          await onTotal(total);
        } on Object {
          // Not reading the body: let the connection go before leaving.
          await response.stream.listen((_) {}).cancel();
          rethrow;
        }
      }
      final sink = part.openWrite(
        mode: resumed ? FileMode.append : FileMode.write,
      );
      var received = offset;
      try {
        await for (final chunk in response.stream.timeout(_timeout)) {
          if (isCancelled?.call() ?? false) {
            throw const QuranImageException('download cancelled');
          }
          sink.add(chunk);
          received += chunk.length;
          onProgress?.call(received, total);
        }
      } finally {
        await sink.close();
      }

      if (total > 0 && received < total) {
        throw QuranImageException('$url ended after $received of $total bytes');
      }
      if (await target.exists()) await target.delete();
      await part.rename(target.path);
    } on TimeoutException catch (error) {
      throw QuranImageException('timed out downloading $url', cause: error);
    } on SocketException catch (error) {
      throw QuranImageException('could not reach $url', cause: error);
    } on http.ClientException catch (error) {
      throw QuranImageException('could not reach $url', cause: error);
    }
  }

  // ---- plumbing ---------------------------------------------------------- #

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
      notFound: response.statusCode == 404,
    );
  }

  void close() => _client.close();
}
