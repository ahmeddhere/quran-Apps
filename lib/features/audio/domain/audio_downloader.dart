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

/// An [AudioDownloader] that can also fetch part of a file — what lets a
/// gapless reciter's surah file be taken one ayah at a time (see
/// `Mp3Layout`). Kept apart so a downloader without it still works: a
/// strategy then fetches whole files, as it always did.
/// An [AudioDownloader] that can drop whatever it is fetching right now —
/// what Stop calls, so a 124 MB surah file does not keep downloading after
/// the reader has stopped.
abstract class AbortableAudioDownloader implements AudioDownloader {
  /// Fails every download in flight; later ones run as normal.
  void abortInFlight();
}

/// An [AudioDownloader] that can say how far a fetch has got — what lets a
/// gapless reciter's surah, one file of up to ~124 MB, show its progress as it
/// arrives instead of sitting at 0 until the whole of it is in.
abstract class ProgressAudioDownloader implements AudioDownloader {
  /// [download], calling [onBytes] as bytes arrive with how many are in so
  /// far and the whole length — null when the server does not say.
  Future<Uint8List> downloadWithProgress(
    Uri url,
    void Function(int received, int? total) onBytes,
  );
}

abstract class AudioRangeDownloader implements AudioDownloader {
  /// Bytes [start] to [end], inclusive, of the file at [url].
  Future<Uint8List> downloadRange(Uri url, int start, int end);
}
