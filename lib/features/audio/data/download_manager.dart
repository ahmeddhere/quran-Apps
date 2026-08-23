import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../quran/domain/quran_metadata_repository.dart';
import '../domain/audio_repository.dart';
import '../domain/ayah_audio.dart';
import 'everyayah_client.dart';

/// Downloads a reciter's complete Quran audio and tracks progress.
///
/// A `ChangeNotifier`-based engine registered app-wide, in the same shape as
/// `MushafPageStore`: it owns its own state (what's running, how far along
/// it is) and the UI observes it, rather than being wrapped in a separate
/// presentation-layer provider.
///
/// Crash-safety and "resume" both come from the same mechanism: every ayah
/// is written to the database the moment it finishes, and [start] always
/// begins by reclaiming anything left `downloading` from a previous run
/// before it looks at what is still outstanding. There is no separate
/// resume-checkpoint to go stale.
class DownloadManager extends ChangeNotifier {
  /// Requests in flight at once. High enough to make ~6,236 small files
  /// finish in a reasonable time, low enough not to look like abuse of
  /// everyayah.com or exhaust connections on a weak network.
  static const int _concurrency = 5;

  /// UI updates are coalesced to this cadence — thousands of ayah
  /// completions must not mean thousands of rebuilds.
  static const Duration _notifyThrottle = Duration(milliseconds: 150);

  final AudioRepository _audioRepository;
  final EveryAyahClient _client;
  final QuranMetadataRepository _quranMetadata;

  DownloadManager({
    required this._audioRepository,
    required this._client,
    required this._quranMetadata,
  });

  String? _reciterKey;
  bool _isRunning = false;
  int _currentSurah = 0;
  DownloadProgress _progress = DownloadProgress.zero;
  CancelToken? _cancelToken;
  DateTime _lastNotify = DateTime.fromMillisecondsSinceEpoch(0);

  /// The run currently in flight, if any — awaited by a [start] call for a
  /// *different* reciter so it can hand off cleanly instead of racing it.
  Future<void>? _activeRun;

  /// Bumped every time [start] actually begins a run. Lets a run that has
  /// been superseded (and is only mid-`finally`, unwinding after
  /// cancellation) recognise that it is no longer the current one and skip
  /// touching the state a newer run has since taken over — otherwise a
  /// rapid switch through two or three reciters could resolve out of order
  /// and leave `_isRunning`/`_cancelToken` cleared out from under the run
  /// that is actually still going.
  int _runId = 0;

  /// The reciter this manager last started or resumed for.
  String? get reciterKey => _reciterKey;

  bool get isRunning => _isRunning;

  /// The surah currently being fetched from, for "Surah N of 114" copy.
  int get currentSurah => _currentSurah;

  DownloadProgress get progress => _progress;

  int get _totalAyahCount =>
      _quranMetadata.getSurahs().fold(0, (sum, surah) => sum + surah.ayahCount);

  /// Reads progress from the database without starting a download — used at
  /// startup so the UI shows the real state before the user taps Resume.
  Future<void> loadProgress(String reciterKey) async {
    _reciterKey = reciterKey;
    _progress = await _audioRepository.progressFor(reciterKey, _totalAyahCount);
    notifyListeners();
  }

  /// Whether every ayah for [reciterKey] is already on this device.
  ///
  /// A plain query rather than a mutation of this manager's own tracked
  /// state — safe to call for a reciter other than whichever one is
  /// currently running or was last loaded, which is exactly the case the
  /// picker calls it in: checking a *newly tapped* reciter before deciding
  /// whether [start] has anything left to do.
  Future<bool> isFullyDownloaded(String reciterKey) async {
    final progress = await _audioRepository.progressFor(
      reciterKey,
      _totalAyahCount,
    );
    return progress.isComplete;
  }

