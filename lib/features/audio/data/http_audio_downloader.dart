import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../domain/audio_downloader.dart';

/// Raised when an ayah's audio could not be fetched from EveryAyah.com.
///
/// [GappedDownloadStrategy] catches any exception `download` throws and
/// treats it as that file's download having failed — this type exists so
/// the reason is legible in logs, not because any caller inspects it.
class AudioDownloadException implements Exception {
  final String message;
  final Object? cause;

  const AudioDownloadException(this.message, [this.cause]);

  @override
  String toString() => 'AudioDownloadException: $message';
}

/// [AudioDownloader] backed by a real HTTP GET — the only place in the app
/// that actually reaches EveryAyah.com over the network. Everything above
/// this (the download strategy, the queue, the player) works in terms of
/// reciters and local files, never a URL directly.
class HttpAudioDownloader
    implements
        AudioRangeDownloader,
        AbortableAudioDownloader,
        ProgressAudioDownloader {
  /// How long the server has to start answering.
  static const Duration defaultConnectTimeout = Duration(seconds: 20);

  /// How long the body may go without a byte arriving. Deliberately not a
  /// limit on the whole transfer: an ayah clip is tens of KB, but a gapless
  /// reciter's surah file is up to ~124 MB (Al-Baqarah), which no fixed limit
  /// suits — a whole-transfer limit of 20 s failed every large surah,
  /// silently, and left those reciters with nothing downloaded. Only a
  /// connection that has stopped delivering is given up on.
  static const Duration defaultIdleTimeout = Duration(seconds: 30);

  final http.Client Function() _newClient;
  http.Client _client;
  final Duration _connectTimeout;
  final Duration _idleTimeout;

  HttpAudioDownloader({
    http.Client? client,
    http.Client Function()? clientFactory,
    Duration connectTimeout = defaultConnectTimeout,
    Duration idleTimeout = defaultIdleTimeout,
  }) : this._(
         clientFactory ?? (client == null ? http.Client.new : () => client),
         connectTimeout,
         idleTimeout,
       );

  HttpAudioDownloader._(
    http.Client Function() newClient,
    Duration connectTimeout,
    Duration idleTimeout,
  ) : _newClient = newClient,
      _client = newClient(),
      _connectTimeout = connectTimeout,
      _idleTimeout = idleTimeout;

  /// Closes the connection pool under every download in flight — each then
  /// fails with [AudioDownloadException] — and opens a fresh one for the
  /// next.
  @override
  void abortInFlight() {
    final old = _client;
    _client = _newClient();
    old.close();
  }

  @override
  Future<Uint8List> download(Uri url) => _fetch(url);

  @override
  Future<Uint8List> downloadWithProgress(
    Uri url,
    void Function(int received, int? total) onBytes,
  ) => _fetch(url, onBytes: onBytes);

  @override
  Future<Uint8List> downloadRange(Uri url, int start, int end) async {
    final bytes = await _fetch(url, range: (start, end));
    // A server that ignores Range answers 200 with the whole file.
    final length = end - start + 1;
    if (bytes.length == length) return bytes;
    if (bytes.length > end) {
      return Uint8List.sublistView(bytes, start, end + 1);
    }
    throw AudioDownloadException(
      '$url gave ${bytes.length} bytes for range $start-$end',
    );
  }

  Future<Uint8List> _fetch(
    Uri url, {
    (int, int)? range,
    void Function(int received, int? total)? onBytes,
  }) async {
    final request = http.Request('GET', url);
    if (range != null) {
      request.headers['Range'] = 'bytes=${range.$1}-${range.$2}';
    }
    final http.StreamedResponse response;
    try {
      response = await _client.send(request).timeout(_connectTimeout);
    } on TimeoutException catch (error) {
      throw AudioDownloadException('timed out reaching $url', error);
    } catch (error) {
      throw AudioDownloadException('could not reach $url', error);
    }

    final okStatus =
        response.statusCode == 200 ||
        (range != null && response.statusCode == 206);
    if (!okStatus) {
      // Drained so the connection goes back to the pool.
      unawaited(response.stream.drain<void>().catchError((_) {}));
      throw AudioDownloadException(
        '$url responded with status ${response.statusCode}',
      );
    }

    final body = BytesBuilder(copy: false);
    try {
      await for (final chunk in response.stream.timeout(_idleTimeout)) {
        body.add(chunk);
        onBytes?.call(body.length, response.contentLength);
      }
    } on TimeoutException catch (error) {
      throw AudioDownloadException(
        'no data for ${_idleTimeout.inSeconds} s fetching $url '
        '(${body.length} bytes in)',
        error,
      );
    } catch (error) {
      throw AudioDownloadException('connection lost fetching $url', error);
    }

    final expected = response.contentLength;
    if (expected != null && body.length != expected) {
      throw AudioDownloadException(
        '$url ended after ${body.length} of $expected bytes',
      );
    }
    if (body.isEmpty) {
      throw AudioDownloadException('empty response from $url');
    }
    return body.takeBytes();
  }

  /// Releases the underlying HTTP connection pool. Nothing in this app calls
  /// this today — [HttpAudioDownloader] is an app-lifetime singleton, the
  /// same as [AudioPlaybackService] — but it exists for a test, or a future
  /// caller, that owns a shorter-lived instance.
  void close() => _client.close();
}
