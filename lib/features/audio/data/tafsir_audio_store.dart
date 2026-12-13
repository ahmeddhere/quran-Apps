import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../../core/audio/audio_format_policy.dart';
import '../../../core/platform/download_keep_alive.dart';
import 'tafsir_audio_config.dart';

/// Why a tafsir file could not be downloaded — specific enough for the reader
/// to know what to do about it, which a bare "could not download" is not.
enum TafsirDownloadFailure {
  /// The phone could not reach the network at all.
  noInternet,

  /// Reached the network, but the connection stalled for [TafsirAudioStore.
  /// idleTimeout] without delivering anything.
  tooSlow,

  /// The server refused the connection or answered with an error.
  serverUnavailable,

  /// The server is up but has no file by this name (404).
  notOnServer,

  /// The connection ended before the whole file arrived.
  interrupted,

  /// The phone ran out of storage while saving the file.
  noSpace,

  /// Anything else.
  unknown,
}

/// A tafsir download that failed, and why.
class TafsirDownloadException implements Exception {
  final TafsirDownloadFailure reason;
  final Object? cause;

  const TafsirDownloadException(this.reason, [this.cause]);

  @override
  String toString() => 'TafsirDownloadException: ${reason.name} ($cause)';
}

/// A tafsir download stopped because its caller asked it to — not a failure,
/// so it carries no [TafsirDownloadFailure] and nothing is shown for it.
class TafsirDownloadCancelled implements Exception {
  const TafsirDownloadCancelled();

  @override
  String toString() => 'TafsirDownloadCancelled';
}

/// Sheekh Abdiqani Cayni's tafsir files on this device.
///
/// One complete file per hizb, downloaded whole and kept — never a per-ayah
/// clip, because one file carries the tafsir of fifty-odd ayahs and every
/// segment inside it is reached by seeking, not by a separate download.
///
/// Lives in app-private storage under the same support directory the
/// recitation audio root sits in, so it is removed with the app and never
/// appears in the device's media gallery.
class TafsirAudioStore {
  /// How long the connection may go without delivering a single byte before
  /// the download is abandoned.
  ///
  /// An idle limit, not a total one: each file is ~50 MB and a slow mobile
  /// link can take minutes to fetch it while making steady progress the whole
  /// time. `HttpAudioDownloader`'s 20-second total limit — right for
  /// recitation's tens-of-KB clips — would fail every one of these.
  static const Duration idleTimeout = Duration(seconds: 30);

  /// Tries per file before giving up; a run through a tunnel or a Wi-Fi
  /// handover loses a few connections but not eight in a row.
  final int maxAttempts;

  final Directory directory;
  final http.Client _client;

  /// Where on the server a file name is fetched from, in the order to try.
  /// [TafsirAudioConfig.urlsFor] unless the store was built with its own —
  /// the Hadith reader keeps one store per book (see `HadithAudioController`),
  /// whose files are named and hosted differently.
  final List<Uri> Function(String fileName) _urlsFor;

  /// Pause before a retry, growing with the attempt number (3 s, 6 s, … 30 s).
  final Duration retryBackoff;

  TafsirAudioStore({
    required this.directory,
    http.Client? client,
    TafsirAudioConfig? config,
    List<Uri> Function(String fileName)? urlsFor,
    this.retryBackoff = const Duration(seconds: 3),
    this.maxAttempts = 8,
  }) : _client = client ?? http.Client(),
       _urlsFor = urlsFor ?? (config ?? TafsirAudioConfig.dev).urlsFor;

  /// In-flight downloads, keyed by file name, so two ayahs of the same file
  /// asked for at once — a fast Stop/Tafsiir/Tafsiir again — share one request
  /// instead of racing to write the same path twice.
  final Map<String, Future<String>> _inFlight = {};

  /// Where [fileName] lives (or would live) locally.
  File fileFor(String fileName) =>
      File(p.join(directory.path, p.basename(fileName)));

  /// Whether [fileName] is already downloaded and usable.
  ///
  /// A zero-byte file counts as absent: nothing here ever writes one (see
  /// [ensureDownloaded]), but a file truncated by a device running out of space
  /// mid-write would be unplayable, and treating it as missing is what makes it
  /// re-downloadable instead of permanently broken.
  Future<bool> isDownloaded(String fileName) async {
    final file = fileFor(fileName);
    if (!await file.exists()) return false;
    return await file.length() > 0;
  }

