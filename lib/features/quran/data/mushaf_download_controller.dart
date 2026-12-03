import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/constants/mushaf.dart';
import '../../../core/platform/download_keep_alive.dart';
import '../../audio/domain/free_space_provider.dart';
import 'line_info_database.dart';
import 'mushaf_page_store.dart';
import 'mushaf_width.dart';
import 'mushaf_zip.dart';
import 'page_asset_cache.dart';
import 'quran_image_client.dart';
import 'quran_image_config.dart';

/// Where the first-run Mushaf download is in its life.
enum MushafDownloadStatus {
  /// Looking at the disk to see what is already there.
  checking,

  /// Downloading and unpacking the set for this device's width.
  downloading,

  /// Every file is in place; confirming each of the 604 pages is a whole page
  /// of this set before the app is allowed to open.
  verifying,

  /// The set is on disk and verified. The app may open.
  complete,

  /// The download could not finish — the host was unreachable, or the disk is
  /// full. The user is offered a manual retry, and the run also retries itself
  /// on a backoff so a connection that comes back resumes on its own.
  failed,
}

/// Gets the Mushaf onto the device the way Quran Android does — one zip of
/// pages for this device's width, one small database of word positions —
/// instead of fetching 604 pages one at a time.
///
/// What a run does, in order, deciding each step from what is already on disk:
///
///  1. **Lines.** If the line images are not all there, download
///     `zips/lines_<W>.zip` and unpack it. The download is resumable (see
///     [QuranImageClient.download]), so a dropped connection costs only what
///     had not arrived yet.
///  2. **Version.** If the pages are there but not stamped as image version
///     [QuranImageConfig.imageVersion] — the host published new images — fetch
///     that version's patch, or the whole set again when none was published.
///  3. **Word positions.** If `lineinfo_<W>.db` is missing, download that.
///  4. **Verify.** Check all 604 pages are whole (see
///     [PageAssetCache.findProblems]); fetch any line that is not on its own.
///
/// So a later launch finds everything in place and finishes at once, offline
/// included, and only a genuinely missing piece is ever downloaded.
///
/// The page and word counts in [downloadedPages] and [verifiedPages] are a
/// presentation of progress: bytes received, then files unpacked, scaled onto
/// the 604 pages the screen counts.
class MushafDownloadController extends ChangeNotifier {
  /// Share of the progress ring the download itself fills; the unpacking fills
  /// the rest.
  static const double _downloadShare = 0.9;

  /// Pages repaired at once, and attempts at each.
  static const int _repairConcurrency = 4;
  static const int _repairAttempts = 3;

  /// Free space kept beyond a download, as Quran Android does.
  static const int _spareBytes = 20 * 1024 * 1024;

  late final MushafPageStore _store;
  late final FreeSpaceProvider? _freeSpace;

  /// Delay before a [failed] run retries itself, multiplied by the attempt
  /// number and capped at 3×. `Duration.zero` disables the self-retry (tests).
  late final Duration _autoRetryBackoff;

  MushafDownloadStatus _status = MushafDownloadStatus.checking;
  int _downloaded = 0;
  int _verified = 0;
  final int _total = Mushaf.pageCount;
  Future<void>? _run;

  /// The constructor's `knownWhole`; good for the first run only.
  bool? _knownWhole;
  Timer? _autoRetryTimer;
  int _autoRetryAttempt = 0;
  bool _disposed = false;

  /// Set when a run ended because what the host serves is not a usable set
  /// (wrong size, mostly truncated): downloading it again, on a timer, would
  /// only repeat tens of megabytes of the same mistake. A manual retry still
  /// runs.
  bool _holdAutoRetry = false;

  /// [knownWhole] is [PageAssetCache.hasEveryLineFile] when the caller already
  /// asked (startup does, off this thread); null looks at the disk here.
  MushafDownloadController({
    required MushafPageStore store,
    FreeSpaceProvider? freeSpace,
    bool? knownWhole,
    @visibleForTesting Duration autoRetryBackoff = const Duration(seconds: 10),
  }) {
    _store = store;
    _freeSpace = freeSpace;
    _autoRetryBackoff = autoRetryBackoff;
    _knownWhole = knownWhole;
    // A store with nothing behind it (tests) has nothing to download.
    if (!_store.isConfigured) {
      _status = MushafDownloadStatus.complete;
      _downloaded = _total;
      _verified = _total;
    } else {
      // Fire-and-forget; [start] is idempotent so the gate widget can await it
      // too without kicking a second run. Even the "already done" case goes
      // through here so the disk is checked before the reader is let in.
      unawaited(start());
    }
  }

