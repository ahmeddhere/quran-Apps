import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../../../core/constants/mushaf.dart';
import 'mushaf_width.dart';

/// The Mushaf files of one width on disk — Quran Android's `QuranFileUtils`.
///
/// ```
/// <root>/lines_<W>/<page>/<1..15>.png   the fifteen line images of every page
/// <root>/lines_<W>/.v<N>                "this set is image version N"
/// <root>/databases/lineinfo_<W>.db      where every word is, in those pixels
/// <root>/lines_<W>.zip(.part)           a download in progress
/// ```
///
/// The lines are what a zip extracts to, so this class never writes one except
/// the repair path ([writeLine]): a line that is missing or damaged is fetched
/// on its own and put where the zip would have put it.
///
/// There is exactly one width per install (see [MushafWidth]), so there is no
/// identity beyond it: no version directories, no pointers, nothing to prune. A
/// new image version is the same files replaced in place.
class PageAssetCache {
  /// Where the host keeps the line set, under its base URL.
  static const String hostPrefix = '1441';

  /// Where the set lives, e.g. `<support>/mushaf`.
  final Directory root;

  /// The width of every line image in this set — one of [MushafWidth.buckets].
  final int width;

  const PageAssetCache({required this.root, required this.width});

  int get lineHeight => MushafWidth.lineHeightFor(width);

  Directory get linesDir => Directory(p.join(root.path, 'lines_$width'));
  Directory get databasesDir => Directory(p.join(root.path, 'databases'));

  Directory pageDir(int page) => Directory(p.join(linesDir.path, '$page'));

  /// Line [line] (1 … 15) of [page].
  File lineFile(int page, int line) =>
      File(p.join(linesDir.path, '$page', '$line.png'));

  File get lineInfoFile =>
      File(p.join(databasesDir.path, 'lineinfo_$width.db'));

  File get zipFile => File(p.join(root.path, 'lines_$width.zip'));
  File get lineInfoZipFile => File(p.join(root.path, 'lineinfo_$width.zip'));
  File patchZipFile(int version) =>
      File(p.join(root.path, 'patch_lines_${width}_v$version.zip'));

  // ---- versions ---------------------------------------------------------- #

  /// Whether this set is image version [version] — Quran Android's
  /// `isVersion`: the empty `.v<N>` file the zip carries. Version 1 and below
  /// are true for any set that has its files: there was nothing before the
  /// first version to patch from.
  bool hasVersion(int version) =>
      version <= 1 || File(p.join(linesDir.path, '.v$version')).existsSync();

  /// Stamps [version], for a set that came without the marker.
  Future<void> markVersion(int version) async {
    await linesDir.create(recursive: true);
    await File(p.join(linesDir.path, '.v$version')).create();
    await File(p.join(linesDir.path, '.nomedia')).create();
  }

  /// Whether a full [findProblems] pass already came back clean for image
  /// version [version]. The pass reads the header and tail of all 9,060 lines,
  /// so it is run once, not on every launch.
  bool isVerified(int version) =>
      File(p.join(linesDir.path, '.verified_v$version')).existsSync();

  Future<void> markVerified(int version) async {
    await linesDir.create(recursive: true);
    await File(p.join(linesDir.path, '.verified_v$version')).create();
  }

  // ---- a newer set from the host ----------------------------------------- #

  /// The host republishes the set at the same addresses (a fixed line), so
  /// `.source` — when the host published the lines on disk — is what tells the
  /// set on a device from the one the host has now.
  File get _sourceFile => File(p.join(linesDir.path, '.source'));

  /// When the host published the lines on disk, as [recordPublished] wrote it.
  DateTime? get recordedPublishedAt {
    try {
      if (!_sourceFile.existsSync()) return null;
      return DateTime.tryParse(_sourceFile.readAsStringSync().trim());
    } on FileSystemException {
      return null;
    }
  }

  /// [recordedPublishedAt], or — for a set downloaded before that was kept —
  /// the moment image version [version] was checked whole, which can only be
  /// later. Null when neither is here.
  DateTime? publishedAt(int version) {
    final recorded = recordedPublishedAt;
    if (recorded != null) return recorded;
    try {
      final marker = File(p.join(linesDir.path, '.verified_v$version'));
      if (marker.existsSync()) return marker.lastModifiedSync();
    } on FileSystemException {
      // Unknown, as for a set that is not here.
    }
    return null;
  }

