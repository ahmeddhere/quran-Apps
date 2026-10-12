import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../../../core/constants/mushaf.dart';
import '../../../core/platform/download_keep_alive.dart';
import 'mushaf_page_store.dart';
import 'quran_image_client.dart' show QuranImageException;

/// Where the initial full-Mushaf download is in its life.
enum MushafDownloadStatus {
  /// Sweeping the disk cache to see how much is left to fetch.
  checking,

  /// Pulling pages from the server.
  downloading,

  /// Every page is on disk; re-reading all 604 to confirm each one is
  /// non-empty and its layout parses before the app is allowed to open.
  verifying,

  /// Every page is on disk and verified. The app may open.
  complete,

  /// The download could not finish — the server was unreachable for a run of
  /// pages even after automatic retries. The user is offered a manual retry,
  /// and the run also retries itself on a backoff (see [_autoRetryBackoff]) so
  /// a connection that comes back resumes on its own.
  failed,
}

/// Downloads and caches **all 604 Mushaf pages** on the first run, so the
/// reader never has to wait on the network or show a per-page failure.
///
/// * Resumable — a run that was interrupted picks up only the pages still
///   missing from the disk cache (see [MushafPageStore.isPageCached]).
/// * Self-retrying — each page is retried a few times, then the whole set of
///   stragglers is re-attempted; a run that still fails is retried on a
///   backoff and can be retried by hand, and either resumes where it stalled.
/// * Verified — once every page is on disk, all 604 are re-read
///   ([MushafPageStore.verifyPageReadable]); any that are truncated or corrupt
///   are evicted and re-fetched. The run is only [complete] when 604/604 pass.
/// * Disk-decided — completion is decided purely by what is actually on disk,
///   on every launch. A later launch simply finds all 604 pages already there
///   and finishes instantly, offline included; only a page genuinely missing
///   from disk (a fresh install, or one the OS evicted) is ever fetched.
/// * Versioned — a first run asks the server which layout version it renders
///   ([MushafPageStore.fetchServerLayoutVersion]) and downloads that one. A
///   device that already has a complete set checks the same thing in the
///   background once the app is open ([_checkForUpdate]); if the server has
///   moved on, the new set is downloaded beside the old one, which the reader
///   keeps showing — two versions are never mixed — and becomes the set the
///   next launch opens once all 604 new pages verify. The old set is then
///   deleted. The gate never closes again for this: [status] stays
///   [complete] throughout.
///
/// Nothing here decodes an image or fills [MushafPageStore]'s in-memory cache;
/// it only writes (and reads back) the on-disk cache the reader already reads
/// from.
class MushafDownloadController extends ChangeNotifier {
  /// How many pages are fetched (or verified) at once. Small enough to be
  /// gentle on a phone connection, large enough to hide per-request latency.
  static const int _concurrency = 6;

  /// Concurrency for the background update: the reader is open and in use
  /// while it runs, so it takes a smaller share of the connection.
  static const int _backgroundConcurrency = 3;

  /// Per-page attempts before a page is set aside as a straggler.
  static const int _attemptsPerPage = 3;

  /// Full re-passes over the stragglers (and over pages that fail
  /// verification) before the run is declared failed.
  static const int _retryPasses = 2;

  /// Assigned in the constructor body rather than as an initializing formal:
  /// the field is private and the parameter shares its name, which an
  /// initializing formal cannot express (Dart has no private named
  /// parameters).
  late final MushafPageStore _store;

  /// Backoff between per-page attempts (grows with the attempt number) and
  /// between whole re-passes over the stragglers. Injectable so a test does
  /// not sit through real seconds of waiting.
  late final Duration _retryBackoff;
  late final Duration _passBackoff;

  /// Ceiling on a `Retry-After` the server asks us to wait before retrying a
  /// page (a `503` while its render queue is saturated). Honoured up to here so
  /// a saturated server is not hammered, but capped so one odd header cannot
  /// stall the whole first run.
  static const Duration _maxRetryAfter = Duration(seconds: 20);

  /// Delay before a [failed] run retries itself, multiplied by the attempt
  /// number and capped at 3×. `Duration.zero` disables the self-retry (tests).
  late final Duration _autoRetryBackoff;

  MushafDownloadStatus _status = MushafDownloadStatus.checking;
  int _downloaded = 0;
  int _verified = 0;
  final int _total = Mushaf.pageCount;
  Future<void>? _run;
  Timer? _autoRetryTimer;
  int _autoRetryAttempt = 0;

  // Background update state — see [_checkForUpdate].
  Future<void>? _update;
  Timer? _updateRetryTimer;
  int _updateRetryAttempt = 0;
  int? _updateTarget;
  int _updateDownloaded = 0;
  bool _updateReady = false;
  bool _disposed = false;