  /// The local path of [fileName], downloading the complete file first if it is
  /// not already cached.
  ///
  /// Written to a `.part` file and renamed into place only once the whole body
  /// has been flushed, the way [PageAssetCache] writes a rendered page: a
  /// failed or interrupted download leaves at most a `.part` behind, never a
  /// half file at the real path that later runs would trust and play. The
  /// `.part` is deleted on failure and the exception is rethrown, so the caller
  /// can report it and a later attempt starts clean.
  ///
  /// [onProgress] is called with the bytes received so far and the total the
  /// server announced (null if it announced none) as the body arrives — what
  /// drives the same ring around Play that a recitation download shows. A
  /// caller that joins a download already in flight gets no progress of its
  /// own; the one that started it does.
  ///
  /// [isCancelled] is asked as each chunk arrives; once it answers true the
  /// download stops, its `.part` is removed and [TafsirDownloadCancelled] is
  /// thrown. Like [onProgress] it belongs to the caller that started the
  /// download — one that joins it in flight cannot stop it.
  ///
  /// [keepAliveLabel], when given, holds a download this call starts as a
  /// foreground service (see [DownloadKeepAlive]) under that label, so Play
  /// pressed just before the reader leaves the app still fetches its file. A
  /// file already on disk, or one joined in flight, starts none.
  Future<String> ensureDownloaded(
    String fileName, {
    void Function(int received, int? total)? onProgress,
    bool Function()? isCancelled,
    String? keepAliveLabel,
  }) async {
    final file = fileFor(fileName);
    if (await isDownloaded(fileName)) return file.path;

    final joined = _inFlight[fileName];
    if (joined != null) return joined;
    Future<String> start([void Function(double?)? report]) => _download(
      fileName,
      file,
      report == null
          ? onProgress
          : (received, total) {
              report(total == null || total <= 0 ? null : received / total);
              onProgress?.call(received, total);
            },
      isCancelled,
    );
    // A block body, not `() => _inFlight.remove(fileName)`: `remove` returns
    // the removed value — this very future — and `whenComplete` waits on any
    // future its callback returns, so the arrow form waits on itself forever.
    return _inFlight[fileName] =
        (keepAliveLabel == null
                ? start()
                : DownloadKeepAlive.instance.track(keepAliveLabel, start))
            .whenComplete(() {
              _inFlight.remove(fileName);
            });
  }

  /// Whether [fileName] is being downloaded right now, by any caller.
  bool isDownloading(String fileName) => _inFlight.containsKey(fileName);

  /// The size on disk of [fileName], or 0 when it is not downloaded.
  Future<int> sizeOf(String fileName) async {
    final file = fileFor(fileName);
    return await file.exists() ? file.length() : 0;
  }

  /// The name of every whole file in [directory] — never a `.part`, nor an
  /// empty file (see [isDownloaded]).
  Future<Set<String>> downloadedFileNames() async {
    if (!await directory.exists()) return {};
    final names = <String>{};
    await for (final entity in directory.list()) {
      if (entity is! File ||
          entity.path.endsWith('.part') ||
          entity.path.endsWith('.part.src')) {
        continue;
      }
      if (await entity.length() > 0) names.add(p.basename(entity.path));
    }
    return names;
  }

  /// Deletes the downloaded copy of [fileName], if there is one.
  ///
  /// A file still downloading is left alone: its `.part` belongs to the
  /// download, which renames it into place when it finishes.
  Future<void> delete(String fileName) async {
    if (isDownloading(fileName)) return;
    final file = fileFor(fileName);
    if (await file.exists()) await file.delete();
  }

