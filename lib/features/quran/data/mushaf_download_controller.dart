import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/mushaf.dart';
import '../../settings/domain/preference_keys.dart';
import 'mushaf_page_store.dart';
import 'quran_image_client.dart' show QuranImageException;

/// Where the initial full-Mushaf download is in its life.
enum MushafDownloadStatus {
  /// Working out how much is left to fetch (reading the completion flag,
  /// sweeping the disk cache).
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
/// * Persistent — once every page is verified, the server's `asset_version` is
///   written to preferences and later launches skip straight to [complete]
///   *after a quick existence sweep*. A version change (new fonts / layout), or
///   a disk cache the OS has since wiped, re-arms the download.
/// * Sealed — on [complete] the store is told to serve the reader entirely
///   from disk ([MushafPageStore.sealOffline]); nothing but the next launch's
///   manifest check touches the network after that.
///
/// Nothing here decodes an image or fills [MushafPageStore]'s in-memory cache;
/// it only writes (and reads back) the on-disk cache the reader already reads
/// from.
class MushafDownloadController extends ChangeNotifier {
  /// How many pages are fetched (or verified) at once. Small enough to be
  /// gentle on a phone connection, large enough to hide per-request latency.
  static const int _concurrency = 6;

  /// Per-page attempts before a page is set aside as a straggler.
  static const int _attemptsPerPage = 3;

  /// Full re-passes over the stragglers (and over pages that fail
  /// verification) before the run is declared failed.
  static const int _retryPasses = 2;

  /// Assigned in the constructor body rather than as initializing formals: the
  /// fields are private and the parameters share their names, which an
  /// initializing formal cannot express (Dart has no private named parameters).
  late final MushafPageStore _store;
  late final SharedPreferences _prefs;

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

  MushafDownloadController({
    required MushafPageStore store,
    required SharedPreferences prefs,
    @visibleForTesting
    Duration retryBackoff = const Duration(milliseconds: 300),
    @visibleForTesting Duration passBackoff = const Duration(seconds: 2),
    @visibleForTesting Duration autoRetryBackoff = const Duration(seconds: 10),
  }) {
    _store = store;
    _prefs = prefs;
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

  /// True when the completion flag already matches the server's current
  /// version — the common case on every launch after the first. The disk is
  /// still swept before this is trusted (see [_download]).
  bool get _alreadyComplete =>
      _store.assetVersion != 'unknown' &&
      _prefs.getString(PreferenceKeys.mushafDownloadedVersion) ==
          _store.assetVersion;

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

    // The store may have opened with no connectivity — either with no version
    // at all, or (see [MushafPageStore.open]) assuming the last version it
    // fully downloaded. Either way the manifest hasn't actually been read this
    // session, so try again now: starting the server and retrying then works
    // without relaunching the app, and it's how a real version bump that
    // happened while offline gets noticed.
    if (!_store.versionConfirmed) {
      await _store.refreshManifest();
    }

    final missing = _missingPages();

    // Fast path: the completion flag matches the current version. Trust it only
    // as far as the existence sweep above confirms — an OS cache wipe must
    // re-arm the download, not open the reader onto blank pages.
    if (_alreadyComplete && missing.isEmpty) {
      _finish();
      return;
    }
    if (_alreadyComplete && missing.isNotEmpty) {
      debugPrint(
        'MushafDownloadController: completion flag set but ${missing.length} '
        'pages are missing from disk — re-downloading them',
      );
    }

    _set(
      status: MushafDownloadStatus.downloading,
      downloaded: _total - missing.length,
    );

    if (missing.isNotEmpty) {
      // Anything still missing needs the network, which we may not have. The
      // disk may still hold every page from a previous online run, in which
      // case [missing] is empty and we skip straight to verification.
      if (_store.assetVersion == 'unknown') {
        _fail();
        return;
      }
      var stragglers = missing;
      for (var pass = 0; pass <= _retryPasses; pass++) {
        stragglers = await _runPass(stragglers);
        if (stragglers.isEmpty) break;
        // A short breather before re-attacking the stragglers — a transient
        // outage often clears in a second or two.
        await Future<void>.delayed(_passBackoff);
      }
      if (stragglers.isNotEmpty) {
        _fail();
        return;
      }
    }

    // Every page is on disk. Confirm every page is actually readable before the
    // app is allowed to open.
    if (await _verifyAll()) {
      _finish();
    } else {
      _fail();
    }
  }

