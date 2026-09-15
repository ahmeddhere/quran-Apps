import 'dart:typed_data';

/// Fetches raw audio bytes from a URL.
///
/// The only thing a [DownloadStrategy] knows about how bytes actually reach
/// the device — the app wires in a real HTTP-backed implementation; tests
/// hand it a fake that returns canned bytes or throws, with no network
/// involved.
abstract class AudioDownloader {
  Future<Uint8List> download(Uri url);
}
