import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/constants/mushaf.dart';
import '../../../core/platform/download_keep_alive.dart';
import '../../audio/domain/free_space_provider.dart';
import 'ayah_info_database.dart';
import 'mushaf_page_store.dart';
import 'mushaf_zip.dart';
import 'page_image_set.dart';
import 'quran_image_client.dart';

/// Where the Madani set is on this device.
enum MushafEditionStatus {
  /// Not on the device, and nothing running.
  absent,

  /// The zips are arriving and unpacking ([MushafEditionDownloader.progress]).
  downloading,

  /// Every file is in place; checking each of the 604 pages is whole.
  verifying,

  /// On the device, checked, ready to read offline.
  installed,

  /// The last run stopped — no connection, a full disk. A tap starts again
  /// from what had already arrived.
  failed,
}

/// Downloads the Madani 1441 Mushaf (see [PageImageSet]) when the reader
/// chooses it — the classic set is the one every install already has, so
/// this one is only ever fetched on request.
///
/// A run: when none of its pages are on the device yet, the page zip for this
/// device's width — the whole Mushaf in one download — then the word
/// database, each resumable and unpacked as it lands. Then all 604 pages are
/// checked, and any that are missing or damaged, however many, are fetched
/// as single page files. Held as a foreground service so a few hundred
/// megabytes go on with the app in the background.
///
/// Once installed, [checkForUpdate] asks the host whether it has published a
/// newer set at the same addresses; if so the new one is fetched the same
/// way into [PageImageSet.staging] while the old pages are still read, and
/// put in their place only once all 604 check out.
class MushafEditionDownloader extends ChangeNotifier {
  /// Share of the progress the page zip fills; the word database is small.
  static const double _pagesShare = 0.95;

  /// Single pages fetched at once while filling in missing ones.
  static const int _repairConcurrency = 4;

  static const int _spareBytes = 20 * 1024 * 1024;

  final MushafPageStore _store;
  final FreeSpaceProvider? _freeSpace;

  MushafEditionStatus _status = MushafEditionStatus.absent;
  double _progress = 0;
  int? _sizeBytes;
  Future<void>? _run;
  Future<void>? _updateRun;
  bool _updating = false;
  bool _updateFailed = false;
  double _updateProgress = 0;
  bool _cancelled = false;
  bool _disposed = false;

  MushafEditionDownloader({
    required MushafPageStore store,
    FreeSpaceProvider? freeSpace,
  }) : _store = store,
       _freeSpace = freeSpace {
    if (_store.madaniSet?.isInstalled ?? false) {
      _status = MushafEditionStatus.installed;
      _progress = 1;
    }
  }

  MushafEditionStatus get status => _status;

  bool get isInstalled => _status == MushafEditionStatus.installed;

  bool get isBusy =>
      _status == MushafEditionStatus.downloading ||
      _status == MushafEditionStatus.verifying;

  /// 0.0–1.0 through the current step.
  double get progress => _progress;

  /// A newer set from the host is arriving, beside the one being read.
  bool get isUpdating => _updating;

  /// 0.0–1.0 through that update.
  double get updateProgress => _updateProgress;

  /// The last update stopped; the set on the device is still the old one,
  /// and the next [checkForUpdate] goes on from what had arrived.
  bool get updateFailed => _updateFailed;

  /// What the download costs, once the host has said — the page zip and the
  /// word database together. Null until [loadSize] has an answer.
  int? get sizeBytes => _sizeBytes;

  /// Asks the host what the download weighs, once.
  Future<void> loadSize() async {
    if (_sizeBytes != null) return;
    final set = _store.madaniSet;
    final client = _store.client;
    if (set == null || client == null) return;
    final sizes = await Future.wait([
      client.sizeOf(client.imagesZipUrl(set.width)),
      client.sizeOf(client.ayahInfoUrl(set.width)),
    ]);
    if (sizes[0] == null) return;
    _sizeBytes = sizes[0]! + (sizes[1] ?? 0);
    _notify();
  }

  /// Downloads the set, or carries on with one that stopped. A run already
  /// going is returned as it is; an installed set does nothing.
  Future<void> start() {
    if (isInstalled) return Future.value();
    final existing = _run;
    if (existing != null) return existing;
    _cancelled = false;
    return _run = _download().whenComplete(() => _run = null);
  }