  /// A controller frozen in a given state, running nothing — for a widget test
  /// that only needs the screen to show one. [start] on it finishes at once, as
  /// for any store with nothing behind it.
  @visibleForTesting
  MushafDownloadController.preview({
    required MushafDownloadStatus status,
    int downloaded = 0,
    int verified = 0,
  }) : _store = MushafPageStore.unavailable(),
       _freeSpace = null,
       _autoRetryBackoff = Duration.zero,
       _status = status,
       _downloaded = downloaded,
       _verified = verified;

  MushafDownloadStatus get status => _status;

  bool get isComplete => _status == MushafDownloadStatus.complete;

  /// 0.0–1.0 across the whole set. `1.0` once [isComplete].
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

  /// Runs (or resumes) the download. Safe to call repeatedly — a run already
  /// in flight is returned as-is, and a finished run does nothing. The loading
  /// screen's Retry button calls this after a [failed] run; so does the
  /// self-retry timer.
  Future<void> start() {
    if (_status == MushafDownloadStatus.complete) return Future.value();
    _cancelAutoRetry();
    final existing = _run;
    if (existing != null) return existing;
    return _run = _download().whenComplete(() => _run = null);
  }

  Future<void> _download() async {
    final cache = _store.cache;
    final client = _store.client;
    if (!_store.isConfigured || cache == null || client == null) {
      _finish();
      return;
    }

    _set(status: MushafDownloadStatus.checking, downloaded: 0, verified: 0);
    try {
      final wasWhole = _knownWhole ?? cache.hasEveryLineFile;
      _knownWhole = null;
      final needsDownload =
          !wasWhole || !cache.hasVersion(QuranImageConfig.imageVersion);
      final needsLineInfo = !cache.hasLineInfo;
      // Every launch but the first: whole, current and verified before. Done
      // without a wait, so the app's first frame is already the reader, and
      // without dropping a page the store has decoded for it.
      if (!needsDownload &&
          !needsLineInfo &&
          cache.isVerified(QuranImageConfig.imageVersion)) {
        _finish();
        cache.pinWidth().ignore();
        unawaited(_store.removeLegacyPages());
        unawaited(checkForUpdate());
        return;
      }
      // Asked before the download, so a set the host republishes while it
      // arrives is still seen as newer by the next [checkForUpdate].
      final published = needsDownload
          ? await _hostPublished(client, cache.width)
          : null;

      if (needsDownload || needsLineInfo) {
        // Held as a foreground service so the download goes on with the app
        // backgrounded or closed; the disk-decided resume covers a process kill.
        await DownloadKeepAlive.instance.track('Downloading the Mushaf', (
          report,
        ) async {
          void onChange() => report(progress);
          addListener(onChange);
          try {
            _set(status: MushafDownloadStatus.downloading);
            if (!wasWhole) {
              await _fetchSet(cache, client);
            } else if (needsDownload) {
              await _patchOrReplace(cache, client);
            }
            if (needsLineInfo) await _fetchLineInfo(cache, client);
            await _ensureLineInfoReadable(cache, client);
          } finally {
            removeListener(onChange);
          }
        });
      }
      if (_disposed) return;

      // A set that was already verified whole, and has not been touched since,
      // opens at once: the 604-page check is for a fresh or changed set only.
      final alreadyVerified =
          !needsDownload &&
          cache.isVerified(QuranImageConfig.imageVersion) &&
          cache.hasEveryLineFile;
      if (!alreadyVerified) {
        await cache.clearVerified();
        if (!await _verifyAndRepair(cache, client)) {
          _fail();
          return;
        }
        await cache.markVerified(QuranImageConfig.imageVersion);
      }
      if (published != null) await cache.recordPublished(published);
      await cache.pinWidth();
      // Whole and verified: stamp it if the zip came without the marker, and
      // make the store read what is now on disk.
      if (!cache.hasVersion(QuranImageConfig.imageVersion)) {
        await cache.markVersion(QuranImageConfig.imageVersion);
      }
      await _store.reloadFromDisk();
      unawaited(_store.removeLegacyPages());
      _finish();
      // A set that was already here may be older than the host's: look, and
      // bring a newer one in behind the reader.
      if (!needsDownload) unawaited(checkForUpdate());
    } on QuranImageException catch (error) {
      debugPrint('MushafDownloadController: $error');
      _fail();
    } on Object catch (error, stack) {
      // A zip that would not unpack, a disk that would not write: not a
      // network problem, but the same answer — try again from what is on disk.
      debugPrint('MushafDownloadController: $error\n$stack');
      _fail();
    }
  }

  // ---- a newer set -------------------------------------------------------- #

  /// When the host published the set of [width]: the later of its line zip
  /// and its word database. Null when it cannot be asked.
  Future<DateTime?> _hostPublished(QuranImageClient client, int width) async {
    final dates = await Future.wait([
      client.lastModifiedOf(client.zipUrl(width)),
      client.lastModifiedOf(client.lineInfoUrl(width)),
    ]);
    final known = dates.whereType<DateTime>();
    if (known.isEmpty) return null;
    return known.reduce((a, b) => a.isAfter(b) ? a : b);
  }

