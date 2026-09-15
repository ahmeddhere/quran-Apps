import 'dart:async';
import 'dart:typed_data';

import 'package:quran_app/features/audio/domain/audio_downloader.dart';

/// Wraps an [AudioDownloader], holding every call open until [release] is
/// called — for observing a download run mid-flight (a widget still showing
/// its progress state, a second call finding one already running) that a
/// synchronous fake gives no window to catch on its own.
class GatedAudioDownloader implements AudioDownloader {
  final AudioDownloader inner;
  final _gate = Completer<void>();

  GatedAudioDownloader(this.inner);

  void release() {
    if (!_gate.isCompleted) _gate.complete();
  }

  @override
  Future<Uint8List> download(Uri url) async {
    await _gate.future;
    return inner.download(url);
  }
}