  /// Deletes every file in [directory] that is not one of [keep], returning how
  /// many went — audio a newer timing set no longer names (the first set's
  /// per-hizb files were renamed on the server, and each is ~55 MB), and any
  /// `.part` left by a download the app was closed during.
  ///
  /// A `.part` belonging to a download still in flight is left alone.
  Future<int> pruneExcept(Set<String> keep) async {
    if (!await directory.exists()) return 0;
    var removed = 0;
    await for (final entity in directory.list()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (keep.contains(name)) continue;
      // Downloaded before the files were renamed with underscores: the same
      // recording, so it is moved to its new name rather than thrown away and
      // fetched again (~55 MB each).
      final renamed = name.replaceAll(' ', '_');
      if (renamed != name && keep.contains(renamed)) {
        final target = File(p.join(directory.path, renamed));
        try {
          if (!await target.exists()) await entity.rename(target.path);
          continue;
        } on FileSystemException catch (error) {
          debugPrint('TafsirAudioStore: could not rename $name ($error)');
        }
      }
      if (name.endsWith('.part') &&
          _inFlight.containsKey(name.substring(0, name.length - 5))) {
        continue;
      }
      if (name.endsWith('.part.src') &&
          _inFlight.containsKey(name.substring(0, name.length - 9))) {
        continue;
      }
      try {
        await entity.delete();
        removed++;
      } on FileSystemException catch (error) {
        debugPrint('TafsirAudioStore: could not remove $name ($error)');
      }
    }
    return removed;
  }

  /// Runs [_attempt] until the file is whole, resuming from the `.part` each
  /// time: a dropped connection, a stall or a server hiccup does not throw
  /// away what already arrived (these files are ~56 MB) — the next attempt
  /// asks for the rest with a `Range` header, after a growing pause. Gives up
  /// after [maxAttempts], leaving the `.part` for a later call to continue.
  /// A failure that retrying cannot fix (404, no space) or a cancel removes
  /// the `.part`, so nothing is left to be mistaken for a cached file.
  Future<String> _download(
    String fileName,
    File file,
    void Function(int received, int? total)? onProgress,
    bool Function()? isCancelled,
  ) async {
    await directory.create(recursive: true);
    final part = File('${file.path}.part');
    for (var attempt = 1; ; attempt++) {
      try {
        return await _attempt(fileName, file, part, onProgress, isCancelled);
      } catch (error) {
        final failure = error is TafsirDownloadException
            ? error
            : error is TafsirDownloadCancelled
            ? null
            : TafsirDownloadException(_classify(error), error);
        final retryable =
            failure != null &&
            attempt < maxAttempts &&
            _isRetryable(failure.reason);
        if (!retryable) {
          if (!(failure != null && _isRetryable(failure.reason))) {
            await _discardPart(part);
          }
          if (failure == null) rethrow;
          throw failure;
        }
        debugPrint(
          'TafsirAudioStore: $fileName attempt $attempt failed '
          '(${failure.reason.name}), retrying',
        );
        await Future<void>.delayed(retryBackoff * attempt.clamp(1, 10));
        if (isCancelled?.call() ?? false) {
          await _discardPart(part);
          throw const TafsirDownloadCancelled();
        }
      }
    }
  }

  /// Removes a `.part` and the note of which URL it came from.
  static Future<void> _discardPart(File part) async {
    for (final f in [part, File('${part.path}.src')]) {
      if (await f.exists()) await f.delete();
    }
  }

  static bool _isRetryable(TafsirDownloadFailure reason) =>
      reason == TafsirDownloadFailure.noInternet ||
      reason == TafsirDownloadFailure.tooSlow ||
      reason == TafsirDownloadFailure.serverUnavailable ||
      reason == TafsirDownloadFailure.interrupted;