  /// Starts (or resumes) downloading the complete Quran for [reciterKey].
  ///
  /// Safe to call repeatedly: a second call while already running for the
  /// same reciter is a no-op. Calling it for a *different* reciter while one
  /// is running hands off cleanly — the newer pick always wins: whatever was
  /// in flight is cancelled and awaited so it fully unwinds first, then this
  /// run starts fresh, exactly as it would if nothing had been running.
  /// Without that handoff, [_reciterKey] would only ever change once the
  /// first, unrelated download happened to finish on its own, silently
  /// leaving whichever reciter was just picked never actually started —
  /// while [ReciterProvider] (which the picker updates unconditionally,
  /// separately from this) had already moved on, so the two would disagree
  /// about which reciter is "active" until that stale download finished.
  Future<void> start(String reciterKey) async {
    if (_isRunning) {
      if (_reciterKey == reciterKey) return;
      cancel();
      await _activeRun;
    }

    final runId = ++_runId;
    _isRunning = true;
    _reciterKey = reciterKey;
    _cancelToken = CancelToken();
    notifyListeners();

    final run = _run(reciterKey, runId);
    _activeRun = run;
    await run;
  }

  Future<void> _run(String reciterKey, int runId) async {
    try {
      // Reclaim anything a previous crash left stranded mid-fetch before
      // anything else touches the table.
      await _audioRepository.resetStuckDownloads(reciterKey);

      final surahs = _quranMetadata.getSurahs();
      final allAyahs = [
        for (final surah in surahs)
          for (var ayah = 1; ayah <= surah.ayahCount; ayah++) (surah.number, ayah),
      ];
      await _audioRepository.seedMissing(reciterKey, allAyahs);

      if (runId != _runId) return;
      _progress = await _audioRepository.progressFor(reciterKey, allAyahs.length);
      notifyListeners();

      final outstanding = await _audioRepository.getOutstanding(reciterKey);
      await _runPool(reciterKey, runId, outstanding);
    } finally {
      // A superseded run reaches here too, after `cancel()` stops its
      // requests — but by then a newer run already owns `_isRunning` and
      // `_cancelToken`, and must not have either cleared out from under it.
      if (runId == _runId) {
        _isRunning = false;
        _cancelToken = null;
        notifyListeners();
      }
    }
  }

  /// Re-downloads only the ayahs currently marked `failed`.
  Future<void> retryFailed() async {
    final reciterKey = _reciterKey;
    if (reciterKey == null || _isRunning) return;
    await start(reciterKey);
  }

  /// Cancels requests in flight. Ayahs already `completed` stay written; any
  /// ayah still `downloading` is reclaimed by the next [start].
  void cancel() {
    _cancelToken?.cancel('cancelled by user');
  }

  Future<void> _runPool(
    String reciterKey,
    int runId,
    List<AyahAudio> outstanding,
  ) async {
    var next = 0;

    Future<void> worker() async {
      while (true) {
        if (_cancelToken?.isCancelled ?? false) return;
        final index = next++;
        if (index >= outstanding.length) return;

        final ayah = outstanding[index];
        if (runId == _runId) _currentSurah = ayah.surahNumber;
        await _downloadOne(reciterKey, runId, ayah.surahNumber, ayah.ayahNumber);
      }
    }

    await Future.wait(List.generate(_concurrency, (_) => worker()));
  }

  Future<void> _downloadOne(
    String reciterKey,
    int runId,
    int surahNumber,
    int ayahNumber,
  ) async {
    try {
      await _audioRepository.markDownloading(reciterKey, surahNumber, ayahNumber);
      final bytes = await _client.fetchBytes(
        reciterKey,
        surahNumber,
        ayahNumber,
        cancelToken: _cancelToken,
      );
      await _audioRepository.saveAudio(reciterKey, surahNumber, ayahNumber, bytes);
      if (runId == _runId) {
        _progress = DownloadProgress(
          total: _progress.total,
          completed: _progress.completed + 1,
          failed: _progress.failed,
        );
      }
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) return;
      await _audioRepository.markFailed(reciterKey, surahNumber, ayahNumber);
      if (runId == _runId) {
        _progress = DownloadProgress(
          total: _progress.total,
          completed: _progress.completed,
          failed: _progress.failed + 1,
        );
      }
    } catch (_) {
      await _audioRepository.markFailed(reciterKey, surahNumber, ayahNumber);
      if (runId == _runId) {
        _progress = DownloadProgress(
          total: _progress.total,
          completed: _progress.completed,
          failed: _progress.failed + 1,
        );
      }
    }
    if (runId == _runId) _notifyThrottled();
  }

  void _notifyThrottled() {
    final now = DateTime.now();
    final isDone = _progress.completed + _progress.failed >= _progress.total;
    if (isDone || now.difference(_lastNotify) >= _notifyThrottle) {
      _lastNotify = now;
      notifyListeners();
    }
  }
}