  /// Stops the run in flight. What already arrived stays on disk, so the next
  /// [start] goes on from there.
  void cancel() => _cancelled = true;

  bool get _stopped => _cancelled || _disposed;

  Future<void> _download() async {
    final set = _store.madaniSet;
    final client = _store.client;
    if (set == null || client == null) {
      _set(MushafEditionStatus.failed);
      return;
    }
    _set(MushafEditionStatus.downloading, progress: 0);
    try {
      await DownloadKeepAlive.instance.track('Downloading the Madani Mushaf', (
        report,
      ) async {
        void onChange() => report(_progress);
        addListener(onChange);
        try {
          await _fetchFiles(set, client, (v) => _set(null, progress: v));
        } finally {
          removeListener(onChange);
        }
      });
      if (_stopped) return _set(MushafEditionStatus.absent, progress: 0);

      _set(MushafEditionStatus.verifying, progress: 0);
      if (!await _verifyAndRepair(
        set,
        client,
        (v) => _set(null, progress: v),
      )) {
        return _set(MushafEditionStatus.failed);
      }
      await set.markVerified();
      final published = await _hostPublished(client, set.width);
      if (published != null) await set.recordPublished(published);
      await set.pinWidth();
      _set(MushafEditionStatus.installed, progress: 1);
    } on Object catch (error) {
      debugPrint('MushafEditionDownloader: $error');
      _set(
        _cancelled ? MushafEditionStatus.absent : MushafEditionStatus.failed,
        progress: 0,
      );
    }
  }

  /// The page zip when [set] has none of its pages yet, and the word database
  /// when it has none that opens: progress 0–1 through [onProgress].
  Future<void> _fetchFiles(
    PageImageSet set,
    QuranImageClient client,
    void Function(double) onProgress,
  ) async {
    // The zip is the first download — the whole Mushaf at once. A set that
    // already has pages has the rest filled in page by page afterwards.
    if ((await set.findProblems()).length == Mushaf.pageCount) {
      await _fetchZip(
        client,
        client.imagesZipUrl(set.width),
        set.zipFile,
        set.root,
        onProgress,
        from: 0,
        to: _pagesShare,
      );
    }
    if (!set.hasAyahInfo || !await _ayahInfoReadable(set)) {
      await _fetchZip(
        client,
        client.ayahInfoUrl(set.width),
        set.ayahInfoZipFile,
        set.databasesDir,
        onProgress,
        from: _pagesShare,
        to: 1,
      );
      if (!await _ayahInfoReadable(set)) {
        throw const QuranImageException('the word database is unusable');
      }
    }
  }

  /// When the host published the set of [width]: the later of its page zip
  /// and its word database. Null when it cannot be asked.
  Future<DateTime?> _hostPublished(QuranImageClient client, int width) async {
    final dates = await Future.wait([
      client.lastModifiedOf(client.imagesZipUrl(width)),
      client.lastModifiedOf(client.ayahInfoUrl(width)),
    ]);
    final known = dates.whereType<DateTime>();
    if (known.isEmpty) return null;
    return known.reduce((a, b) => a.isAfter(b) ? a : b);
  }

  // ---- a newer set -------------------------------------------------------- #

  /// Asks the host whether it has a newer set than the one installed, and if
  /// so downloads it beside it and puts it in its place. Does nothing when no
  /// set is installed, offline, or while one is already arriving.
  Future<void> checkForUpdate() {
    final existing = _updateRun;
    if (existing != null) return existing;
    if (!isInstalled || isBusy) return Future.value();
    _cancelled = false;
    return _updateRun = _update().whenComplete(() => _updateRun = null);
  }

