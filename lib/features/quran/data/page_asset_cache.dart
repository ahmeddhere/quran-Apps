import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../../core/constants/mushaf.dart';
import '../domain/page_layout.dart';
import 'quran_image_config.dart';

/// One page's cached assets: the image bytes and its layout.
@immutable
class CachedPageAssets {
  final Uint8List imageBytes;
  final PageLayout layout;

  const CachedPageAssets({required this.imageBytes, required this.layout});
}

/// On-disk store for the 604 Mushaf pages fetched from the `quran-image`
/// server.
///
/// Permanent within one *identity*: every page is written once and never
/// re-fetched while it is on disk. The identity is everything that decides
/// what a page image looks like — the width it was rendered at, its shape
/// (always the server's fixed 1:φ) and the server's layout version — and it
/// is the directory the pages live in, so pages of a different width, shape
/// or version can never be read back as this one's.
///
/// Layout on disk:
/// ```
/// <support>/mushaf_pages/w<width>_phi_l<layoutVersion>/<page>.png
///                                                     <page>.layout.json
/// <support>/mushaf_pages/active_w<width>     the set this width reads from
/// ```
///
/// More than one version can sit side by side: when the server moves to a new
/// layout version, the new set is downloaded next to the complete old one,
/// which stays the one the reader shows until every new page is in (see
/// `MushafDownloadController`). [markActive] then points `active_w<width>` at
/// the new set, [openActive] picks it on the next launch, and [pruneExcept]
/// removes the old one.
///
/// Anything an older build left directly under `mushaf_pages/` (a flat
/// `<page>.png`, or a `v<version>/w<width>a<aspect>/` directory) was fetched
/// at a device-specific shape and is deliberately **not** migrated: it is
/// simply ignored, the first-run download fetches the φ pages afresh, and
/// [pruneExcept] deletes it once a φ set is complete.
class PageAssetCache {
  static const String _rootDirName = 'mushaf_pages';

  /// The server `LAYOUT_VERSION` a fresh install downloads when the server's
  /// manifest cannot be read. Normally the app asks the server which version
  /// it is on (`QuranImageClient.fetchLayoutVersion`) and uses that, so a
  /// server change reaches every device without an app release; this only
  /// names the directory to start in before that answer arrives.
  static const int bundledLayoutVersion = 4;

  /// The one page shape the app asks for. Spelled into the directory name so
  /// the cache states what it holds.
  static const String _shape = 'phi';

  static final RegExp _dirPattern = RegExp(r'^w(\d+)_phi_l(\d+)$');

  final Directory _root;
  final Directory _dir;

  /// The render width this set was fetched at.
  final int renderWidth;

  /// The server layout version every page in this set was rendered under.
  final int layoutVersion;

  PageAssetCache._(
    this._root,
    this._dir, {
    required this.renderWidth,
    required this.layoutVersion,
  });

  /// Opens (creating if needed) the cache directory for pages rendered at
  /// [renderWidth] under server [layoutVersion].
  static Future<PageAssetCache> open({
    required Directory supportDir,
    required int renderWidth,
    int layoutVersion = bundledLayoutVersion,
  }) async {
    final root = Directory(p.join(supportDir.path, _rootDirName));
    final dir = Directory(
      p.join(root.path, dirNameFor(renderWidth, layoutVersion: layoutVersion)),
    );
    await dir.create(recursive: true);
    return PageAssetCache._(
      root,
      dir,
      renderWidth: renderWidth,
      layoutVersion: layoutVersion,
    );
  }

