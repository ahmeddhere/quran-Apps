// MushafDownloadController fetches all 604 Mushaf pages to disk on the first
// run. These check the parts that matter: it resumes (skips pages a prior run
// already cached), retries a page that fails transiently, verifies every page
// is readable and re-fetches one that is not, gives up with a [failed] status
// when a page will not come at all, and — since there is no version flag at
// all — decides completion purely from what is actually on disk.

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/features/quran/data/mushaf_download_controller.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/data/quran_image_client.dart';

/// A store with a "server" behind it that never touches the network: it just
/// tracks which pages are "on disk" and how each [prefetchToDisk] should behave.
class _FakeStore extends MushafPageStore {
  _FakeStore() : super.unavailable();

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

  @override
  bool get isConfigured => true;

  @override
  bool isPageCached(int pageNumber) => onDisk.contains(pageNumber);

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

MushafDownloadController _controller(_FakeStore store) =>
    MushafDownloadController(
      store: store,
      retryBackoff: Duration.zero,
      passBackoff: Duration.zero,
      autoRetryBackoff: Duration.zero,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('an unconfigured store (tests) is complete with nothing to do', () {
    final controller = MushafDownloadController(
      store: MushafPageStore.unavailable(),
    );
    expect(controller.status, MushafDownloadStatus.complete);
    expect(controller.isComplete, isTrue);
    expect(controller.progress, 1.0);
  });

  test('downloads every page and reports progress', () async {
    final store = _FakeStore();
    final controller = _controller(store);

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
  });

  test('a second launch with every page already on disk is instantly complete '
      '— no fetches at all', () async {
    final store = _FakeStore()
      ..onDisk.addAll(List.generate(Mushaf.pageCount, (i) => i + 1));
    final controller = _controller(store);

    expect(controller.status, MushafDownloadStatus.complete);
    await controller.start();
    expect(store.attempts, isEmpty);
  });

  test(
    'a page missing from disk is fetched even if every other page is there',
    () async {
      final store = _FakeStore()
        ..onDisk.addAll(List.generate(Mushaf.pageCount - 1, (i) => i + 1));
      final controller = _controller(store);

      await controller.start();

      expect(controller.status, MushafDownloadStatus.complete);
      expect(store.onDisk.length, Mushaf.pageCount);
      expect(store.attempts.keys.toSet(), {Mushaf.pageCount});
    },
  );

  test('re-fetches a page that lands unreadable, then completes', () async {
    final store = _FakeStore()..unreadable.add(7);
    final controller = _controller(store);

    await controller.start();

    expect(controller.status, MushafDownloadStatus.complete);
    // Page 7 was fetched once, failed verification, evicted, fetched again.
    expect(store.attempts[7], 2);
    expect(store.onDisk.length, Mushaf.pageCount);
  });

  test('a page that never verifies ends the run in failed', () async {
    final store = _FakeStore()..unreadableForever.add(7);
    final controller = _controller(store);

    await controller.start();

    expect(controller.status, MushafDownloadStatus.failed);
  });

  test('resumes — only the pages still missing are fetched', () async {
    final store = _FakeStore()..onDisk.addAll(List.generate(600, (i) => i + 1));
    final controller = _controller(store);

    await controller.start();

    expect(controller.status, MushafDownloadStatus.complete);
    // Only pages 601–604 were missing.
    expect(store.attempts.keys.toSet(), {601, 602, 603, 604});
  });

  test('waits out a server Retry-After before retrying a busy page', () async {
    final store = _FakeStore()
      ..busyRetryAfter[3] = const Duration(milliseconds: 200);
    // retryBackoff is zero, so any measurable wait is the honoured Retry-After.
    final controller = _controller(store);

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
    final controller = _controller(store);

    await controller.start();

    expect(controller.status, MushafDownloadStatus.complete);
    expect(store.onDisk.length, Mushaf.pageCount);
    expect(store.attempts[1], 3); // failed twice, third try stuck
  });

  test(
    'gives up with a failed status when a page will not come at all',
    () async {
      final store = _FakeStore()..failForever.addAll({100, 250});
      final controller = _controller(store);

      await controller.start();

      expect(controller.status, MushafDownloadStatus.failed);
      expect(controller.isComplete, isFalse);
      // The 602 reachable pages still landed.
      expect(controller.downloadedPages, Mushaf.pageCount - 2);
    },
  );

  test('Retry after a failure resumes and can finish', () async {
    final store = _FakeStore()..failForever.add(42);
    final controller = _controller(store);
    await controller.start();
    expect(controller.status, MushafDownloadStatus.failed);

    // The server for page 42 comes back.
    store.failForever.clear();
    await controller.start();

    expect(controller.status, MushafDownloadStatus.complete);
    expect(store.onDisk.length, Mushaf.pageCount);
  });
}
