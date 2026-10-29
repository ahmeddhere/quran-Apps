import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/platform/download_keep_alive.dart';
import '../../quran/domain/quran_metadata_repository.dart';
import '../../settings/data/app_settings.dart';
import '../domain/audio_download_cancelled_exception.dart';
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

  /// Set by [cancelDownload] and polled by the run currently in flight (see
  /// [_download]) between files — there is no way to interrupt a single file
  /// already mid-transfer, so a cancelled run still finishes whichever file
  /// it was on before stopping.
  bool _cancelRequested = false;

  /// Stops the run currently in flight, if any — what a "Cancel" action next
  /// to a download's progress calls. [_download] surfaces this as
  /// [AudioDownloadCancelledException] rather than
  /// [AudioDownloadFailedException], so a caller can tell the reader chose
  /// to stop apart from a genuine failure and skip showing an error for it.
  /// A no-op when nothing is downloading.
  ///
  /// A downloader that can ([AbortableAudioDownloader]) also drops the file
  /// already in flight, instead of letting it finish first — a gapless
  /// reciter's surah file can be over 100 MB.
  void cancelDownload() {
    if (!_busy) return;
    _cancelRequested = true;
    final downloader = this.downloader;
    if (downloader is AbortableAudioDownloader) downloader.abortInFlight();
  }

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
    if (!await _downloadForPlayback(queue.currentSurah, queue.currentAyah)) {
      return;
    }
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

  /// Bumped by [switchReciter], so a play still downloading for the reciter
  /// left behind neither stops the session nor starts once it unwinds.
  int _playRun = 0;

  /// Switches reciter through [select] without closing the player: a session
  /// playing, paused or downloading carries on at the ayah it was on, in the
  /// new reciter's voice — his audio downloaded there first, to the Download
  /// amount, as for any Play. With nothing live, it only switches.
  ///
  /// [select] must switch with `keepSessionOpen: true` (see
  /// `ReciterSelectionController.selectReciter`), or the session stops.
  Future<void> switchReciter(Future<void> Function() select) async {
    final surah = playback.currentSurah;
    final ayah = playback.currentAyah;
    if (playback.state == PlaybackState.stopped ||
        surah == null ||
        ayah == null) {
      return select();
    }
    _playRun++;
    // The old reciter's files are no use now; wait for that run to let go.
    cancelDownload();
    while (_busy) {
      await _runFinished?.future;
    }
    await select();
    // Stop was pressed meanwhile.
    if (playback.state != PlaybackState.preparing) return;
    await playAyah(surah, ayah);
  }

  /// What the ayah action toolbar's Play button calls: downloads [surah]/
  /// [ayah]'s own [DownloadAmount] range — the same amount [togglePlayPause]
  /// respects — then jumps straight to it.
  Future<void> playAyah(int surah, int ayah) async {
    if (!await _downloadForPlayback(surah, ayah)) return;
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
        if (!await _downloadForPlayback(surah, ayah)) return;
        await playbackState.togglePlayPause();
        return;
      }
    }
    await playAyah(surah, ayah);
  }

  /// Downloads the audio a play action is about to start, with the player
  /// shown as preparing meanwhile so the reader has controls — and a Stop
  /// button — during the download. Returns false when the reader stopped
  /// playback while it ran (the state is no longer preparing), in which case
  /// the caller must not start playing. A failed download rethrows after
  /// returning the state to stopped.
  Future<bool> _downloadForPlayback(int surah, int ayah) async {
    // A run is already fetching for an earlier tap: that tap is headed for
    // the same playback, so this one must not restart or stop it.
    if (_busy) return false;
    final run = _playRun;
    playback.beginPreparing(surah: surah, ayah: ayah);
    try {
      await _ensureDownloaded(surah, ayah);
    } catch (_) {
      // A reciter switched since (see [switchReciter]) owns the session now.
      if (run == _playRun && playback.state == PlaybackState.preparing) {
        await playback.stop();
      }
      rethrow;
    }
    if (run != _playRun || playback.state != PlaybackState.preparing) {
      return false;
    }
    // `play()` ignores preparing; hand it a stopped session to start from.
    await playback.stop();
    return true;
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
  ///
  /// Unlike a play action, never a no-op while another run is in flight: it
  /// waits for that run to end and then fetches its own range, so a session
  /// never starts with part of its range missing.
  Future<void> ensureRangeDownloaded({
    required int startSurah,
    required int startAyah,
    required int endSurah,
    required int endAyah,
  }) async {
    while (_busy) {
      await _runFinished?.future;
    }
    await _download(
      startSurah: startSurah,
      startAyah: startAyah,
      endSurah: endSurah,
      endAyah: endAyah,
    );
  }

  /// Completes when the run currently in flight ends, however it ends.
  Completer<void>? _runFinished;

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
    _runFinished = Completer<void>();
    _cancelRequested = false;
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
        // What a gapless reciter's ayahs are cut out of their surah files by.
        timings: playback.queue.timings,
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
        isCancelled: () => _cancelRequested,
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

      // Held as a foreground service so the run survives the app being
      // backgrounded; already-fetched files are skipped if it is ever re-run.
      final ok = await DownloadKeepAlive.instance.track(
        'Downloading recitation',
        (report) {
          void onChange() {
            final p = _progress;
            report(p == null || p.total == 0 ? null : p.completed / p.total);
          }

          addListener(onChange);
          return strategy.downloadFiles().whenComplete(
            () => removeListener(onChange),
          );
        },
      );
      if (!ok) {
        if (_cancelRequested) throw const AudioDownloadCancelledException();
        throw const AudioDownloadFailedException();
      }
    } finally {
      _progress = null;
      _busy = false;
      _cancelRequested = false;
      _runFinished?.complete();
      _runFinished = null;
      notifyListeners();
    }
  }
}
