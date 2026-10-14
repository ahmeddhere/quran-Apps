import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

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

  /// Downloads and verifies the model, reporting progress in 0..1.
  Future<File> download({void Function(double progress)? onProgress}) async {
    if (!isConfigured) throw const HifzModelNotConfigured();
    final file = await modelFile();
    await file.parent.create(recursive: true);
    final part = File('${file.path}.part');

    final response = await _client.send(
      http.Request('GET', Uri.parse(modelUrl)),
    );
    if (response.statusCode != 200) {
      throw HttpException(
        'HTTP ${response.statusCode}',
        uri: Uri.parse(modelUrl),
      );
    }
    final total = response.contentLength ?? sizeBytes;
    final sink = part.openWrite();
    final hashSink = _DigestSink();
    final hasher = crypto.sha256.startChunkedConversion(hashSink);
    var received = 0;
    try {
      await for (final chunk in response.stream) {
        sink.add(chunk);
        hasher.add(chunk);
        received += chunk.length;
        onProgress?.call(total > 0 ? (received / total).clamp(0.0, 1.0) : 0);
      }
    } finally {
      await sink.close();
      hasher.close();
    }
    if (hashSink.value.toString() != sha256) {
      await part.delete();
      throw const HifzModelCorrupt();
    }
    if (file.existsSync()) await file.delete();
    return part.rename(file.path);
  }
}

class _DigestSink implements Sink<crypto.Digest> {
  late crypto.Digest value;

  @override
  void add(crypto.Digest data) => value = data;

  @override
  void close() {}
}

class HifzModelNotConfigured implements Exception {
  const HifzModelNotConfigured();
}

class HifzModelCorrupt implements Exception {
  const HifzModelCorrupt();
}
