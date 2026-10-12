/// Thrown when [AudioDownloadController.cancelDownload] stops a run before
/// it finished — deliberately distinct from [AudioDownloadFailedException]
/// so a caller can tell "the reader chose to stop this" apart from "this
/// failed" and skip showing an error for the former.
class AudioDownloadCancelledException implements Exception {
  const AudioDownloadCancelledException();

  @override
  String toString() => 'AudioDownloadCancelledException: download cancelled';
}