  Future<void> _update() async {
    final set = _store.madaniSet;
    final client = _store.client;
    if (set == null || client == null) return;
    // A set of a width the host no longer publishes is replaced by the
    // current set for this screen, whatever its date.
    final width = set.isCurrent ? set.width : _store.madaniWidthForScreen;
    final published = await _hostPublished(client, width);
    final installed = set.isCurrent ? set.publishedAt : null;
    if (published == null ||
        (installed != null && !published.isAfter(installed))) {
      return;
    }

    final next = PageImageSet(root: set.staging.root, width: width);
    // What an earlier, stopped update left is kept only if it is this one.
    if (next.publishedAt != published) await next.clear();
    await next.recordPublished(published);

    void report(double v) {
      _updateProgress = v.clamp(0.0, 1.0);
      _notify();
    }

    _updating = true;
    _updateFailed = false;
    report(0);
    try {
      var whole = false;
      await DownloadKeepAlive.instance.track('Updating the Madani Mushaf', (
        keepAlive,
      ) async {
        void onChange() => keepAlive(_updateProgress);
        addListener(onChange);
        try {
          await _fetchFiles(next, client, (v) => report(v * .9));
          if (_stopped) return;
          whole = await _verifyAndRepair(
            next,
            client,
            (v) => report(.9 + v * .1),
          );
        } finally {
          removeListener(onChange);
        }
      });
      if (_stopped) return;
      if (!whole) {
        _updateFailed = true;
        return;
      }
      await next.markVerified();
      await _store.replaceMadaniSet(next);
      report(1);
    } on Object catch (error) {
      debugPrint('MushafEditionDownloader: update: $error');
      _updateFailed = !_stopped;
    } finally {
      _updating = false;
      _notify();
    }
  }

  /// Downloads [url] to [zip] and unpacks it into [into], filling progress
  /// from [from] to [to].
  Future<void> _fetchZip(
    QuranImageClient client,
    Uri url,
    File zip,
    Directory into,
    void Function(double) onProgress, {
    required double from,
    required double to,
  }) async {
    final span = to - from;
    await client.download(
      url,
      zip,
      isCancelled: () => _stopped,
      onTotal: (total) => _requireSpace(zip, total),
      onProgress: (received, total) {
        if (total > 0) {
          onProgress(from + received / total * span * .9);
        }
      },
    );
    try {
      await extractMushafZip(
        zip,
        into,
        onProgress: (done, total) {
          if (total > 0) {
            onProgress(from + span * (.9 + done / total * .1));
          }
        },
      );
    } finally {
      for (final f in [zip, File('${zip.path}.part')]) {
        try {
          if (await f.exists()) await f.delete();
        } on FileSystemException {
          // Overwritten by the next run.
        }
      }
    }
  }

  Future<bool> _ayahInfoReadable(PageImageSet set) async {
    try {
      final db = await AyahInfoDatabase.open(set.ayahInfoFile);
      try {
        return await db.glyphCount() > 0;
      } finally {
        await db.close();
      }
    } on Object {
      return false;
    }
  }

  /// Every page checked; each one missing or damaged — however many — fetched
  /// as a single page file. True when the set checks out.
  Future<bool> _verifyAndRepair(
    PageImageSet set,
    QuranImageClient client,
    void Function(double) onProgress,
  ) async {
    final problems = await set.findProblems(
      onProgress: (checked) => onProgress(checked / Mushaf.pageCount),
    );
    if (problems.isEmpty) return true;
    final queue = problems.keys.toList();
    var fetched = 0;
    Future<void> worker() async {
      while (queue.isNotEmpty && !_stopped) {
        final page = queue.removeLast();
        try {
          final bytes = await client.fetchPageImage(set.width, page);
          final file = set.pageFile(page);
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes, flush: true);
        } on QuranImageException catch (error) {
          debugPrint('MushafEditionDownloader: page $page: $error');
        }
        onProgress(++fetched / problems.length);
      }
    }

    await Future.wait([for (var i = 0; i < _repairConcurrency; i++) worker()]);
    for (final page in problems.keys) {
      if (await set.pageProblem(page) != null) return false;
    }
    return true;
  }

  Future<void> _requireSpace(File zip, int total) async {
    final provider = _freeSpace;
    if (provider == null) return;
    await zip.parent.create(recursive: true);
    final free = await provider.freeBytesAt(zip.parent.path);
    if (free < total * 2 + _spareBytes) {
      throw const QuranImageException(
        'not enough free space for the Madani Mushaf',
        fatal: true,
      );
    }
  }

  void _set(MushafEditionStatus? status, {double? progress}) {
    if (status != null) _status = status;
    if (progress != null) _progress = progress.clamp(0.0, 1.0);
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