  /// Asks the host whether it has republished the set (a fixed line) since
  /// the one on this device, and if so downloads it beside the lines being
  /// read and puts it in their place once every line checks out. Nothing
  /// changes when offline, when the host has nothing newer, or when the new
  /// set does not arrive whole — the reader keeps the set it has.
  Future<void> checkForUpdate() {
    if (!isComplete || !_store.isConfigured) return Future.value();
    return _updateRun ??= _update().whenComplete(() => _updateRun = null);
  }

  Future<void>? _updateRun;

  Future<void> _update() async {
    final cache = _store.cache;
    final client = _store.client;
    if (cache == null || client == null) return;
    try {
      final published = await _hostPublished(client, cache.width);
      final installed = cache.publishedAt(QuranImageConfig.imageVersion);
      if (published == null ||
          (installed != null && !published.isAfter(installed))) {
        return;
      }
      debugPrint('MushafDownloadController: host set of $published is newer');

      final next = cache.staging;
      // What an earlier, stopped update left is kept only if it is this one.
      if (next.recordedPublishedAt != published) await next.clear();
      await next.recordPublished(published);

      var whole = false;
      await DownloadKeepAlive.instance.track('Updating the Mushaf', (_) async {
        if (!next.hasEveryLineFile) {
          await _fetchZip(client.zipUrl(next.width), next.zipFile, next.root);
        }
        if (_disposed) return;
        if (!next.hasLineInfo) {
          await _fetchZip(
            client.lineInfoUrl(next.width),
            next.lineInfoZipFile,
            next.databasesDir,
          );
        }
        if (_disposed) return;
        final problems = await next.findProblems();
        // Mostly wrong is the wrong set, not a few lines to fill in.
        if (problems.length >
            Mushaf.pageCount * MushafWidth.linesPerPage ~/ 4) {
          await next.clear();
          return;
        }
        for (final (page, line) in problems.keys) {
          if (_disposed) return;
          await _repairLine(next, client, page, line);
        }
        for (final (page, line) in problems.keys) {
          if (await next.lineProblem(page, line) != null) return;
        }
        whole = true;
      });
      if (!whole || _disposed) return;

      await next.markVerified(QuranImageConfig.imageVersion);
      if (!next.hasVersion(QuranImageConfig.imageVersion)) {
        await next.markVersion(QuranImageConfig.imageVersion);
      }
      await cache.replaceWith(next);
      await _store.reloadFromDisk();
      debugPrint('MushafDownloadController: updated to the set of $published');
    } on Object catch (error) {
      // The old set is untouched; the next launch tries again from what
      // had arrived.
      debugPrint('MushafDownloadController: update: $error');
    }
  }

  // ---- fetching ---------------------------------------------------------- #

  /// The whole set: `images_<W>.zip`, unpacked into [cache].
  Future<void> _fetchSet(PageAssetCache cache, QuranImageClient client) async {
    await _fetchZip(client.zipUrl(cache.width), cache.zipFile, cache.root);
  }

  /// A device that has every page but an older image version: that version's
  /// patch if the host published one, otherwise the whole set again.
  Future<void> _patchOrReplace(
    PageAssetCache cache,
    QuranImageClient client,
  ) async {
    try {
      await _fetchZip(
        client.patchUrl(cache.width, QuranImageConfig.imageVersion),
        cache.patchZipFile(QuranImageConfig.imageVersion),
        cache.root,
      );
    } on QuranImageException catch (error) {
      if (!error.notFound) rethrow;
      await _fetchSet(cache, client);
    }
  }

