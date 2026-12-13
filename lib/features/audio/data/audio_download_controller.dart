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
import 'audio_queue.dart';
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
  }) {
    playback.addListener(_onPlaybackChanged);
  }

  @override
  void dispose() {
    playback.removeListener(_onPlaybackChanged);
    super.dispose();
  }

  // ---- continuous playback ------------------------------------------------

  /// How many pages past the one sounding are fetched in the background.
  static const int _lookaheadPages = 3;

  /// How long after a failed look-ahead before it is tried again.
  static const Duration _prefetchRetryAfter = Duration(seconds: 30);

  /// True from a play started here until the reader stops: the session is
  /// meant to run on through every page, so reaching audio that is not on disk
  /// means "fetch it and carry on", not "stop".
  bool _continuous = false;

  /// The page whose look-ahead window has been fetched (or found cached), and
  /// the queue it was fetched for — a reciter switch replaces the queue.
  int? _prefetchedFor;
  AudioQueue? _prefetchQueue;
  DateTime? _prefetchRetryAt;
  bool _prefetching = false;
  bool _prefetchCancel = false;
  Completer<void>? _prefetchFinished;
  bool _continuing = false;

  void _onPlaybackChanged() {
    // Subac / Macalin clips and tafsir segments drive the player their own way.
    if (playback.isPlayingSingleAyah || playback.isPlayingSegment) return;
    switch (playback.state) {
      case PlaybackState.playing:
        try {
          _maybePrefetch();
        } on Object catch (error) {
          // A look-ahead must never be able to break playback.
          debugPrint('AudioDownloadController: look-ahead skipped: $error');
        }
      case PlaybackState.stopped:
        if (playback.isCurrentAudioMissing) {
          // The queue ran into an ayah that is not on disk: not a Stop.
          if (_continuous) unawaited(_continueAfterMissing());
        } else {
          // A Stop (or the end of the last page): the session is over.
          _continuous = false;
          unawaited(_stopPrefetch());
        }
      case PlaybackState.paused:
      case PlaybackState.preparing:
        break;
    }
  }

  /// Fetches the [_lookaheadPages] pages after the one now sounding, in the
  /// background, once per page. Files already on disk are skipped, and the
  /// last page of the session (or of the selected range) has nothing ahead.
  void _maybePrefetch() {
    if (_prefetching || _continuing || _busy) return;
    final retryAt = _prefetchRetryAt;
    if (retryAt != null && DateTime.now().isBefore(retryAt)) return;
    final surah = playback.currentSurah;
    final ayah = playback.currentAyah;
    if (surah == null || ayah == null) return;
    final queue = playback.queue;
    if (!identical(queue, _prefetchQueue)) _prefetchedFor = null;
    final page = quranMetadata.pageForAyah(surah, ayah);
    if (page == _prefetchedFor) return;
    final last = queue.rangeLast ?? queue.endAyah;
    final lastPage = quranMetadata.pageForAyah(last.surah, last.ayah);
    final through = [
      page + _lookaheadPages,
      lastPage,
      quranMetadata.getPages().length,
    ].reduce((a, b) => a < b ? a : b);
    if (through <= page) {
      _prefetchedFor = page;
      _prefetchQueue = queue;
      return;
    }
    unawaited(_prefetchPages(page, page + 1, through, queue));
  }

  Future<void> _prefetchPages(
    int page,
    int fromPage,
    int toPage,
    AudioQueue queue,
  ) async {
    _prefetching = true;
    _prefetchCancel = false;
    final finished = _prefetchFinished = Completer<void>();
    var done = false;
    try {
      final range = DownloadRange.pages(fromPage, toPage, quranMetadata);
      final directory = queue.audioDirectory;
      final strategy = GappedDownloadStrategy(
        startSurah: range.startSurah,
        startAyah: range.startAyah,
        endSurah: range.endSurah,
        endAyah: range.endAyah,
        reciter: queue.reciter,
        destinationDirectory: directory,
        downloader: downloader,
        quranMetadata: quranMetadata,
        storageChecker: StorageChecker(
          freeSpaceProvider: freeSpaceProvider,
          path: directory.path,
        ),
        downloadRegistry: downloadRegistry,
        isCancelled: () => _prefetchCancel,
      );
      if (strategy.estimatedBytesRequired() == 0) {
        done = true; // all cached already
      } else {
        done = await DownloadKeepAlive.instance.track(
          'Downloading recitation',
          (report) => strategy.downloadFiles(),
        );
      }
    } catch (error) {
      debugPrint(
        'AudioDownloadController: look-ahead of $fromPage-$toPage: $error',
      );
    } finally {
      if (done && !_prefetchCancel) {
        _prefetchedFor = page;
        _prefetchQueue = queue;
      } else if (!_prefetchCancel) {
        // Failed (offline, no space…): playback is untouched, and the page is
        // fetched on demand when reached; try the look-ahead again shortly.
        _prefetchRetryAt = DateTime.now().add(_prefetchRetryAfter);
      }
      _prefetching = false;
      _prefetchFinished = null;
      finished.complete();
    }
  }

  /// Calls off a look-ahead in flight and waits for it to let go of the files.
  Future<void> _stopPrefetch() async {
    if (!_prefetching) return;
    _prefetchCancel = true;
    final downloader = this.downloader;
    if (downloader is AbortableAudioDownloader) downloader.abortInFlight();
    await _prefetchFinished?.future;
  }

  /// The queue stopped on an ayah whose audio is not downloaded — the look-ahead
  /// was behind (slow link) or failed. Fetches it as for any Play, with the
  /// player shown preparing meanwhile, and carries on from there. If that fails
  /// the session stays stopped on that ayah; pressing Play retries it and shows
  /// the reason.
  Future<void> _continueAfterMissing() async {
    if (_continuing || _busy) return;
    _continuing = true;
    final surah = playback.queue.currentSurah;
    final ayah = playback.queue.currentAyah;
    try {
      await playAyah(surah, ayah);
    } catch (error) {
      _continuous = false;
      debugPrint(
        'AudioDownloadController: could not continue at $surah:$ayah: $error',
      );
    } finally {
      _continuing = false;
    }
  }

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
      // Stopped (the mini player's Stop) always starts over at the top of the
      // page; only a paused session on this very page is left to resume.
      if (playback.state == PlaybackState.stopped ||
          positionPage != pageNumber) {
        final page = quranMetadata.getPage(pageNumber);
        queue.playAt(page.startSurahId, page.startAyahNumber);
      }
    }
    await togglePlayPause();
  }

  // ---- "is it already on this phone?" -------------------------------------
  //
  // Asked by the UI before a Play, so a Play whose audio is missing can let
  // the reader pick the reciter first instead of fetching the current one's
  // files straight away. Nothing here downloads.

  /// True when a Play at [surah]:[ayah] would have to download: some file of
  /// its [DownloadAmount] range is not on disk for the active reciter.
  bool needsDownloadAt(int surah, int ayah) {
    final range = DownloadRange.forAmount(
      appSettings.getDownloadAmount(),
      surah: surah,
      ayah: ayah,
      quranMetadata: quranMetadata,
    );
    final queue = playback.queue;
    final strategy = GappedDownloadStrategy(
      startSurah: range.startSurah,
      startAyah: range.startAyah,
      endSurah: range.endSurah,
      endAyah: range.endAyah,
      reciter: queue.reciter,
      destinationDirectory: queue.audioDirectory,
      downloader: downloader,
      quranMetadata: quranMetadata,
    );
    return strategy.estimatedBytesRequired() > 0;
  }

  /// [needsDownloadAt] for what [playCurrentPage] ([pageNumber]) would start:
  /// false while something is sounding (Play only pauses then).
  bool needsDownloadForPage(int pageNumber) {
    if (playback.state == PlaybackState.playing) return false;
    final queue = playback.queue;
    final positionPage = quranMetadata.pageForAyah(
      queue.currentSurah,
      queue.currentAyah,
    );
    if (playback.state == PlaybackState.stopped || positionPage != pageNumber) {
      final page = quranMetadata.getPage(pageNumber);
      return needsDownloadAt(page.startSurahId, page.startAyahNumber);
    }
    return needsDownloadAt(queue.currentSurah, queue.currentAyah);
  }

  /// [needsDownloadAt] for what [togglePlayPauseForAyah] would start: false
  /// when that ayah is the one sounding (the tap only pauses it).
  bool needsDownloadForAyah(int surah, int ayah) {
    final isThisAyah =
        playback.currentSurah == surah && playback.currentAyah == ayah;
    if (isThisAyah && playback.state == PlaybackState.playing) return false;
    return needsDownloadAt(surah, ayah);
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
    if (_prefetching) await _stopPrefetch();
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
    // From here the session runs on through the pages until Stop; set after
    // the stop above, which the playback listener reads as the end of one.
    _continuous = true;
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
    // A background look-ahead gives way: it would be fetching the same files.
    // Only awaited when one is running: awaiting always would yield before
    // [_busy] is set, and a second tap could slip in.
    if (_prefetching) await _stopPrefetch();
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
        // No timings: a gapless reciter always fetches whole surah files, even
        // for a page or a juz. An ayah cut out on its own is a separate file,
        // and the player can only run on from one ayah into the next without a
        // gap inside one surah file (see `AudioQueue.continuousEndFor`).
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
        // Within a file too: one gapless surah is a single file, and without
        // this the bar would sit at 0 until the audio starts playing.
        onFraction: (fraction) {
          final p = _progress;
          if (p == null) return;
          _progress = AudioDownloadProgress(
            reciterId: p.reciterId,
            completed: p.completed,
            total: p.total,
            exactFraction: fraction,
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
            report(p == null || p.total == 0 ? null : p.fraction);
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