  Future<void> recordPublished(DateTime at) async {
    await linesDir.create(recursive: true);
    await _sourceFile.writeAsString(at.toUtc().toIso8601String(), flush: true);
  }

  /// Where a newer set of this width is downloaded while this one is still
  /// read, until [replaceWith] puts it in place.
  PageAssetCache get staging => PageAssetCache(
    root: Directory(p.join(root.path, 'update')),
    width: width,
  );

  /// Puts [next] — a whole set of this width, downloaded at [staging] — in
  /// this one's place, and removes the lines it replaces.
  Future<void> replaceWith(PageAssetCache next) async {
    final retired = Directory(p.join(root.path, 'retired'));
    if (await retired.exists()) await retired.delete(recursive: true);
    await retired.create(recursive: true);
    if (await linesDir.exists()) {
      await linesDir.rename(p.join(retired.path, 'lines_$width'));
    }
    if (await lineInfoFile.exists()) {
      await lineInfoFile.rename(p.join(retired.path, 'lineinfo_$width.db'));
    }
    await databasesDir.create(recursive: true);
    await next.linesDir.rename(linesDir.path);
    await next.lineInfoFile.rename(lineInfoFile.path);
    for (final leftover in [retired, next.root]) {
      try {
        await leftover.delete(recursive: true);
      } on FileSystemException {
        // Cleared by the next update.
      }
    }
  }

  Future<void> clearVerified() async {
    if (!await linesDir.exists()) return;
    await for (final entity in linesDir.list(followLinks: false)) {
      if (entity is File && p.basename(entity.path).startsWith('.verified_v')) {
        await entity.delete();
      }
    }
  }

  // ---- the device's width ------------------------------------------------ #

  static File _widthFile(Directory root) => File(p.join(root.path, 'width'));

  /// The width this device settled on the last time a set was verified whole,
  /// or null if none was. Read before measuring the screen: a measurement
  /// taken before the first frame can come back empty, or in logical pixels,
  /// and pick another bucket — a whole second set to download for nothing.
  static int? pinnedWidth(Directory root) {
    try {
      final file = _widthFile(root);
      if (!file.existsSync()) return null;
      final width = int.tryParse(file.readAsStringSync().trim());
      return MushafWidth.buckets.contains(width) ? width : null;
    } on FileSystemException {
      return null;
    }
  }

  /// Makes [width] the one [pinnedWidth] returns from now on.
  Future<void> pinWidth() async {
    await root.create(recursive: true);
    await _widthFile(root).writeAsString('$width', flush: true);
  }

  // ---- files ------------------------------------------------------------- #

  bool hasLine(int page, int line) => lineFile(page, line).existsSync();

