// MushafDownloadController fetches all 604 Mushaf pages to disk on the first
// run. These check the parts that matter: it resumes (skips pages a prior run
// already cached), retries a page that fails transiently, verifies every page
// is readable and re-fetches one that is not, gives up with a [failed] status
// when a page will not come at all, seals the store for offline reading, and
// writes the completion flag so a second launch is instant.

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/features/quran/data/mushaf_download_controller.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/data/quran_image_client.dart';
import 'package:quran_app/features/settings/domain/preference_keys.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A store with a "server" behind it that never touches the network: it just
/// tracks which pages are "on disk" and how each [prefetchToDisk] should behave.
class _FakeStore extends MushafPageStore {
  _FakeStore({this.version = 'v1'}) : super.unavailable();

  final String version;

  /// Pages already cached — [MushafDownloadController] must not re-fetch these.
  final Set<int> onDisk = <int>{};

  /// Pages that fail every attempt (a server that is down for these).
  final Set<int> failForever = <int>{};

  /// Pages that are "on disk" but fail verification until evicted and
  /// re-fetched (a truncated write the first time round).
  final Set<int> unreadable = <int>{};

  /// Pages that never verify, however many times they are re-fetched.
  final Set<int> unreadableForever = <int>{};

  /// How many leading attempts fail before a page succeeds (transient outage).
  int transientFailures = 0;

  /// Pages whose first attempt throws a `503` carrying this `Retry-After`; the
  /// next attempt succeeds. Used to check the controller waits it out.
  final Map<int, Duration> busyRetryAfter = <int, Duration>{};

  final Map<int, int> attempts = <int, int>{};

  /// Set by [sealOffline] — the controller calls it once the run is complete.
  bool sealed = false;

  @override
  bool get isConfigured => true;

  @override
  String get assetVersion => version;

  /// The fake "manifest" is always already known, so the controller never
  /// needs to await [refreshManifest] before checking [assetVersion].
  @override
  bool get versionConfirmed => true;

  @override
  bool isPageCached(int pageNumber) => onDisk.contains(pageNumber);

  @override
  void sealOffline() => sealed = true;

  @override
  Future<bool> verifyPageReadable(int pageNumber) async =>
      onDisk.contains(pageNumber) &&
      !unreadable.contains(pageNumber) &&
      !unreadableForever.contains(pageNumber);

  @override
  Future<void> evictPage(int pageNumber) async {
    onDisk.remove(pageNumber);
    unreadable.remove(pageNumber);
  }

  @override
  Future<void> prefetchToDisk(int pageNumber) async {
    final n = attempts.update(pageNumber, (v) => v + 1, ifAbsent: () => 1);
    if (failForever.contains(pageNumber)) {
      throw const QuranImageException('page permanently unavailable');
    }
    final retryAfter = busyRetryAfter[pageNumber];
    if (retryAfter != null && n == 1) {
      throw QuranImageException('server busy', retryAfter: retryAfter);
    }
    if (n <= transientFailures) {
      throw const QuranImageException('transient failure');
    }
    onDisk.add(pageNumber);
  }
}

