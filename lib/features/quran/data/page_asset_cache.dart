import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../domain/page_layout.dart';
import 'quran_image_config.dart';

/// One page's cached assets: the image bytes, its layout, and the ETags to
/// revalidate both with.
@immutable
class CachedPageAssets {
  final Uint8List imageBytes;
  final PageLayout layout;
  final String? imageEtag;
  final String? layoutEtag;

  const CachedPageAssets({
    required this.imageBytes,
    required this.layout,
    this.imageEtag,
    this.layoutEtag,
  });
}

/// On-disk store for pages fetched from the `quran-image` server.
///
/// This is a pure cache — every byte here can be re-fetched — so it lives under
/// the app support dir and is safe to wipe. Entries are keyed by
/// `⟨asset version⟩ / ⟨render width + page shape⟩ / ⟨page⟩`, mirroring the
/// server's own cache key, so a new `asset_version` (new fonts, changed layout
/// code) or a device that renders at a different size simply reads a different
/// directory and the stale one is pruned on the next launch.
///
/// The *shape* is in the key as well as the width because a page is laid out to
/// the window it will be read in (see `QuranPageMetadata.readingAspectForDisplay`
/// and the server's aspect ladder): two devices of the same width but different
/// proportions get genuinely different images, and the word boxes cached beside
/// them are in that image's own pixel space.
///
/// Layout on disk:
/// ```
/// <support>/mushaf_pages/v<assetVersion>/w<width>a<aspect>/<page>.png
///                                                 <page>.layout.json
///                                                 <page>.meta.json   { imageEtag, layoutEtag }
/// ```
class PageAssetCache {
  static const String _rootDirName = 'mushaf_pages';

  /// The per-`(version, width, shape)` directory everything is read from and
  /// written to for this session.
  final Directory _dir;

  PageAssetCache._(this._dir);

  /// Opens (creating if needed) the cache directory for [assetVersion] at
  /// [renderWidth] and [pageAspect], and prunes any directory left behind by a
  /// previous version or a different page size — a 604-page cache of PNGs is
  /// not small.
  ///
  /// [pageAspect] should already be a rung of the server's ladder
  /// (`PageAssetManifest.snapAspect`), so the directory name is one of a small
  /// fixed set rather than whatever ratio this panel happens to have.
  ///
  /// Also sweeps image files left in the *kept* directory in a format the app
  /// no longer fetches, so a device upgrading from the WebP build does not
  /// carry 604 dead files it will never read again.
  static Future<PageAssetCache> open({
    required Directory supportDir,
    required String assetVersion,
    required int renderWidth,
    required double pageAspect,
  }) async {
    final root = Directory(p.join(supportDir.path, _rootDirName));
    await root.create(recursive: true);

    final sizeDirName = dirNameFor(renderWidth, pageAspect);
    final versionDir = Directory(p.join(root.path, 'v$assetVersion'));
    final widthDir = Directory(p.join(versionDir.path, sizeDirName));
    await widthDir.create(recursive: true);

    // Awaited, unlike the cross-version prune below: this one lists the very
    // directory the caller is about to write pages into, and a directory
    // listing held open against a page write in flight can fail the atomic
    // rename underneath it — the page then reads as a cache miss and is
    // fetched again. Doing it before the cache is handed out means no write
    // can be in flight. It is one listing of at most a few hundred entries.
    await _pruneStaleFormats(widthDir);

    unawaited(
      _prune(root, keepVersion: 'v$assetVersion', keepWidth: sizeDirName),
    );
    return PageAssetCache._(widthDir);
  }

  /// The directory name for one page size, e.g. `w1080a2.0209`.
  ///
  /// Still starts with `w` so [_prune]'s existing "a sibling size directory"
  /// test keeps working, and the shape is written at four decimal places —
  /// finer than the ladder's ~2.5 % step, so two rungs can never collide, and
  /// fixed, so the same device names the same directory on every launch.
  @visibleForTesting
  static String dirNameFor(int renderWidth, double pageAspect) =>
      'w${renderWidth}a${pageAspect.toStringAsFixed(4)}';

  /// The extension follows [QuranImageConfig.imageFormat] rather than being
  /// spelled out here, so a cached file is always named for what the client
  /// actually asked the server for.
  File _imageFile(int page) =>
      File(p.join(_dir.path, '$page.${QuranImageConfig.imageFormat}'));
  File _layoutFile(int page) => File(p.join(_dir.path, '$page.layout.json'));
  File _metaFile(int page) => File(p.join(_dir.path, '$page.meta.json'));

  /// Whether [page]'s image and layout are both on disk — a cheap existence
  /// check, no read or decode. Used by the initial-download flow to skip pages
  /// a previous, interrupted run already fetched, and to sweep the cache on
  /// launch before trusting the completion flag.
  bool has(int page) =>
      _imageFile(page).existsSync() && _layoutFile(page).existsSync();