  /// The set this device should read from at [renderWidth]:
  ///
  ///  1. the one `active_w<width>` points at, if it is verified — the newest
  ///     set a download finished, even when that is a server roll-back to a
  ///     lower version;
  ///  2. otherwise the highest-version [isVerified] set;
  ///  3. otherwise the highest-version set that is merely [isComplete] — one
  ///     a build finished before verification was recorded.
  ///     `MushafDownloadController` verifies it before anything is pruned
  ///     against it;
  ///  4. otherwise the [bundledLayoutVersion] directory, which the first-run
  ///     download fills (after switching to the server's own version if it
  ///     differs — see `MushafPageStore.retarget`).
  ///
  /// A set that has every file but never passed verification — a background
  /// update that stalled at its last step — is never preferred over a
  /// verified one, so it can never become the set the old one is pruned for.
  static Future<PageAssetCache> openActive({
    required Directory supportDir,
    required int renderWidth,
  }) async {
    final root = Directory(p.join(supportDir.path, _rootDirName));
    final pointer = _activeFile(root, renderWidth);
    if (pointer.existsSync()) {
      try {
        final version = int.parse((await pointer.readAsString()).trim());
        final cache = await open(
          supportDir: supportDir,
          renderWidth: renderWidth,
          layoutVersion: version,
        );
        if (cache.isVerified) return cache;
      } on Object catch (error) {
        debugPrint(
          'PageAssetCache: ignoring unreadable active pointer ($error)',
        );
      }
    }

    if (root.existsSync()) {
      final versions = <int>[
        for (final entity in root.listSync())
          if (entity is Directory)
            if (_dirPattern.firstMatch(p.basename(entity.path))
                case final match?)
              if (int.parse(match.group(1)!) == renderWidth)
                int.parse(match.group(2)!),
      ]..sort((a, b) => b.compareTo(a));
      final candidates = [
        for (final version in versions)
          await open(
            supportDir: supportDir,
            renderWidth: renderWidth,
            layoutVersion: version,
          ),
      ];
      for (final cache in candidates) {
        if (cache.isVerified) return cache;
      }
      for (final cache in candidates) {
        if (cache.isComplete) return cache;
      }
    }

    return open(supportDir: supportDir, renderWidth: renderWidth);
  }

  /// `w<width>_phi_l<layoutVersion>` — the cache identity, see class doc.
  @visibleForTesting
  static String dirNameFor(
    int renderWidth, {
    int layoutVersion = bundledLayoutVersion,
  }) => 'w${renderWidth}_${_shape}_l$layoutVersion';

  static File _activeFile(Directory root, int renderWidth) =>
      File(p.join(root.path, 'active_w$renderWidth'));