  /// The pages whose image + layout are not both on disk right now.
  List<int> _missingPages() => <int>[
    for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++)
      if (!_store.isPageCached(page)) page,
  ];

  /// Fetches every page in [pages] across [_concurrency] workers, each page
  /// retried up to [_attemptsPerPage] times. Returns the pages that still
  /// failed.
  Future<List<int>> _runPass(List<int> pages) async {
    final queue = Queue<int>.of(pages);
    final failed = <int>[];

    Future<void> worker() async {
      while (queue.isNotEmpty) {
        final page = queue.removeFirst();
        if (await _fetchWithRetry(page)) {
          _set(downloaded: _downloaded + 1);
        } else {
          failed.add(page);
        }
      }
    }

    await Future.wait([for (var i = 0; i < _concurrency; i++) worker()]);
    return failed;
  }

  Future<bool> _fetchWithRetry(int page) async {
    for (var attempt = 1; attempt <= _attemptsPerPage; attempt++) {
      try {
        await _store.prefetchToDisk(page);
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
              : _clampDuration(retryAfter, _retryBackoff * attempt, _maxRetryAfter);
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

  /// Re-reads all 604 pages. Any that are missing or unreadable are evicted and
  /// re-fetched, then the whole set is re-checked, bounded by [_retryPasses].
  /// Returns whether every page passed.
  Future<bool> _verifyAll() async {
    var bad = await _verifyPass();
    for (var pass = 0; pass < _retryPasses && bad.isNotEmpty; pass++) {
      debugPrint(
        'MushafDownloadController: ${bad.length} pages failed verification '
        '— re-fetching (pass ${pass + 1})',
      );
      _set(status: MushafDownloadStatus.downloading);
      for (final page in bad) {
        await _store.evictPage(page);
      }
      final stillFailing = await _runPass(bad);
      if (stillFailing.isNotEmpty) return false;
      await Future<void>.delayed(_passBackoff);
      bad = await _verifyPass();
    }
    return bad.isEmpty;
  }

  /// One sweep of [MushafPageStore.verifyPageReadable] over all 604 pages
  /// across [_concurrency] workers. Returns the pages that did not verify.
  Future<List<int>> _verifyPass() async {
    _set(status: MushafDownloadStatus.verifying, verified: 0);
    final queue = Queue<int>.of([
      for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) page,
    ]);
    final bad = <int>[];
    var done = 0;

    Future<void> worker() async {
      while (queue.isNotEmpty) {
        final page = queue.removeFirst();
        if (!await _store.verifyPageReadable(page)) bad.add(page);
        _set(verified: ++done);
      }
    }

    await Future.wait([for (var i = 0; i < _concurrency; i++) worker()]);
    return bad;
  }

  void _finish() {
    _cancelAutoRetry();
    _autoRetryAttempt = 0;
    if (_store.isConfigured && _store.assetVersion != 'unknown') {
      unawaited(
        _prefs.setString(
          PreferenceKeys.mushafDownloadedVersion,
          _store.assetVersion,
        ),
      );
    }
    // From here the reader is served entirely from the disk cache.
    _store.sealOffline();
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

  void _set({MushafDownloadStatus? status, int? downloaded, int? verified}) {
    if (status != null) _status = status;
    if (downloaded != null) _downloaded = downloaded.clamp(0, _total);
    if (verified != null) _verified = verified.clamp(0, _total);
    notifyListeners();
  }

  @override
  void dispose() {
    _cancelAutoRetry();
    super.dispose();
  }
}