  /// Quran Android's `haveAllImages`: every page has a folder with its fifteen
  /// lines. A count of files, not a check of each — [findProblems] is the real
  /// one.
  bool get hasEveryLineFile {
    if (!linesDir.existsSync()) return false;
    for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
      final dir = pageDir(page);
      if (!dir.existsSync()) return false;
      var count = 0;
      for (final entity in dir.listSync(followLinks: false)) {
        if (entity is File && entity.path.endsWith('.png')) count++;
      }
      if (count < MushafWidth.linesPerPage) return false;
    }
    return true;
  }

  /// [hasEveryLineFile] on another isolate. It lists 604 folders — over 100 ms
  /// on a low-end phone — so startup asks here and keeps its own thread free.
  Future<bool> checkEveryLineFile() {
    final root = this.root.path;
    final width = this.width;
    return Isolate.run(
      () =>
          PageAssetCache(root: Directory(root), width: width).hasEveryLineFile,
    );
  }

  bool get hasLineInfo => lineInfoFile.existsSync();

  /// Writes one line the way the zip would have, atomically, so a line that is
  /// half written is never mistaken for a line.
  Future<void> writeLine(int page, int line, Uint8List bytes) async {
    await pageDir(page).create(recursive: true);
    final target = lineFile(page, line);
    final tmp = File('${target.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(target.path);
  }

  Future<void> deleteLine(int page, int line) async {
    final file = lineFile(page, line);
    if (await file.exists()) await file.delete();
  }

  /// The pixel size a PNG declares in its header, or null if [bytes] are not a
  /// PNG. Read straight from the IHDR chunk, so it costs nothing like a decode.
  static (int, int)? pngSize(List<int> bytes) {
    const signature = [137, 80, 78, 71, 13, 10, 26, 10];
    if (bytes.length < 24) return null;
    for (var i = 0; i < signature.length; i++) {
      if (bytes[i] != signature[i]) return null;
    }
    if (String.fromCharCodes(bytes.sublist(12, 16)) != 'IHDR') return null;
    int u32(int at) =>
        (bytes[at] << 24) |
        (bytes[at + 1] << 16) |
        (bytes[at + 2] << 8) |
        bytes[at + 3];
    return (u32(16), u32(20));
  }

  /// Whether line [line] of [page] is on disk as a complete image of this set:
  /// a PNG of exactly `width × lineHeight`, whole to its last chunk.
  ///
  /// Stronger than Quran Android's `QuranPartialPageChecker`, which decodes
  /// every page at 1/16 scale and looks for a blank last few rows: the end of a
  /// PNG is a fixed `IEND` chunk, so a truncated file — the thing that check
  /// exists to find — is recognised by its tail, and one that was the wrong
  /// size to begin with (another width's line, say) by its header.
  Future<String?> lineProblem(int page, int line) async {
    final file = lineFile(page, line);
    RandomAccessFile? handle;
    try {
      if (!await file.exists()) return 'missing';
      handle = await file.open();
      final length = await handle.length();
      if (length < 57) return 'too short to be a line ($length bytes)';
      final header = await handle.read(24);
      final size = pngSize(header);
      if (size == null) return 'not a PNG';
      if (size.$1 != width || size.$2 != lineHeight) {
        return 'is ${size.$1}x${size.$2}, not ${width}x$lineHeight';
      }
      await handle.setPosition(length - 12);
      final tail = await handle.read(12);
      if (String.fromCharCodes(tail.sublist(4, 8)) != 'IEND') {
        return 'truncated (no IEND chunk)';
      }
      return null;
    } on FileSystemException catch (error) {
      return 'unreadable (${error.message})';
    } finally {
      await handle?.close();
    }
  }

  /// Every line of [page] that is missing or damaged: row (1 … 15) → why.
  Future<Map<int, String>> pageProblems(int page) async {
    final problems = <int, String>{};
    for (var line = 1; line <= MushafWidth.linesPerPage; line++) {
      final problem = await lineProblem(page, line);
      if (problem != null) problems[line] = problem;
    }
    return problems;
  }

  /// Every line that is missing or damaged, as `(page, line)` → why — empty
  /// when the set is whole. Run once the files are in place, before the Mushaf
  /// is opened. [onProgress] counts pages checked.
  Future<Map<(int, int), String>> findProblems({
    void Function(int pagesChecked)? onProgress,
    int concurrency = 8,
  }) async {
    final problems = <(int, int), String>{};
    var next = Mushaf.firstPage;
    var checked = 0;
    Future<void> worker() async {
      while (true) {
        final page = next++;
        if (page > Mushaf.lastPage) return;
        final found = await pageProblems(page);
        found.forEach((line, why) => problems[(page, line)] = why);
        onProgress?.call(++checked);
      }
    }

    await Future.wait([for (var i = 0; i < concurrency; i++) worker()]);
    return problems;
  }

  /// Removes everything for this width — the lines, their markers, the database
  /// and any download in flight — so the next run starts from nothing. For a set
  /// that turned out not to be a set.
  Future<void> clear() async {
    for (final entity in [linesDir, lineInfoFile]) {
      try {
        if (await entity.exists()) await entity.delete(recursive: true);
      } on FileSystemException {
        // Best effort: a leftover is overwritten by the next extraction.
      }
    }
    for (final file in [zipFile, lineInfoZipFile]) {
      for (final f in [file, File('${file.path}.part')]) {
        try {
          if (await f.exists()) await f.delete();
        } on FileSystemException {
          // As above.
        }
      }
    }
  }
}
