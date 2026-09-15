import 'package:flutter/foundation.dart';

import '../../quran/domain/quran_metadata_repository.dart';
import '../../settings/data/app_settings.dart';
import '../domain/audio_download_failed_exception.dart';
import '../domain/audio_download_progress.dart';
import '../domain/audio_download_repository.dart';
import '../domain/audio_downloader.dart';
import '../domain/download_range.dart';
import '../domain/free_space_provider.dart';
import '../domain/playback_state.dart';
import '../domain/storage_checker.dart';
import 'audio_playback_service.dart';
import 'gapped_download_strategy.dart';
import 'playback_state_repository.dart';

/// Makes "press Play" mean "play — downloading first if this position's
/// audio isn't on disk yet, no further than [AppSettings.getDownloadAmount]
/// calls for." Until this existed, nothing in the app actually called
/// `GappedDownloadStrategy` in response to a play action — [playback] would
/// simply report [PlaybackState.stopped] with
/// `AudioPlaybackService.isCurrentAudioMissing` set, and go no further.
///
/// Every play action — the reader bar's [togglePlayPause]/[playCurrentPage]
/// and the ayah action toolbar's [playAyah]/[togglePlayPauseForAyah] — goes
/// through the one [_ensureDownloaded], so both ever show progress and gate
/// starting playback the same way, anchored at whichever position is
/// actually about to sound.
///
/// A `ChangeNotifier` publishing [progress]: null whenever nothing is
/// downloading, otherwise how far the run currently in flight has gotten —
/// what both the reader bar's and the ayah toolbar's own `PlayPauseButton`
/// show, since they share this one controller.
class AudioDownloadController extends ChangeNotifier {
  final AudioPlaybackService playback;
  final PlaybackStateRepository playbackState;
  final AppSettings appSettings;
  final QuranMetadataRepository quranMetadata;
  final AudioDownloader downloader;
  final FreeSpaceProvider freeSpaceProvider;
  final AudioDownloadRepository downloadRegistry;

  AudioDownloadController({
    required this.playback,
    required this.playbackState,
    required this.appSettings,
    required this.quranMetadata,
    required this.downloader,
    required this.freeSpaceProvider,
    required this.downloadRegistry,
  });

  AudioDownloadProgress? _progress;

  /// How far the run currently in flight has gotten, or null when nothing
  /// is downloading right now.
  AudioDownloadProgress? get progress => _progress;

  /// Guards a run so a second tap while one is already fetching this exact
  /// position's audio is a no-op rather than a competing run over the same
  /// files.
  bool _busy = false;

  /// What the reader bar's single play/pause button calls: pauses at once
  /// if something is already sounding — nothing to download for audio
  /// already loaded — otherwise ensures the current position's own
  /// [DownloadAmount] range is on disk before resuming or starting
  /// playback.
  Future<void> togglePlayPause() async {
    if (playback.state == PlaybackState.playing) {
      await playback.pause();
      return;
    }
    final queue = playback.queue;
    await _ensureDownloaded(queue.currentSurah, queue.currentAyah);
    await playbackState.togglePlayPause();
  }

  /// What the reader bar's Play/Pause button calls in practice — the
  /// "Reciter Menu -> Play" flow: behaves exactly like [togglePlayPause],
  /// except that starting play — from stopped, or from paused somewhere the
  /// reader has since turned away from — first jumps to [pageNumber]'s own
  /// first ayah. A reader who presses Play always hears the page in front of
  /// them, never wherever the queue happened to be left.
  ///
  /// Resuming a session paused on the very page still on screen is left
  /// alone: [pageNumber] matching where the queue already sits means there
  /// is nothing to jump for, so playback simply continues from exactly where
  /// it was paused, the same as [togglePlayPause] alone would.
  Future<void> playCurrentPage(int pageNumber) async {
    playbackState.enableFollowPage();
    if (playback.state != PlaybackState.playing) {
      final queue = playback.queue;
      final positionPage = quranMetadata.pageForAyah(
        queue.currentSurah,
        queue.currentAyah,
      );
      if (positionPage != pageNumber) {
        final page = quranMetadata.getPage(pageNumber);
        queue.playAt(page.startSurahId, page.startAyahNumber);
      }
    }
    await togglePlayPause();
  }

  /// What the ayah action toolbar's Play button calls: downloads [surah]/
  /// [ayah]'s own [DownloadAmount] range — the same amount [togglePlayPause]
  /// respects — then jumps straight to it.
  Future<void> playAyah(int surah, int ayah) async {
    await _ensureDownloaded(surah, ayah);
    await playbackState.playAyah(surah, ayah);
  }

