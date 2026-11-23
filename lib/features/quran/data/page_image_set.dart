import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/constants/mushaf.dart';
import 'page_asset_cache.dart';

/// The Madani 1441 Mushaf on disk: one image per page, Quran Android's own
/// format, published by the host under `1441/`.
///
/// ```
/// <root>/width_<W>/page001.png … page604.png   the pages, ink on transparent
/// <root>/width_<W>/.v1                          the zip's version marker
/// <root>/width_<W>/.verified                    all 604 checked whole
/// <root>/width_<W>/.source                      when the host published it
/// <root>/databases/ayahinfo_<W>.db              where every word is
/// <root>/width                                  the width this device chose
/// <root>/update/…                               a newer set, arriving
/// ```
///
/// The host republishes a set at the same addresses (a new print, a fix), so
/// `.source` is what tells the set on a device from the one the host has now.
///
/// Unlike the line set ([PageAssetCache]) a page here has its own height, so
/// its word boxes are page pixels and need no grid.
class PageImageSet {
  /// Where the host keeps this set, under its base URL: `zips/images_<W>.zip`,
  /// `databases/ayahinfo/ayahinfo_<W>.zip` and `<W>/pageNNN.png`.
  static const String hostPrefix = '1439';

  /// The widths the host publishes, narrowest first.
  static const List<int> widths = [370, 479, 544, 740, 892, 1088, 1458];

  /// The widths an earlier host published under `1441/`. A device may still
  /// hold one of these sets: it is read until the current set replaces it
  /// (see `MushafEditionDownloader.checkForUpdate`), never downloaded again.
  static const List<int> retiredWidths = [321, 481, 802, 1031, 1260, 1443];

  /// Whether this is a set the host still publishes.
  bool get isCurrent => widths.contains(width);

  /// How much a set may be scaled **up** to fill a screen before the next
  /// wider one is chosen: 5 % is not visible in the script, and on a 1080
  /// phone it is the difference between 260 MB and 331 MB.
  static const double _upscaleAllowance = 1.05;

  final Directory root;
  final int width;

  const PageImageSet({required this.root, required this.width});

  /// The width for a screen whose shorter physical side is [shortestSidePx].
  static int forShortestSide(double shortestSidePx) {
    for (final width in widths) {
      if (shortestSidePx <= width * _upscaleAllowance) return width;
    }
    return widths.last;
  }

  Directory get pagesDir => Directory(p.join(root.path, 'width_$width'));
  Directory get databasesDir => Directory(p.join(root.path, 'databases'));

  File pageFile(int page) =>
      File(p.join(pagesDir.path, 'page${page.toString().padLeft(3, '0')}.png'));

  File get ayahInfoFile =>
      File(p.join(databasesDir.path, 'ayahinfo_$width.db'));

  File get zipFile => File(p.join(root.path, 'images_$width.zip'));
  File get ayahInfoZipFile => File(p.join(root.path, 'ayahinfo_$width.zip'));

  File get _verifiedMarker => File(p.join(pagesDir.path, '.verified'));
  File get _sourceFile => File(p.join(pagesDir.path, '.source'));

  /// Where a newer set of this width is downloaded while this one is still
  /// read, until [replaceWith] puts it in place.
  PageImageSet get staging =>
      PageImageSet(root: Directory(p.join(root.path, 'update')), width: width);

  // ---- the device's width ------------------------------------------------ #

  static File _widthFile(Directory root) => File(p.join(root.path, 'width'));

  /// The width this device downloaded, or null when it has none.
  static int? pinnedWidth(Directory root) {
    try {
      final file = _widthFile(root);
      if (!file.existsSync()) return null;
      final width = int.tryParse(file.readAsStringSync().trim());
      return widths.contains(width) || retiredWidths.contains(width)
          ? width
          : null;
    } on FileSystemException {
      return null;
    }
  }

  Future<void> pinWidth() async {
    await root.create(recursive: true);
    await _widthFile(root).writeAsString('$width', flush: true);
  }

  // ---- state ------------------------------------------------------------- #

  /// Every page was checked whole and the word database is there: the set can
  /// be read offline.
  bool get isInstalled => _verifiedMarker.existsSync() && hasAyahInfo;

  bool get hasAyahInfo => ayahInfoFile.existsSync();

  Future<void> markVerified() async {
    await pagesDir.create(recursive: true);
    await _verifiedMarker.create();
    await File(p.join(pagesDir.path, '.nomedia')).create();
  }

