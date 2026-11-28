import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/platform/download_keep_alive.dart';

/// Where the on-device recognition model lives and how it gets there.
///
/// The model (≈132 MB, INT8 ONNX) is too large to bundle, so it is downloaded
/// once, the first time the reader opens Hifz, and kept in the app's support
/// directory. Downloads go to a `.part` file and are verified against
/// [sha256] before being moved into place, so a cut connection never leaves a
/// half-written model that fails to load later.
///
/// The model is served by Apache on the same server as the Tafsiir audio, from
/// `/var/www/html/hifz/` (excluded from the quran-image proxy by
/// `ProxyPass /hifz/ !` in the site config). To point somewhere else:
///
/// ```
/// flutter run --dart-define=HIFZ_MODEL_URL=https://your-host/hifz/model.q8.onnx
/// ```
/// The model's licence (assets/hifz/MODEL_LICENSE.txt, NPL-1.1) allows
/// non-profit redistribution with attribution to Muno459 / Quran-Lab.
class HifzModelStore {
  static const String modelUrl = String.fromEnvironment(
    'HIFZ_MODEL_URL',
    defaultValue: 'https://212.47.78.160/hifz/model.q8.onnx',
  );

  /// Of `model.q8.onnx` from Muno459/fastconformer-quran-streaming
  /// (commit 75799ad). A different file is refused.
  static const String sha256 =
      '41b3757505f9f5bb85d8fb6e478c1ab9f64d6454203ea5f032ce99a1e955f099';
  static const int sizeBytes = 131957764;
  static const String _fileName = 'fastconformer_quran_streaming.q8.onnx';

  final http.Client _client;

  HifzModelStore({http.Client? client}) : _client = client ?? http.Client();

  bool get isConfigured => modelUrl.isNotEmpty;

  Future<File> modelFile() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, 'hifz', _fileName));
  }

  /// Whether a complete model is already on the device. Checks the size only;
  /// the full hash was verified when it was downloaded.
  Future<bool> isInstalled() async {
    final file = await modelFile();
    return file.existsSync() && await file.length() == sizeBytes;
  }

  /// How long the connection may go without a byte before the try is given
  /// up on — an idle limit, not a total one: the file takes minutes on a slow
  /// link while making steady progress.
  static const Duration idleTimeout = Duration(seconds: 30);

  /// Tries before giving up; each continues from what already arrived.
  static const int maxAttempts = 5;

  /// One download at a time, across every store: the launch-time [prefetch]
  /// and a Hifz/Subac screen each make their own store, and two downloads into
  /// the same `.part` would corrupt it. Static so a later caller joins.
  static Future<File>? _inFlight;

  /// Everyone waiting on [_inFlight] who wants progress — so a screen that
  /// joins the background download mid-way still shows its bar.
  static final Set<void Function(double)> _listeners = {};

  /// The last progress reported, handed to a caller who joins mid-way.
  static double? _lastProgress;

  /// Downloads and verifies the model, reporting progress in 0..1.
  ///
  /// Held as a foreground service (see [DownloadKeepAlive]) so it goes on
  /// with the app backgrounded. A dropped or stalled connection is retried
  /// from where the `.part` stopped, with a `Range` request, so 132 MB is not
  /// fetched again from the start — nor after the app is closed mid-way.
  Future<File> download({void Function(double progress)? onProgress}) {
    if (onProgress != null) {
      _listeners.add(onProgress);
      final last = _lastProgress;
      if (_inFlight != null && last != null) onProgress(last);
    }
    final run = _inFlight ??= DownloadKeepAlive.instance
        .track(
          'Downloading the Hifz model',
          (report) => _downloadWithRetries((fraction) {
            _lastProgress = fraction;
            report(fraction);
            for (final listener in _listeners.toList()) {
              listener(fraction);
            }
          }),
        )
        .whenComplete(() {
          _inFlight = null;
          _lastProgress = null;
        });
    return onProgress == null
        ? run
        : run.whenComplete(() => _listeners.remove(onProgress));
  }

  /// Fetches the model in the background if it is not on the device yet, so
  /// Hifz, Subac and Tasmee' find it ready instead of waiting on 132 MB the
  /// first time they are opened. Never throws: a failure is logged and left
  /// for the next launch, or for [download] when a screen needs the model.
  Future<void> prefetch() async {
    try {
      if (!isConfigured || await isInstalled()) return;
      await download();
      debugPrint('Hifz: model downloaded in the background');
    } on Object catch (error) {
      debugPrint('Hifz: background model download failed ($error)');
    }
  }

  Future<File> _downloadWithRetries(
    void Function(double progress) onProgress,
  ) async {
    if (!isConfigured) throw const HifzModelNotConfigured();
    final file = await modelFile();
    await file.parent.create(recursive: true);
    final part = File('${file.path}.part');
    for (var attempt = 1; ; attempt++) {
      try {
        await _fetchInto(part, onProgress);
        break;
      } on Object catch (error) {
        if (attempt >= maxAttempts) rethrow;
        debugPrint('Hifz: model download attempt $attempt failed ($error)');
        await Future<void>.delayed(Duration(seconds: 3 * attempt));
      }
    }
    if (!await _hashMatches(part)) {
      await part.delete();
      throw const HifzModelCorrupt();
    }
    if (file.existsSync()) await file.delete();
    return part.rename(file.path);
  }

  /// Fetches whatever [part] does not hold yet.
  Future<void> _fetchInto(
    File part,
    void Function(double progress) onProgress,
  ) async {
    var existing = part.existsSync() ? await part.length() : 0;
    if (existing > sizeBytes) {
      await part.delete();
      existing = 0;
    }
    if (existing == sizeBytes) return;
    final request = http.Request('GET', Uri.parse(modelUrl));
    if (existing > 0) request.headers['Range'] = 'bytes=$existing-';
    final response = await _client.send(request).timeout(idleTimeout);
    final resumed = response.statusCode == 206;
    if (response.statusCode == 416) {
      await response.stream.drain<void>();
      await part.delete();
      throw const HttpException('stale partial model discarded');
    }
    if (response.statusCode != 200 && !resumed) {
      await response.stream.drain<void>().catchError((_) {});
      throw HttpException(
        'HTTP ${response.statusCode}',
        uri: Uri.parse(modelUrl),
      );
    }
    // A 200 is the whole file: the server ignored the range.
    if (!resumed) existing = 0;
    final sink = part.openWrite(
      mode: resumed ? FileMode.append : FileMode.write,
    );
    var received = existing;
    try {
      await for (final chunk in response.stream.timeout(idleTimeout)) {
        sink.add(chunk);
        received += chunk.length;
        onProgress((received / sizeBytes).clamp(0.0, 1.0));
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    if (received != sizeBytes) {
      throw HttpException('model ended after $received of $sizeBytes bytes');
    }
  }

  /// Whether [part] is the published model — read back from disk, since a
  /// resumed download only streamed its later bytes.
  Future<bool> _hashMatches(File part) async {
    final digest = await crypto.sha256.bind(part.openRead()).first;
    return digest.toString() == sha256;
  }
}

class HifzModelNotConfigured implements Exception {
  const HifzModelNotConfigured();
}

class HifzModelCorrupt implements Exception {
  const HifzModelCorrupt();
}