MushafDownloadController _controller(
  _FakeStore store,
  SharedPreferences prefs,
) => MushafDownloadController(
  store: store,
  prefs: prefs,
  retryBackoff: Duration.zero,
  passBackoff: Duration.zero,
  autoRetryBackoff: Duration.zero,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  test('an unconfigured store (tests) is complete with nothing to do', () {
    final controller = MushafDownloadController(
      store: MushafPageStore.unavailable(),
      prefs: prefs,
    );
    expect(controller.status, MushafDownloadStatus.complete);
    expect(controller.isComplete, isTrue);
    expect(controller.progress, 1.0);
  });

  test(
    'downloads every page, reports progress, then persists completion',
    () async {
      final store = _FakeStore();
      final controller = _controller(store, prefs);

      final seen = <int>[];
      controller.addListener(() => seen.add(controller.downloadedPages));

      await controller.start();

      expect(controller.status, MushafDownloadStatus.complete);
      expect(store.onDisk.length, Mushaf.pageCount);
      expect(store.attempts.keys.length, Mushaf.pageCount);
      // Progress moved (not just 0 → 604 in one jump).
      expect(seen.where((n) => n > 0 && n < Mushaf.pageCount), isNotEmpty);
      expect(controller.progressPercent, 100);
      expect(controller.verifiedPages, Mushaf.pageCount);
      expect(store.sealed, isTrue);
      expect(prefs.getString(PreferenceKeys.mushafDownloadedVersion), 'v1');
    },
  );

  test('a second launch with the flag set and pages on disk is instantly '
      'complete — no fetches, and the store is sealed', () async {
    await prefs.setString(PreferenceKeys.mushafDownloadedVersion, 'v1');
    final store = _FakeStore()
      ..onDisk.addAll(List.generate(Mushaf.pageCount, (i) => i + 1));
    final controller = _controller(store, prefs);

    expect(controller.status, MushafDownloadStatus.complete);
    await controller.start();
    expect(store.attempts, isEmpty);
    expect(store.sealed, isTrue);
  });

  test(
    'the flag is set but the disk was wiped — the pages are downloaded again',
    () async {
      await prefs.setString(PreferenceKeys.mushafDownloadedVersion, 'v1');
      final store = _FakeStore(); // flag says done, nothing on disk
      final controller = _controller(store, prefs);

      await controller.start();

      expect(controller.status, MushafDownloadStatus.complete);
      expect(store.onDisk.length, Mushaf.pageCount);
      expect(store.attempts.keys.length, Mushaf.pageCount);
    },
  );

  test('re-fetches a page that lands unreadable, then completes', () async {
    final store = _FakeStore()..unreadable.add(7);
    final controller = _controller(store, prefs);

    await controller.start();

    expect(controller.status, MushafDownloadStatus.complete);
    // Page 7 was fetched once, failed verification, evicted, fetched again.
    expect(store.attempts[7], 2);
    expect(store.onDisk.length, Mushaf.pageCount);
    expect(store.sealed, isTrue);
  });

  test(
    'a page that never verifies ends the run in failed, flag unwritten',
    () async {
      final store = _FakeStore()..unreadableForever.add(7);
      final controller = _controller(store, prefs);

      await controller.start();

      expect(controller.status, MushafDownloadStatus.failed);
      expect(store.sealed, isFalse);
      expect(prefs.getString(PreferenceKeys.mushafDownloadedVersion), isNull);
    },
  );

  test('resumes — only the pages still missing are fetched', () async {
    final store = _FakeStore()..onDisk.addAll(List.generate(600, (i) => i + 1));
    final controller = _controller(store, prefs);

    await controller.start();

    expect(controller.status, MushafDownloadStatus.complete);
    // Only pages 601–604 were missing.
    expect(store.attempts.keys.toSet(), {601, 602, 603, 604});
  });

  test('waits out a server Retry-After before retrying a busy page', () async {
    final store = _FakeStore()
      ..busyRetryAfter[3] = const Duration(milliseconds: 200);
    // retryBackoff is zero, so any measurable wait is the honoured Retry-After.
    final controller = _controller(store, prefs);

    final sw = Stopwatch()..start();
    await controller.start();
    sw.stop();

    expect(controller.status, MushafDownloadStatus.complete);
    expect(store.attempts[3], 2); // 503 first, succeeded on the retry
    expect(
      sw.elapsedMilliseconds,
      greaterThanOrEqualTo(150),
      reason: 'the 200ms Retry-After should have been honoured',
    );
  });

  test('retries a page that fails transiently, then succeeds', () async {
    final store = _FakeStore()..transientFailures = 2;
    final controller = _controller(store, prefs);

    await controller.start();

    expect(controller.status, MushafDownloadStatus.complete);
    expect(store.onDisk.length, Mushaf.pageCount);
    expect(store.attempts[1], 3); // failed twice, third try stuck
  });

  test(
    'gives up with a failed status when a page will not come at all',
    () async {
      final store = _FakeStore()..failForever.addAll({100, 250});
      final controller = _controller(store, prefs);

      await controller.start();

      expect(controller.status, MushafDownloadStatus.failed);
      expect(controller.isComplete, isFalse);
      // The 602 reachable pages still landed.
      expect(controller.downloadedPages, Mushaf.pageCount - 2);
      expect(prefs.getString(PreferenceKeys.mushafDownloadedVersion), isNull);
    },
  );

  test('Retry after a failure resumes and can finish', () async {
    final store = _FakeStore()..failForever.add(42);
    final controller = _controller(store, prefs);
    await controller.start();
    expect(controller.status, MushafDownloadStatus.failed);

    // The server for page 42 comes back.
    store.failForever.clear();
    await controller.start();

    expect(controller.status, MushafDownloadStatus.complete);
    expect(store.onDisk.length, Mushaf.pageCount);
  });

  test(
    'an unknown asset version with pages still missing is a failure',
    () async {
      // Manifest never loaded and the disk is not already full.
      final store = _FakeStore(version: 'unknown');
      final controller = _controller(store, prefs);

      await controller.start();

      expect(controller.status, MushafDownloadStatus.failed);
      expect(store.attempts, isEmpty); // never even tried without a version
    },
  );

  test(
    'an unknown asset version but every page already on disk is complete',
    () async {
      final store = _FakeStore(version: 'unknown')
        ..onDisk.addAll(List.generate(Mushaf.pageCount, (i) => i + 1));
      final controller = _controller(store, prefs);

      await controller.start();

      expect(controller.status, MushafDownloadStatus.complete);
      // Nothing is persisted for an unverifiable version.
      expect(prefs.getString(PreferenceKeys.mushafDownloadedVersion), isNull);
    },
  );
}