  /// What the ayah action toolbar's Play/Pause button calls in practice —
  /// the same single control [togglePlayPause] is for the reader bar, just
  /// scoped to one specific ayah rather than "whatever the queue is on."
  ///
  /// Pauses if [surah]/[ayah] is the one actually sounding right now;
  /// resumes it in place, without restarting, if it is the one currently
  /// paused; otherwise behaves exactly like [playAyah] — downloads its
  /// [DownloadAmount] range, then jumps straight to its start.
  Future<void> togglePlayPauseForAyah(int surah, int ayah) async {
    final isThisAyah =
        playback.currentSurah == surah && playback.currentAyah == ayah;
    if (isThisAyah) {
      if (playback.state == PlaybackState.playing) {
        await playback.pause();
        return;
      }
      if (playback.state == PlaybackState.paused) {
        await _ensureDownloaded(surah, ayah);
        await playbackState.togglePlayPause();
        return;
      }
    }
    await playAyah(surah, ayah);
  }

  /// Downloads whatever [appSettings]'s current `DownloadAmount` calls for
  /// around [surah]/[ayah], for whichever reciter [playback] is currently
  /// configured for.
  ///
  /// A second call while one is already running is a no-op rather than a
  /// competing run over the same files — the first is already headed for
  /// the same [playAyah]/[togglePlayPause] its own caller is about to call
  /// once it finishes, so there is nothing for a second call to add.
  ///
  /// Throws [AudioDownloadFailedException] if a required file could not be
  /// fetched, or `StorageChecker`'s own `InsufficientStorageException` if
  /// the device does not have room — either way, nothing plays.
  Future<void> _ensureDownloaded(int surah, int ayah) {
    final range = DownloadRange.forAmount(
      appSettings.getDownloadAmount(),
      surah: surah,
      ayah: ayah,
      quranMetadata: quranMetadata,
    );
    return _download(
      startSurah: range.startSurah,
      startAyah: range.startAyah,
      endSurah: range.endSurah,
      endAyah: range.endAyah,
    );
  }

  /// Downloads every ayah in `[startSurah:startAyah, endSurah:endAyah]`,
  /// inclusive, for the active reciter — what Subac calls before a session so
  /// the whole chosen range is on disk up front rather than fetched a few
  /// ayahs at a time as playback catches up to each one. Shares the one
  /// [_download] path (and its [progress]/[_busy]/error handling) with every
  /// other play action.
  Future<void> ensureRangeDownloaded({
    required int startSurah,
    required int startAyah,
    required int endSurah,
    required int endAyah,
  }) => _download(
    startSurah: startSurah,
    startAyah: startAyah,
    endSurah: endSurah,
    endAyah: endAyah,
  );

  /// Ensures every file in an explicit ayah range is on disk, publishing
  /// [progress] while it works and throwing [AudioDownloadFailedException]
  /// (or `StorageChecker`'s `InsufficientStorageException`) if it cannot
  /// finish. A second call while one is already running is a no-op.
  Future<void> _download({
    required int startSurah,
    required int startAyah,
    required int endSurah,
    required int endAyah,
  }) async {
    if (_busy) return;
    _busy = true;
    final reciter = playback.queue.reciter;
    try {
      final directory = playback.queue.audioDirectory;
      final strategy = GappedDownloadStrategy(
        startSurah: startSurah,
        startAyah: startAyah,
        endSurah: endSurah,
        endAyah: endAyah,
        reciter: reciter,
        destinationDirectory: directory,
        downloader: downloader,
        quranMetadata: quranMetadata,
        storageChecker: StorageChecker(
          freeSpaceProvider: freeSpaceProvider,
          path: directory.path,
        ),
        downloadRegistry: downloadRegistry,
        onProgress: (completed, total) {
          _progress = AudioDownloadProgress(
            reciterId: reciter.id,
            completed: completed,
            total: total,
          );
          notifyListeners();
        },
      );

      // Nothing missing: skip straight through without ever publishing a
      // progress state, so playing already-downloaded audio never flashes
      // a download indicator on its way past.
      if (strategy.estimatedBytesRequired() == 0) {
        await strategy.downloadFiles();
        return;
      }

      // Published up front, at 0 of however many files this run needs,
      // rather than waiting for the first one to land — otherwise a reader
      // pressing Play would see nothing at all for however long that first
      // file takes to fetch.
      _progress = AudioDownloadProgress(
        reciterId: reciter.id,
        completed: 0,
        total: strategy.fileCount(),
      );
      notifyListeners();

      final ok = await strategy.downloadFiles();
      if (!ok) throw const AudioDownloadFailedException();
    } finally {
      _progress = null;
      _busy = false;
      notifyListeners();
    }
  }
}
