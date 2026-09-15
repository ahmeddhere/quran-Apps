/// Thrown when a [DownloadStrategy] run reports failure — some required
/// file could not be fetched, most likely a network error (see
/// `HttpAudioDownloader`'s own `AudioDownloadException`, which this wraps
/// rather than exposes, since a caller here only needs to know the run as a
/// whole did not finish, not which file broke it).
class AudioDownloadFailedException implements Exception {
  const AudioDownloadFailedException();

  @override
  String toString() =>
      'AudioDownloadFailedException: could not download the required audio';
}