  MushafDownloadController({
    required MushafPageStore store,
    @visibleForTesting
    Duration retryBackoff = const Duration(milliseconds: 300),
    @visibleForTesting Duration passBackoff = const Duration(seconds: 2),
    @visibleForTesting Duration autoRetryBackoff = const Duration(seconds: 10),
  }) {
    _store = store;
    _retryBackoff = retryBackoff;
    _passBackoff = passBackoff;
    _autoRetryBackoff = autoRetryBackoff;
    // A store with no server behind it (tests) has nothing to download.
    if (!_store.isConfigured) {
      _status = MushafDownloadStatus.complete;
      _downloaded = _total;
      _verified = _total;
    } else {
      // Fire-and-forget; [start] is idempotent so the gate widget can await it
      // too without kicking a second run. Even the "already done" case goes
      // through here so the disk is swept before the reader is let in.
      unawaited(start());
    }
  }

  MushafDownloadStatus get status => _status;

  bool get isComplete => _status == MushafDownloadStatus.complete;

  /// 0.0–1.0 across the whole 604-page set. `1.0` once [isComplete].
  double get progress =>
      _total == 0 ? 1 : (_downloaded / _total).clamp(0.0, 1.0);

  /// Whole-percent form of [progress].
  int get progressPercent => (progress * 100).round();

  int get downloadedPages => _downloaded;
  int get verifiedPages => _verified;
  int get totalPages => _total;

  /// The server layout version a background update is downloading, or null
  /// when none is running.
  int? get updateTargetVersion => _updateTarget;

  /// Pages of the background update already on disk.
  int get updateDownloadedPages => _updateDownloaded;

  /// The background update finished and verified: the next launch opens the
  /// new set.
  bool get updateReady => _updateReady;

  /// The single number the loading screen shows large: download progress while
  /// downloading, verification progress while verifying, `100` once complete.
  int get percent {
    switch (_status) {
      case MushafDownloadStatus.verifying:
        return _total == 0 ? 100 : ((_verified / _total) * 100).round();
      case MushafDownloadStatus.complete:
        return 100;
      case MushafDownloadStatus.checking:
      case MushafDownloadStatus.downloading:
      case MushafDownloadStatus.failed:
        return progressPercent;
    }
  }

  /// Runs (or resumes) the download. Safe to call repeatedly — a run already
  /// in flight is returned as-is, and a finished [complete] run does nothing.
  /// The loading screen's Retry button calls this after a [failed] run; so
  /// does the self-retry timer.
  Future<void> start() {
    if (_status == MushafDownloadStatus.complete) return Future.value();
    _cancelAutoRetry();
    final existing = _run;
    if (existing != null) return existing;
    return _run = _download().whenComplete(() => _run = null);
  }

  Future<void> _download() async {
    if (!_store.isConfigured) {
      _finish();
      return;
    }

    _set(status: MushafDownloadStatus.checking);

    // The only source of truth for what still needs fetching is the disk
    // itself — no version flag to trust or distrust first.
    var missing = _missingPages(_store);

    if (missing.isEmpty && _store.isSetVerified) {
      _finish();
      // The reader opens on the complete set at once; whether the server has
      // moved on to a newer layout is a question for the background.
      unawaited(_checkForUpdate());
      return;
    }

    if (missing.isEmpty) {
      // Every file is there but the set was never recorded as verified — one
      // a build finished before that was recorded. Verify it (and repair any
      // page that is not a pair) before it is trusted, and before anything is
      // ever pruned on its account.
      if (await _verifyAll(_store)) {
        await _store.markActive();
        _finish();
        unawaited(_checkForUpdate());
      } else {
        _fail();
      }
      return;
    }

    // No complete set to show, so the gate is closed either way: fetch the
    // version the server renders *now*, rather than a set that is already
    // out of date the moment it finishes. Offline, the store keeps the
    // directory it opened and the fetches below fail and retry as before.
    final serverVersion = await _store.fetchServerLayoutVersion();
    if (serverVersion != null && serverVersion != _store.layoutVersion) {
      await _store.retarget(serverVersion);
      missing = _missingPages(_store);
    }

    // Held as a foreground service so the download goes on with the app
    // backgrounded or closed; the disk-decided resume covers a process kill.
    await DownloadKeepAlive.instance.track('Downloading the Mushaf', (
      report,
    ) async {
      void onChange() => report(progress);
      addListener(onChange);
      try {
        _set(
          status: MushafDownloadStatus.downloading,
          downloaded: _total - missing.length,
        );

        var stragglers = missing;
        for (var pass = 0; pass <= _retryPasses; pass++) {
          stragglers = await _runPass(_store, stragglers);
          if (stragglers.isEmpty) break;
          // A short breather before re-attacking the stragglers — a transient
          // outage often clears in a second or two.
          await Future<void>.delayed(_passBackoff);
        }
        if (stragglers.isNotEmpty) {
          _fail();
          return;
        }

        // Every page is on disk. Confirm every page is actually readable before the
        // app is allowed to open.
        if (await _verifyAll(_store)) {
          await _store.markActive();
          _finish();
          unawaited(_checkForUpdate());
        } else {
          _fail();
        }
      } finally {
        removeListener(onChange);
      }
    });
  }