  /// When the host published the pages on disk: as [recordPublished] wrote
  /// it, or — for a set downloaded before that was kept — the moment it was
  /// checked whole, which can only be later. Null when nothing is here.
  DateTime? get publishedAt {
    try {
      if (_sourceFile.existsSync()) {
        return DateTime.tryParse(_sourceFile.readAsStringSync().trim());
      }
      if (_verifiedMarker.existsSync()) {
        return _verifiedMarker.lastModifiedSync();
      }
    } on FileSystemException {
      // Unknown, as for a set that is not here.
    }
    return null;
  }

  Future<void> recordPublished(DateTime at) async {
    await pagesDir.create(recursive: true);
    await _sourceFile.writeAsString(at.toUtc().toIso8601String(), flush: true);
  }

  /// Puts [next] — a whole set of this width, downloaded at [staging] — in
  /// this one's place, and removes the pages it replaces. Both are renamed
  /// within one folder, so nothing is copied.
  Future<void> replaceWith(PageImageSet next) async {
    final retired = Directory(p.join(root.path, 'retired'));
    if (await retired.exists()) await retired.delete(recursive: true);
    await retired.create(recursive: true);
    if (await pagesDir.exists()) {
      await pagesDir.rename(p.join(retired.path, 'width_$width'));
    }
    if (await ayahInfoFile.exists()) {
      await ayahInfoFile.rename(p.join(retired.path, 'ayahinfo_$width.db'));
    }
    // [next] may be another width (a retired set replaced by a current one):
    // it goes in under its own width, which becomes the device's.
    final placed = PageImageSet(root: root, width: next.width);
    await databasesDir.create(recursive: true);
    if (await placed.pagesDir.exists()) {
      await placed.pagesDir.delete(recursive: true);
    }
    await next.pagesDir.rename(placed.pagesDir.path);
    await next.ayahInfoFile.rename(placed.ayahInfoFile.path);
    if (placed.width != width) await placed.pinWidth();
    for (final leftover in [retired, next.root]) {
      try {
        await leftover.delete(recursive: true);
      } on FileSystemException {
        // Cleared by the next update.
      }
    }
  }

  // ---- checking ---------------------------------------------------------- #

  /// Why [page] is not a whole page of this set, or null when it is: a PNG of
  /// this set's width, complete to its `IEND` chunk.
  Future<String?> pageProblem(int page) async {
    final file = pageFile(page);
    RandomAccessFile? handle;
    try {
      if (!await file.exists()) return 'missing';
      handle = await file.open();
      final length = await handle.length();
      if (length < 57) return 'too short ($length bytes)';
      final size = PageAssetCache.pngSize(await handle.read(24));
      if (size == null) return 'not a PNG';
      if (size.$1 != width) return 'is ${size.$1} wide, not $width';
      await handle.setPosition(length - 12);
      final tail = await handle.read(12);
      if (String.fromCharCodes(tail.sublist(4, 8)) != 'IEND') {
        return 'truncated';
      }
      return null;
    } on FileSystemException catch (error) {
      return 'unreadable (${error.message})';
    } finally {
      await handle?.close();
    }
  }

  /// Every page that is missing or damaged → why; empty when the set is whole.
  Future<Map<int, String>> findProblems({
    void Function(int pagesChecked)? onProgress,
    int concurrency = 8,
  }) async {
    final problems = <int, String>{};
    var next = Mushaf.firstPage;
    var checked = 0;
    Future<void> worker() async {
      while (true) {
        final page = next++;
        if (page > Mushaf.lastPage) return;
        final problem = await pageProblem(page);
        if (problem != null) problems[page] = problem;
        onProgress?.call(++checked);
      }
    }

    await Future.wait([for (var i = 0; i < concurrency; i++) worker()]);
    return problems;
  }

  /// Height of this set's pages, read from page 1's header — every page of a
  /// set is the same size. Null when it cannot be read.
  Future<int?> pageHeight() async {
    try {
      final file = pageFile(Mushaf.firstPage);
      if (!await file.exists()) return null;
      final handle = await file.open();
      try {
        return PageAssetCache.pngSize(await handle.read(24))?.$2;
      } finally {
        await handle.close();
      }
    } on FileSystemException {
      return null;
    }
  }

  /// Everything this set put on disk, downloads in flight included.
  Future<void> clear() async {
    for (final entity in <FileSystemEntity>[
      pagesDir,
      ayahInfoFile,
      zipFile,
      File('${zipFile.path}.part'),
      ayahInfoZipFile,
      File('${ayahInfoZipFile.path}.part'),
    ]) {
      try {
        if (await entity.exists()) await entity.delete(recursive: true);
      } on FileSystemException {
        // Best effort: the next download overwrites a leftover.
      }
    }
  }
}