  /// One try at fetching what [part] does not hold yet. Streams the body
  /// straight to disk rather than holding ~50 MB in memory, and only trusts it
  /// once the byte count matches what the server promised: a connection that
  /// drops midway can end the stream cleanly, and without this check a
  /// truncated file would be renamed into place as if complete.
  Future<String> _attempt(
    String fileName,
    File file,
    File part,
    void Function(int received, int? total)? onProgress,
    bool Function()? isCancelled,
  ) async {
    var existing = await part.exists() ? await part.length() : 0;
    // Which URL (so which format) the `.part` came from: a resume must ask
    // that same file for the rest, never append Opus bytes to an MP3 start.
    // A `.part` from before formats were chosen came from the declared name.
    final source = File('${part.path}.src');
    Uri? resumeFrom;
    if (existing > 0) {
      resumeFrom = await source.exists()
          ? Uri.tryParse(await source.readAsString())
          : _urlsFor(fileName).first;
    }
    final (url, response) = await _request(
      fileName,
      rangeFrom: existing > 0 ? existing : null,
      resumeFrom: resumeFrom,
    );
    if (response.statusCode == 416 ||
        (resumeFrom != null && response.statusCode == 404)) {
      // The `.part` is longer than the file, or its file is gone: start over.
      await response.stream.drain<void>();
      await _discardPart(part);
      throw const TafsirDownloadException(
        TafsirDownloadFailure.interrupted,
        'stale partial download discarded',
      );
    }
    final resumed = response.statusCode == 206;
    if (response.statusCode != 200 && !resumed) {
      throw TafsirDownloadException(
        response.statusCode == 404
            ? TafsirDownloadFailure.notOnServer
            : TafsirDownloadFailure.serverUnavailable,
        '$url responded with status ${response.statusCode}',
      );
    }
    // A 200 answers the whole file even if a range was asked for: the server
    // does not support resuming, so what was on disk is overwritten.
    if (!resumed) {
      existing = 0;
      await source.writeAsString(url.toString());
    }

    final expected = response.contentLength == null
        ? null
        : response.contentLength! + existing;
    final sink = part.openWrite(
      mode: resumed ? FileMode.append : FileMode.write,
    );
    var received = existing;
    try {
      await for (final chunk in response.stream.timeout(idleTimeout)) {
        if (isCancelled?.call() ?? false) {
          throw const TafsirDownloadCancelled();
        }
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(received, expected);
      }
      await sink.flush();
    } finally {
      await sink.close();
    }

    if (received == 0 || (expected != null && received != expected)) {
      throw TafsirDownloadException(
        TafsirDownloadFailure.interrupted,
        'incomplete download of $url: $received of ${expected ?? '?'} bytes',
      );
    }
    await part.rename(file.path);
    if (await source.exists()) await source.delete();
    debugPrint(
      'TafsirAudioStore: downloaded $fileName as '
      '.${AudioFormatPolicy.extensionOf(url)} ($received B)',
    );
    return file.path;
  }

  /// Asks for [fileName] under each of its names in turn — Opus first, then
  /// the declared format, then other formats ([AudioFormatPolicy.candidatesFor]
  /// over [TafsirAudioConfig.urlsFor]) — moving to the next only when the
  /// server says it has no such file; any other answer, success or failure,
  /// is the one to act on. A resume ([resumeFrom]) asks only the file the
  /// `.part` came from.
  Future<(Uri, http.StreamedResponse)> _request(
    String fileName, {
    int? rangeFrom,
    Uri? resumeFrom,
  }) async {
    final urls = resumeFrom != null
        ? [resumeFrom]
        : AudioFormatPolicy.candidatesFor(_urlsFor(fileName));
    for (var i = 0; ; i++) {
      final url = urls[i];
      final response = await _client
          .send(
            http.Request('GET', url)
              ..headers.addAll({
                if (rangeFrom != null) 'Range': 'bytes=$rangeFrom-',
              }),
          )
          .timeout(idleTimeout);
      AudioFormatPolicy.record(url, response.statusCode);
      if (response.statusCode == 404 && i < urls.length - 1) {
        // Drain the 404's body so its connection can be reused.
        await response.stream.drain<void>();
        debugPrint('TafsirAudioStore: 404 for $url, trying ${urls[i + 1]}');
        continue;
      }
      return (url, response);
    }
  }

  /// Sorts a low-level failure into what it means for the reader.
  ///
  /// `package:http` reports connection problems as a [http.ClientException]
  /// carrying the socket's own message, so the wording is what tells "your
  /// phone is offline" (no route, no lookup) from "the server is down"
  /// (refused, reset).
  static TafsirDownloadFailure _classify(Object error) {
    if (error is TimeoutException) return TafsirDownloadFailure.tooSlow;
    if (error is FileSystemException) {
      // ENOSPC: 28 on Linux/Android.
      return error.osError?.errorCode == 28
          ? TafsirDownloadFailure.noSpace
          : TafsirDownloadFailure.unknown;
    }
    if (error is SocketException || error is http.ClientException) {
      final text = error.toString().toLowerCase();
      if (text.contains('refused') || text.contains('reset')) {
        return TafsirDownloadFailure.serverUnavailable;
      }
      if (text.contains('closed') || text.contains('connection terminated')) {
        return TafsirDownloadFailure.interrupted;
      }
      return TafsirDownloadFailure.noInternet;
    }
    return TafsirDownloadFailure.unknown;
  }
}