  /// Brings the device onto the server's current layout version without ever
  /// closing the gate: the reader keeps its complete set while the new one is
  /// downloaded into a separate directory, which becomes the set the next
  /// launch opens only once all 604 pages are in and verified. A failure just
  /// leaves the old set in place and tries again later.
  Future<void> _checkForUpdate() {
    return _update ??= _runUpdate().whenComplete(() => _update = null);
  }

  Future<void> _runUpdate() async {
    _cancelUpdateRetry();
    final serverVersion = await _store.fetchServerLayoutVersion();
    if (_disposed || serverVersion == null) return;

    if (serverVersion == _store.layoutVersion) {
      // Up to date. Clear out what a finished update (or an older build) left
      // behind — this is the launch after the switch-over.
      await _store.pruneOtherCaches();
      return;
    }

    final staging = await _store.openStaging(serverVersion);
    if (staging == null || _disposed) return;
    // Keep only the set being read and the one being built: a half-finished
    // download of a version the server has already left goes.
    await _store.pruneOtherCaches(alsoKeep: staging);

    var stragglers = _missingPages(staging);
    _setUpdate(target: serverVersion, downloaded: _total - stragglers.length);
    for (var pass = 0; pass <= _retryPasses && stragglers.isNotEmpty; pass++) {
      if (pass > 0) await Future<void>.delayed(_passBackoff);
      if (_disposed) return;
      stragglers = await _runPass(staging, stragglers, background: true);
    }

    if (stragglers.isEmpty && await _verifyAll(staging, background: true)) {
      await staging.markActive();
      _updateRetryAttempt = 0;
      _setUpdate(target: null, ready: true);
      return;
    }
    _setUpdate(target: null);
    _scheduleUpdateRetry();
  }

