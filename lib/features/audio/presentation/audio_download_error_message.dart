import '../domain/audio_download_failed_exception.dart';
import '../domain/insufficient_storage_exception.dart';

/// A short, user-facing message for a failure [AudioDownloadController]
/// raised while ensuring audio was downloaded — what every Play action's
/// `catch` shows in a `SnackBar`, so the wording is the same everywhere a
/// download can fail rather than re-composed per call site.
String audioDownloadErrorMessage(Object error) {
  if (error is InsufficientStorageException) return error.message;
  if (error is AudioDownloadFailedException) {
    return "Couldn't download the audio — check your connection and try again.";
  }
  return 'Something went wrong playing this audio.';
}
