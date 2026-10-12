import '../../../l10n/l10n.dart';
import '../data/tafsir_audio_store.dart';
import '../data/tafsir_playback_controller.dart';
import '../domain/audio_download_failed_exception.dart';
import '../domain/insufficient_storage_exception.dart';

/// A short, user-facing message for a failure [AudioDownloadController]
/// raised while ensuring audio was downloaded — what every Play action's
/// `catch` shows in a `SnackBar`, so the wording is the same everywhere a
/// download can fail rather than re-composed per call site.
String audioDownloadErrorMessage(AppLocalizations l10n, Object error) {
  if (error is InsufficientStorageException) {
    return l10n.audioInsufficientStorage(
      InsufficientStorageException.formatMegabytes(error.bytesNeeded),
      InsufficientStorageException.formatMegabytes(error.bytesAvailable),
    );
  }
  if (error is AudioDownloadFailedException) return l10n.audioDownloadFailed;
  return l10n.audioPlaybackFailed;
}

/// What the snack bar says when the Tafsiir for [surah]:[ayah] cannot be
/// played: the cause, and what to do about it — never a bare "could not
/// download", which leaves the reader guessing whether to check their
/// connection, wait, or free space.
String tafsirUnavailableMessage(
  AppLocalizations l10n,
  TafsirUnavailableException error, {
  required int surah,
  required int ayah,
}) => switch (error.downloadFailure) {
  null => l10n.tafsirNotAvailableYet(surah, ayah),
  final failure => tafsirDownloadFailureMessage(l10n, failure),
};

/// Why a Tafsiir file could not be downloaded, in the reader's words — shared
/// by the Tafsiir button and the Tafsiir downloads screen.
String tafsirDownloadFailureMessage(
  AppLocalizations l10n,
  TafsirDownloadFailure failure,
) => switch (failure) {
  TafsirDownloadFailure.noInternet => l10n.tafsirNoInternet,
  TafsirDownloadFailure.tooSlow => l10n.tafsirTooSlow,
  TafsirDownloadFailure.serverUnavailable => l10n.tafsirServerUnavailable,
  TafsirDownloadFailure.notOnServer => l10n.tafsirNotOnServer,
  TafsirDownloadFailure.interrupted => l10n.tafsirInterrupted,
  TafsirDownloadFailure.noSpace => l10n.tafsirNoSpace,
  TafsirDownloadFailure.unknown => l10n.tafsirDownloadFailed,
};