  /// The word database opens and has rows — a file that does not (an
  /// interrupted unpack, a wrong file) is deleted and fetched once more, since
  /// a page would otherwise draw with no word boxes and no one would know why.
  Future<void> _ensureLineInfoReadable(
    PageAssetCache cache,
    QuranImageClient client,
  ) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final db = await LineInfoDatabase.open(
          cache.lineInfoFile,
          grid: _store.grid,
        );
        try {
          if (await db.glyphCount() > 0) return;
        } finally {
          await db.close();
        }
      } on Object catch (error) {
        debugPrint('MushafDownloadController: lineinfo unreadable ($error)');
      }
      if (attempt == 0) {
        if (await cache.lineInfoFile.exists()) {
          await cache.lineInfoFile.delete();
        }
        await _fetchLineInfo(cache, client);
      }
    }
    throw const QuranImageException('the word positions database is unusable');
  }

  Future<void> _fetchLineInfo(
    PageAssetCache cache,
    QuranImageClient client,
  ) async {
    await _fetchZip(
      client.lineInfoUrl(cache.width),
      cache.lineInfoZipFile,
      cache.databasesDir,
    );
  }

  /// Downloads [url] to [zip], unpacks it into [into], deletes the zip.
  ///
  /// A zip that does not unpack is deleted too, with its `.part`: continuing a
  /// download whose bytes were wrong would only fail again.
  Future<void> _fetchZip(Uri url, File zip, Directory into) async {
    await _store.client!.download(
      url,
      zip,
      isCancelled: () => _disposed,
      onTotal: (total) => _requireSpace(zip, total),
      onProgress: (received, total) {
        if (total <= 0) return;
        _advance(((received / total) * _downloadShare * _total).floor());
      },
    );
    try {
      await extractMushafZip(
        zip,
        into,
        onProgress: (done, total) {
          if (total <= 0) return;
          _advance(
            (_downloadShare * _total).floor() +
                ((done / total) * (1 - _downloadShare) * _total).floor(),
          );
        },
      );
    } on Object {
      for (final f in [zip, File('${zip.path}.part')]) {
        try {
          if (await f.exists()) await f.delete();
        } on FileSystemException {
          // A leftover is overwritten by the next download.
        }
      }
      rethrow;
    }
    if (await zip.exists()) await zip.delete();
  }

  /// Quran Android's `isSpaceAvailable`: the download and what it unpacks to,
  /// plus a margin. Refuses with a `fatal` error — retrying cannot help.
  Future<void> _requireSpace(File zip, int total) async {
    final provider = _freeSpace;
    if (provider == null) return;
    await zip.parent.create(recursive: true);
    final free = await provider.freeBytesAt(zip.parent.path);
    // The zip is stored, not compressed, so it unpacks to about its own size.
    if (free < total * 2 + _spareBytes) {
      throw const QuranImageException(
        'not enough free space for the Mushaf',
        fatal: true,
      );
    }
  }

  // ---- verifying --------------------------------------------------------- #

  /// Checks every line of every page, and fetches the ones that are not whole
  /// one by one — Quran Android's `PartialPageCheckingWorker` and
  /// `MissingPageDownloadWorker`. True when the whole set checks out.
  Future<bool> _verifyAndRepair(
    PageAssetCache cache,
    QuranImageClient client,
  ) async {
    _set(status: MushafDownloadStatus.verifying, verified: 0);
    final problems = await cache.findProblems(
      onProgress: (checked) => _set(verified: checked),
    );
    if (problems.isEmpty) return true;
    debugPrint(
      'MushafDownloadController: ${problems.length} line(s) to repair '
      '(${problems.entries.take(3).map((e) => '${e.key}: ${e.value}').join('; ')})',
    );

    // A set with this much wrong is not worth patching up line by line: it is
    // the wrong set (another width, a zip that stopped half way). Start again.
    final total = Mushaf.pageCount * MushafWidth.linesPerPage;
    if (problems.length > total ~/ 4) {
      await cache.clear();
      _holdAutoRetry = true;
      return false;
    }

    final queue = List<(int, int)>.of(problems.keys);
    Future<void> worker() async {
      while (queue.isNotEmpty && !_disposed) {
        final (page, line) = queue.removeLast();
        await _repairLine(cache, client, page, line);
      }
    }

    await Future.wait([for (var i = 0; i < _repairConcurrency; i++) worker()]);
    if (_disposed) return false;

    for (final (page, line) in problems.keys) {
      if (await cache.lineProblem(page, line) != null) return false;
    }
    return true;
  }

  Future<void> _repairLine(
    PageAssetCache cache,
    QuranImageClient client,
    int page,
    int line,
  ) async {
    for (var attempt = 0; attempt < _repairAttempts; attempt++) {
      try {
        final bytes = await client.fetchLine(cache.width, page, line);
        await cache.writeLine(page, line, bytes);
        if (await cache.lineProblem(page, line) == null) return;
      } on QuranImageException catch (error) {
        debugPrint('MushafDownloadController: page $page line $line: $error');
        if (error.notFound) return;
      }
    }
  }

  // ---- state ------------------------------------------------------------- #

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
    if (_disposed) return;
    _set(status: MushafDownloadStatus.failed);
    if (_holdAutoRetry) {
      _holdAutoRetry = false;
      return;
    }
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

  /// Moves the download count forward to [pages], never back: a run is
  /// several downloads (the set, then the word database) and each reports its
  /// own 0→100, which the ring must not show as it going backwards.
  void _advance(int pages) {
    if (pages > _downloaded) _set(downloaded: pages);
  }

  void _set({MushafDownloadStatus? status, int? downloaded, int? verified}) {
    if (_disposed) return;
    if (status != null) _status = status;
    if (downloaded != null) _downloaded = downloaded.clamp(0, _total);
    if (verified != null) _verified = verified.clamp(0, _total);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelAutoRetry();
    super.dispose();
  }
}