  /// Whether all 604 pages have both files on disk — existence only, like
  /// [has]. A set is only ever made the one the reader shows once it is.
  bool get isComplete {
    for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
      if (!has(page)) return false;
    }
    return true;
  }

  File get _verifiedFile => File(p.join(_dir.path, '.verified'));

  /// Whether every page is on disk **and** the whole set passed
  /// verification (each PNG paired with its own layout — see [isReadable]).
  /// Only such a set is ever pruned for.
  bool get isVerified => _verifiedFile.existsSync() && isComplete;

  /// Records that every page was downloaded and verified, and makes this set
  /// the one [openActive] returns for its width from now on.
  Future<void> markActive() async {
    try {
      await _atomicWrite(_verifiedFile, utf8.encode('$layoutVersion'));
      await _atomicWrite(
        _activeFile(_root, renderWidth),
        utf8.encode('$layoutVersion'),
      );
    } on Object catch (error) {
      debugPrint(
        'PageAssetCache: could not mark l$layoutVersion active ($error)',
      );
    }
  }

  /// Deletes everything under `mushaf_pages/` except the sets in [keep] and
  /// the `active_w*` pointers: superseded versions, sets for a width this
  /// device no longer renders at, partial downloads of a version the server
  /// has since left, and anything an older build left behind. Best effort.
  ///
  /// The first set in [keep] is the one being read, and nothing is deleted
  /// unless it [isVerified]: a device never loses its old pages to a
  /// replacement that has not been fully downloaded and verified.
  static Future<void> pruneExcept(List<PageAssetCache> keep) async {
    if (keep.isEmpty || !keep.first.isVerified) return;
    final root = keep.first._root;
    if (!root.existsSync()) return;
    final kept = {for (final cache in keep) p.normalize(cache._dir.path)};
    await for (final entity in root.list()) {
      final name = p.basename(entity.path);
      if (kept.contains(p.normalize(entity.path))) continue;
      if (entity is File && name.startsWith('active_w')) continue;
      try {
        await entity.delete(recursive: true);
      } on Object catch (error) {
        debugPrint('PageAssetCache: could not prune $name ($error)');
      }
    }
  }

  /// The extension follows [QuranImageConfig.imageFormat] rather than being
  /// spelled out here, so a cached file is always named for what the client
  /// actually asked the server for.
  File _imageFile(int page) =>
      File(p.join(_dir.path, '$page.${QuranImageConfig.imageFormat}'));
  File _layoutFile(int page) => File(p.join(_dir.path, '$page.layout.json'));

  /// Whether [page]'s image and layout are both on disk — a cheap existence
  /// check, no read or decode. Used by the initial-download flow to skip pages
  /// a previous, interrupted run already fetched, and to sweep the cache on
  /// launch before trusting the completion flag.
  bool has(int page) =>
      _imageFile(page).existsSync() && _layoutFile(page).existsSync();

  /// The pixel size a PNG declares in its header, or null if [bytes] are not
  /// a PNG. Read straight from the IHDR chunk (bytes 16..23), so it costs
  /// nothing like a decode.
  static (int, int)? pngSize(List<int> bytes) {
    const signature = [137, 80, 78, 71, 13, 10, 26, 10];
    if (bytes.length < 24) return null;
    for (var i = 0; i < signature.length; i++) {
      if (bytes[i] != signature[i]) return null;
    }
    // The first chunk must be IHDR (bytes 12..15).
    if (String.fromCharCodes(bytes.sublist(12, 16)) != 'IHDR') return null;
    int u32(int at) =>
        (bytes[at] << 24) |
        (bytes[at + 1] << 16) |
        (bytes[at + 2] << 8) |
        bytes[at + 3];
    return (u32(16), u32(20));
  }

  /// Why [png] and [layout] are not one page's pair, or null if they are:
  /// the image must be a PNG of exactly the pixel size the layout's word boxes
  /// are measured in. A PNG of one width (or version) beside the layout of
  /// another would put every highlight in the wrong place.
  static String? pairMismatch(List<int> png, PageLayout layout) {
    final size = pngSize(png);
    if (size == null) return 'image is not a PNG';
    final (width, height) = size;
    if (width != layout.width.round() || height != layout.height.round()) {
      return 'image is ${width}x$height but its layout is '
          '${layout.width.round()}x${layout.height.round()}';
    }
    return null;
  }

  /// Why a cached layout's own `layout_version` stamp disagrees with this
  /// set's, or null. A layout written before the stamp existed carries none
  /// and is taken to be its directory's.
  String? _versionMismatch(Map<String, dynamic> json) {
    final stamped = json['layout_version'];
    if (stamped == null || stamped == layoutVersion) return null;
    return 'layout stamped v$stamped in the v$layoutVersion set';
  }

  /// Whether [page]'s image and layout are both on disk, the image is
  /// non-empty, the layout JSON parses to a page with word boxes, and the two
  /// are a pair: the PNG header's size equals the layout's size, and the
  /// layout's version stamp is this set's (see [pairMismatch]).
  ///
  /// Heavier than [has] — it reads and parses the layout — so the first-run
  /// download runs it once over all 604 pages before the Mushaf is declared
  /// ready (see `MushafDownloadController`). It deliberately does **not** decode
  /// the image: that is the reader's job, and a byte-complete PNG that the
  /// server produced decodes. A half-written entry reads as not readable and is
  /// re-fetched, never as an error.
  Future<bool> isReadable(int page) async {
    final imageFile = _imageFile(page);
    final layoutFile = _layoutFile(page);
    if (!imageFile.existsSync() || !layoutFile.existsSync()) return false;
    try {
      if (await imageFile.length() <= 0) return false;
      final header = await _readHeader(imageFile);
      final decoded = jsonDecode(await layoutFile.readAsString());
      if (decoded is! Map<String, dynamic>) return false;
      final layout = PageLayout.fromJson(decoded);
      final mismatch =
          _versionMismatch(decoded) ?? pairMismatch(header, layout);
      if (mismatch != null) {
        debugPrint('PageAssetCache: page $page is not a pair ($mismatch)');
        return false;
      }
      return layout.wordBboxes.isNotEmpty;
    } on Object catch (error) {
      debugPrint('PageAssetCache: page $page not readable ($error)');
      return false;
    }
  }

  /// [page]'s assets if both the image and the layout are on disk and readable,
  /// else null. A half-written or corrupt entry reads as a miss (and is
  /// re-fetched), never as an error.
  Future<CachedPageAssets?> read(int page) async {
    final imageFile = _imageFile(page);
    final layoutFile = _layoutFile(page);
    if (!imageFile.existsSync() || !layoutFile.existsSync()) return null;
    try {
      final imageBytes = await imageFile.readAsBytes();
      if (imageBytes.isEmpty) return null;
      final decoded = jsonDecode(await layoutFile.readAsString());
      if (decoded is! Map<String, dynamic>) return null;
      final layout = PageLayout.fromJson(decoded);
      final mismatch =
          _versionMismatch(decoded) ?? pairMismatch(imageBytes, layout);
      if (mismatch != null) {
        debugPrint('PageAssetCache: page $page is not a pair ($mismatch)');
        return null;
      }
      return CachedPageAssets(imageBytes: imageBytes, layout: layout);
    } on Object catch (error) {
      debugPrint('PageAssetCache: unreadable entry for page $page ($error)');
      return null;
    }
  }

  /// Writes [page]'s assets. Best effort: a cache that cannot be written just
  /// means the next open of this page hits the network again. A PNG and
  /// layout that are not a pair ([pairMismatch]) are refused outright, and
  /// the layout is stamped with this set's version so a read can tell.
  Future<void> write(
    int page, {
    required Uint8List imageBytes,
    required PageLayout layout,
  }) async {
    final mismatch = pairMismatch(imageBytes, layout);
    if (mismatch != null) {
      debugPrint('PageAssetCache: refusing page $page ($mismatch)');
      return;
    }
    try {
      await _atomicWrite(_imageFile(page), imageBytes);
      await _atomicWrite(
        _layoutFile(page),
        utf8.encode(jsonEncode(_layoutToJson(page, layout, layoutVersion))),
      );
    } on Object catch (error) {
      debugPrint('PageAssetCache: could not cache page $page ($error)');
    }
  }

  /// Deletes [page]'s cached files (image, layout). Best effort — used by
  /// the first-run verification to force a re-fetch of an entry that turned out
  /// to be truncated or corrupt.
  Future<void> evict(int page) async {
    for (final file in [_imageFile(page), _layoutFile(page)]) {
      try {
        if (file.existsSync()) await file.delete();
      } on Object catch (_) {
        // A leftover file just means the next write overwrites it.
      }
    }
  }

  /// The inverse of [PageLayout.fromJson] — every field it reads must be
  /// written here, or a page read back from disk loses geometry (the ink
  /// extent the running header and folio are placed by) that the same page
  /// had when it came off the network.
  static Map<String, dynamic> _layoutToJson(
    int page,
    PageLayout layout,
    int layoutVersion,
  ) => {
    'page': page,
    'layout_version': layoutVersion,
    'width': layout.width,
    'height': layout.height,
    if (layout.inkTop != null) 'ink_top': layout.inkTop,
    if (layout.inkBottom != null) 'ink_bottom': layout.inkBottom,
    if (layout.lineHeight != null) 'line_height': layout.lineHeight,
    'words': [
      for (final w in layout.wordBboxes)
        {
          'sura': w.suraNumber,
          'ayah': w.ayahNumber,
          'word': w.wordPosition,
          'line': w.lineNumber,
          'min_x': w.minX,
          'max_x': w.maxX,
          'min_y': w.minY,
          'max_y': w.maxY,
        },
    ],
  };

  /// The width / height every page of this set is rendered at — read from the
  /// first cached layout, since a set holds one width at the server's fixed
  /// shape — or null when nothing is cached yet.
  double? pageAspectRatio() {
    for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
      final file = _layoutFile(page);
      if (!file.existsSync()) continue;
      try {
        final decoded = jsonDecode(file.readAsStringSync());
        if (decoded is! Map<String, dynamic>) continue;
        final width = (decoded['width'] as num).toDouble();
        final height = (decoded['height'] as num).toDouble();
        if (width > 0 && height > 0) return width / height;
      } on Object catch (_) {
        continue;
      }
    }
    return null;
  }

  static Future<List<int>> _readHeader(File file) async {
    final handle = await file.open();
    try {
      return await handle.read(24);
    } finally {
      await handle.close();
    }
  }

  static Future<void> _atomicWrite(File file, List<int> bytes) async {
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(file.path);
  }
}