  /// Whether [page]'s image and layout are both on disk, the image is
  /// non-empty, and the layout JSON parses to a page with word boxes.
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
      final decoded = jsonDecode(await layoutFile.readAsString());
      if (decoded is! Map<String, dynamic>) return false;
      return PageLayout.fromJson(decoded).wordBboxes.isNotEmpty;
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

      String? imageEtag;
      String? layoutEtag;
      if (_metaFile(page).existsSync()) {
        final meta = jsonDecode(await _metaFile(page).readAsString());
        if (meta is Map<String, dynamic>) {
          imageEtag = meta['imageEtag'] as String?;
          layoutEtag = meta['layoutEtag'] as String?;
        }
      }
      return CachedPageAssets(
        imageBytes: imageBytes,
        layout: layout,
        imageEtag: imageEtag,
        layoutEtag: layoutEtag,
      );
    } on Object catch (error) {
      debugPrint('PageAssetCache: unreadable entry for page $page ($error)');
      return null;
    }
  }

  /// Writes [page]'s assets. Best effort: a cache that cannot be written just
  /// means the next open of this page hits the network again.
  Future<void> write(
    int page, {
    required Uint8List imageBytes,
    required PageLayout layout,
    String? imageEtag,
    String? layoutEtag,
  }) async {
    try {
      await _atomicWrite(_imageFile(page), imageBytes);
      await _atomicWrite(
        _layoutFile(page),
        utf8.encode(jsonEncode(_layoutToJson(page, layout))),
      );
      await _atomicWrite(
        _metaFile(page),
        utf8.encode(
          jsonEncode({'imageEtag': imageEtag, 'layoutEtag': layoutEtag}),
        ),
      );
    } on Object catch (error) {
      debugPrint('PageAssetCache: could not cache page $page ($error)');
    }
  }

  /// Deletes [page]'s cached files (image, layout, meta). Best effort — used by
  /// the first-run verification to force a re-fetch of an entry that turned out
  /// to be truncated or corrupt.
  Future<void> evict(int page) async {
    for (final file in [_imageFile(page), _layoutFile(page), _metaFile(page)]) {
      try {
        if (file.existsSync()) await file.delete();
      } on Object catch (_) {
        // A leftover file just means the next write overwrites it.
      }
    }
  }

  /// Replaces just the stored ETags after a `304` — the bytes are unchanged,
  /// but a fresh validator keeps the next revalidation cheap.
  Future<void> touchEtags(
    int page, {
    String? imageEtag,
    String? layoutEtag,
  }) async {
    try {
      await _atomicWrite(
        _metaFile(page),
        utf8.encode(
          jsonEncode({'imageEtag': imageEtag, 'layoutEtag': layoutEtag}),
        ),
      );
    } on Object catch (_) {
      // A stale ETag just costs one full re-fetch later; nothing to do.
    }
  }

  static Map<String, dynamic> _layoutToJson(int page, PageLayout layout) => {
    'page': page,
    'width': layout.width,
    'height': layout.height,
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

  static Future<void> _atomicWrite(File file, List<int> bytes) async {
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(file.path);
  }

  static Future<void> _prune(
    Directory root, {
    required String keepVersion,
    required String keepWidth,
  }) async {
    try {
      if (!root.existsSync()) return;
      await for (final versionEntity in root.list()) {
        if (versionEntity is! Directory) continue;
        final versionName = p.basename(versionEntity.path);
        if (!versionName.startsWith('v')) continue;
        if (versionName != keepVersion) {
          await versionEntity.delete(recursive: true);
          continue;
        }
        await for (final widthEntity in versionEntity.list()) {
          if (widthEntity is Directory &&
              p.basename(widthEntity.path).startsWith('w') &&
              p.basename(widthEntity.path) != keepWidth) {
            await widthEntity.delete(recursive: true);
          }
        }
      }
    } on Object catch (error) {
      debugPrint('PageAssetCache: could not prune stale caches ($error)');
    }
  }

  /// Deletes page images in [widthDir] that are not in the format the app now
  /// fetches — the WebP files a previously installed build left behind.
  ///
  /// Called from [open] before the cache is handed out, never alongside live
  /// writes — see the note there.
  ///
  /// Only images: the layout and meta JSON beside them are format-agnostic and
  /// still valid, so a re-fetched page reuses them. Named by extension rather
  /// than by listing the formats ever used, so this keeps working if the
  /// format changes again.
  static Future<void> _pruneStaleFormats(Directory widthDir) async {
    const keep = '.${QuranImageConfig.imageFormat}';
    await for (final entity in widthDir.list()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      // `<page>.layout.json` / `<page>.meta.json` are not page images at all,
      // and a `.tmp` is a half-written write in flight.
      if (name.endsWith('.json') || name.endsWith('.tmp')) continue;
      if (p.extension(name) == keep) continue;
      try {
        await entity.delete();
      } on Object catch (_) {
        // A leftover file costs disk, not correctness.
      }
    }
  }
}
