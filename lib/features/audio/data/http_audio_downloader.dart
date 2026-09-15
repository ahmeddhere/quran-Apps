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
class HttpAudioDownloader implements AudioDownloader {
  /// Long enough for a slow mobile connection to fetch one ayah clip — these
  /// are small files (tens of KB) — short enough that one stalled request
  /// does not hang a whole download run indefinitely.
  static const Duration _timeout = Duration(seconds: 20);

  final http.Client _client;

  HttpAudioDownloader({http.Client? client})
    : _client = client ?? http.Client();

  @override
  Future<Uint8List> download(Uri url) async {
    final http.Response response;
    try {
      response = await _client.get(url).timeout(_timeout);
    } on TimeoutException catch (error) {
      throw AudioDownloadException('timed out fetching $url', error);
    } catch (error) {
      throw AudioDownloadException('could not reach $url', error);
    }

    if (response.statusCode != 200) {
      throw AudioDownloadException(
        '$url responded with status ${response.statusCode}',
      );
    }
    if (response.bodyBytes.isEmpty) {
      throw AudioDownloadException('empty response from $url');
    }

    return response.bodyBytes;
  }

  /// Releases the underlying HTTP connection pool. Nothing in this app calls
  /// this today — [HttpAudioDownloader] is an app-lifetime singleton, the
  /// same as [AudioPlaybackService] — but it exists for a test, or a future
  /// caller, that owns a shorter-lived instance.
  void close() => _client.close();
}
