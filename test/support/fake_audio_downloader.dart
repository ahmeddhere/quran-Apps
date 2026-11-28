import 'dart:typed_data';

import 'package:quran_app/features/audio/domain/audio_downloader.dart';

/// In-memory [AudioDownloader] — no network involved.
///
/// Records every URL it was asked to fetch, in call order, so a test can
/// assert both which URLs a download run generated and which files it
/// skipped because they already existed locally.
class FakeAudioDownloader implements AudioDownloader {
  final List<Uri> calledUrls = [];

  /// URLs (by string) that should fail instead of returning bytes. Mutable
  /// so a test can simulate a connection recovering between a failed run
  /// and a retry, without swapping out the downloader instance a widget
  /// tree already holds a reference to.
  Set<String> failingUrls;

  /// URLs (by string) that fail this many more times before they succeed —
  /// a connection that drops once and comes back.
  final Map<String, int> flakyUrls;

  FakeAudioDownloader({this.failingUrls = const {}, Map<String, int>? flakyUrls})
    : flakyUrls = flakyUrls ?? {};

  @override
  Future<Uint8List> download(Uri url) async {
    calledUrls.add(url);
    final flaky = flakyUrls[url.toString()] ?? 0;
    if (flaky > 0) {
      flakyUrls[url.toString()] = flaky - 1;
      throw Exception('simulated dropped connection for $url');
    }
    if (failingUrls.contains(url.toString())) {
      throw Exception('simulated download failure for $url');
    }
    return Uint8List.fromList(url.toString().codeUnits);
  }
}