  /// The pages of [store] whose image + layout are not both on disk right now.
  List<int> _missingPages(MushafPageStore store) => <int>[
    for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++)
      if (!store.isPageCached(page)) page,
  ];

  /// Fetches every page in [pages] into [store] across [_concurrency] workers
  /// ([_backgroundConcurrency] for a [background] update), each page retried
  /// up to [_attemptsPerPage] times. Returns the pages that still failed.
  Future<List<int>> _runPass(
    MushafPageStore store,
    List<int> pages, {
    bool background = false,
  }) async {
    final queue = Queue<int>.of(pages);
    final failed = <int>[];

    Future<void> worker() async {
      while (queue.isNotEmpty && !(background && _disposed)) {
        final page = queue.removeFirst();
        if (await _fetchWithRetry(store, page)) {
          if (background) {
            _setUpdate(downloaded: _updateDownloaded + 1);
          } else {
            _set(downloaded: _downloaded + 1);
          }
        } else {
          failed.add(page);
        }
      }
    }

    final workers = background ? _backgroundConcurrency : _concurrency;
    await Future.wait([for (var i = 0; i < workers; i++) worker()]);
    return failed;
  }

  Future<bool> _fetchWithRetry(MushafPageStore store, int page) async {
    for (var attempt = 1; attempt <= _attemptsPerPage; attempt++) {
      try {
        await store.prefetchToDisk(page);
        return true;
      } on Object catch (error) {
        if (attempt < _attemptsPerPage) {
          // A saturated server (`503`) tells us how long to hold off; honour it
          // up to [_maxRetryAfter] and fall back to the growing linear backoff
          // otherwise. Whichever is longer wins so a tiny `Retry-After` never
          // shortens the normal backoff.
          final retryAfter = error is QuranImageException
              ? error.retryAfter
              : null;
          final wait = retryAfter == null
              ? _retryBackoff * attempt
              : _clampDuration(
                  retryAfter,
                  _retryBackoff * attempt,
                  _maxRetryAfter,
                );
          await Future<void>.delayed(wait);
        } else {
          debugPrint(
            'MushafDownloadController: page $page still failing '
            'after $attempt attempts ($error)',
          );
        }
      }
    }
    return false;
  }

  /// [value] pulled into `[min, max]`. Used for the server's `Retry-After`.
  static Duration _clampDuration(Duration value, Duration min, Duration max) {
    if (value < min) return min;
    if (value > max) return max;
    return value;
  }

  /// Re-reads all 604 pages of [store]. Any that are missing or unreadable are
  /// evicted and re-fetched, then the whole set is re-checked, bounded by
  /// [_retryPasses]. Returns whether every page passed. A [background] run
  /// leaves the gate's own [status] and counters alone.
  Future<bool> _verifyAll(
    MushafPageStore store, {
    bool background = false,
  }) async {
    var bad = await _verifyPass(store, background: background);
    for (var pass = 0; pass < _retryPasses && bad.isNotEmpty; pass++) {
      debugPrint(
        'MushafDownloadController: ${bad.length} pages failed verification '
        '— re-fetching (pass ${pass + 1})',
      );
      if (!background) _set(status: MushafDownloadStatus.downloading);
      for (final page in bad) {
        await store.evictPage(page);
      }
      final stillFailing = await _runPass(store, bad, background: background);
      if (stillFailing.isNotEmpty) return false;
      await Future<void>.delayed(_passBackoff);
      bad = await _verifyPass(store, background: background);
    }
    return bad.isEmpty;
  }

  /// One sweep of [MushafPageStore.verifyPageReadable] over all 604 pages of
  /// [store] across [_concurrency] workers. Returns the pages that did not
  /// verify.
  Future<List<int>> _verifyPass(
    MushafPageStore store, {
    bool background = false,
  }) async {
    if (!background) _set(status: MushafDownloadStatus.verifying, verified: 0);
    final queue = Queue<int>.of([
      for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) page,
    ]);
    final bad = <int>[];
    var done = 0;

    Future<void> worker() async {
      while (queue.isNotEmpty) {
        final page = queue.removeFirst();
        if (!await store.verifyPageReadable(page)) bad.add(page);
        done++;
        if (!background) _set(verified: done);
      }
    }

    final workers = background ? _backgroundConcurrency : _concurrency;
    await Future.wait([for (var i = 0; i < workers; i++) worker()]);
    return bad;
  }

  void _finish() {
    _cancelAutoRetry();
    _autoRetryAttempt = 0;
    _set(
      status: MushafDownloadStatus.complete,
      downloaded: _total,
      verified: _total,
    );
  }

  void _fail() {
    _set(status: MushafDownloadStatus.failed);
    _scheduleAutoRetry();
  }

  void _scheduleAutoRetry() {
    _cancelAutoRetry();
    if (_autoRetryBackoff <= Duration.zero) return;
    _autoRetryAttempt++;
    final delay = _autoRetryBackoff * _autoRetryAttempt.clamp(1, 3);
    _autoRetryTimer = Timer(delay, () {
      if (_status == MushafDownloadStatus.failed) unawaited(start());
    });
  }

  void _cancelAutoRetry() {
    _autoRetryTimer?.cancel();
    _autoRetryTimer = null;
  }

  /// Retries a failed background update: 6× [_autoRetryBackoff] per attempt,
  /// capped at 5 attempts' worth (1 → 5 minutes by default). Disabled with
  /// the self-retry (`autoRetryBackoff: Duration.zero`). A relaunch also
  /// retries, since [_download] checks again on every start.
  void _scheduleUpdateRetry() {
    _cancelUpdateRetry();
    if (_autoRetryBackoff <= Duration.zero || _disposed) return;
    _updateRetryAttempt++;
    final delay = _autoRetryBackoff * 6 * _updateRetryAttempt.clamp(1, 5);
    _updateRetryTimer = Timer(delay, () => unawaited(_checkForUpdate()));
  }

  void _cancelUpdateRetry() {
    _updateRetryTimer?.cancel();
    _updateRetryTimer = null;
  }

  void _set({MushafDownloadStatus? status, int? downloaded, int? verified}) {
    if (_disposed) return;
    if (status != null) _status = status;
    if (downloaded != null) _downloaded = downloaded.clamp(0, _total);
    if (verified != null) _verified = verified.clamp(0, _total);
    notifyListeners();
  }

  /// [target] is written as given (null ends the update), unlike the others.
  void _setUpdate({Object? target = _keep, int? downloaded, bool? ready}) {
    if (_disposed) return;
    if (!identical(target, _keep)) _updateTarget = target as int?;
    if (downloaded != null) _updateDownloaded = downloaded.clamp(0, _total);
    if (ready != null) _updateReady = ready;
    notifyListeners();
  }

  static const Object _keep = Object();

  @override
  void dispose() {
    _disposed = true;
    _cancelAutoRetry();
    _cancelUpdateRetry();
    super.dispose();
  }
}
