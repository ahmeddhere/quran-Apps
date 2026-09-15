// PageAssetCache is the on-disk half of the Mushaf page store: a page's PNG
// bytes plus its word geometry, keyed by asset version and page *size* — both
// the render width and the shape the page was laid out to — and wiped whenever
// any of those changes.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/quran/data/page_asset_cache.dart';
import 'package:quran_app/features/quran/domain/page_layout.dart';

/// The Mushaf's natural page shape, as height ÷ width — what these tests open
/// the cache at unless they are specifically about the shape changing.
const double _phi = 1.6180339887498949;

void main() {
  late Directory supportDir;

  setUp(() {
    supportDir = Directory.systemTemp.createTempSync('page_asset_cache_test');
  });

  tearDown(() {
    if (supportDir.existsSync()) supportDir.deleteSync(recursive: true);
  });

  PageLayout layout(int page) => PageLayout(
    pageNumber: page,
    width: 1080,
    height: 1747,
    wordBboxes: [
      const WordBbox(
        lineNumber: 1,
        suraNumber: 2,
        ayahNumber: 6,
        wordPosition: 3,
        minX: 100,
        maxX: 200,
        minY: 30,
        maxY: 90,
      ),
    ],
  );

  test('round-trips image bytes, layout and etags', () async {
    final cache = await PageAssetCache.open(
      supportDir: supportDir,
      assetVersion: '1',
      renderWidth: 1080,
      pageAspect: _phi,
    );

    final bytes = Uint8List.fromList(List.generate(64, (i) => i));
    await cache.write(
      5,
      imageBytes: bytes,
      layout: layout(5),
      imageEtag: '"etag-5"',
    );

    final read = await cache.read(5);
    expect(read, isNotNull);
    expect(read!.imageBytes, bytes);
    expect(read.imageEtag, '"etag-5"');
    expect(read.layout.pageNumber, 5);
    expect(read.layout.width, 1080);
    expect(read.layout.wordBboxes.single.wordPosition, 3);
  });

  test('a page never written reads as a miss', () async {
    final cache = await PageAssetCache.open(
      supportDir: supportDir,
      assetVersion: '1',
      renderWidth: 1080,
      pageAspect: _phi,
    );
    expect(await cache.read(42), isNull);
  });

  test(
    'has() reports whether a page is on disk — no read, no decode',
    () async {
      final cache = await PageAssetCache.open(
        supportDir: supportDir,
        assetVersion: '1',
        renderWidth: 1080,
        pageAspect: _phi,
      );
      expect(cache.has(7), isFalse);

      await cache.write(
        7,
        imageBytes: Uint8List.fromList([1, 2, 3]),
        layout: layout(7),
      );
      expect(cache.has(7), isTrue);
      expect(cache.has(8), isFalse);
    },
  );

  test('isReadable — good entry passes, damaged entries fail', () async {
    final cache = await PageAssetCache.open(
      supportDir: supportDir,
      assetVersion: '1',
      renderWidth: 1080,
      pageAspect: _phi,
    );
    final dir = Directory('${supportDir.path}/mushaf_pages/v1/${PageAssetCache.dirNameFor(1080, _phi)}');

    // Never written.
    expect(await cache.isReadable(1), isFalse);

    // Whole, well-formed.
    await cache.write(
      2,
      imageBytes: Uint8List.fromList(List.generate(64, (i) => i)),
      layout: layout(2),
    );
    expect(await cache.isReadable(2), isTrue);

    // Zero-byte image.
    await cache.write(3, imageBytes: Uint8List(0), layout: layout(3));
    expect(await cache.isReadable(3), isFalse);

    // Layout that is not JSON.
    await cache.write(
      4,
      imageBytes: Uint8List.fromList([1, 2, 3]),
      layout: layout(4),
    );
    await File('${dir.path}/4.layout.json').writeAsString('{ not json');
    expect(await cache.isReadable(4), isFalse);
  });

  test('evict removes a page so it reads as a miss again', () async {
    final cache = await PageAssetCache.open(
      supportDir: supportDir,
      assetVersion: '1',
      renderWidth: 1080,
      pageAspect: _phi,
    );
    await cache.write(
      9,
      imageBytes: Uint8List.fromList([1, 2, 3]),
      layout: layout(9),
    );
    expect(cache.has(9), isTrue);

    await cache.evict(9);

    expect(cache.has(9), isFalse);
    expect(await cache.read(9), isNull);
  });

  test('opening at a new asset version prunes the old one', () async {
    final oldCache = await PageAssetCache.open(
      supportDir: supportDir,
      assetVersion: '1',
      renderWidth: 1080,
      pageAspect: _phi,
    );
    await oldCache.write(
      1,
      imageBytes: Uint8List.fromList([9]),
      layout: layout(1),
    );
    final root = Directory('${supportDir.path}/mushaf_pages');
    expect(Directory('${root.path}/v1').existsSync(), isTrue);

    await PageAssetCache.open(
      supportDir: supportDir,
      assetVersion: '2',
      renderWidth: 1080,
      pageAspect: _phi,
    );
    // prune is fire-and-forget; give it a turn.
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(Directory('${root.path}/v1').existsSync(), isFalse);
    expect(Directory('${root.path}/v2/${PageAssetCache.dirNameFor(1080, _phi)}').existsSync(), isTrue);
  });

  test(
    'opening at a new width prunes the old width but keeps the version',
    () async {
      final narrow = await PageAssetCache.open(
        supportDir: supportDir,
        assetVersion: '1',
        renderWidth: 720,
        pageAspect: _phi,
      );
      await narrow.write(
        1,
        imageBytes: Uint8List.fromList([9]),
        layout: layout(1),
      );
      final root = Directory('${supportDir.path}/mushaf_pages');

      await PageAssetCache.open(
        supportDir: supportDir,
        assetVersion: '1',
        renderWidth: 1080,
        pageAspect: _phi,
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(Directory('${root.path}/v1/${PageAssetCache.dirNameFor(720, _phi)}').existsSync(), isFalse);
      expect(Directory('${root.path}/v1/${PageAssetCache.dirNameFor(1080, _phi)}').existsSync(), isTrue);
    },
  );

  test(
    'opening at a new page shape prunes the old shape, same width',
    () async {
      // The shape is part of what identifies a cached page, not decoration on
      // the directory name: the same width laid out to a different window is a
      // different image, and the word boxes stored beside it are in that
      // image's own pixel space. A device that changed shape and kept the old
      // bytes would draw every highlight on the wrong line.
      const tall = 2.0209;
      final phiCache = await PageAssetCache.open(
        supportDir: supportDir,
        assetVersion: '1',
        renderWidth: 1080,
        pageAspect: _phi,
      );
      await phiCache.write(
        1,
        imageBytes: Uint8List.fromList([9]),
        layout: layout(1),
      );
      final root = Directory('${supportDir.path}/mushaf_pages');
      expect(
        Directory('${root.path}/v1/${PageAssetCache.dirNameFor(1080, _phi)}')
            .existsSync(),
        isTrue,
      );

      final tallCache = await PageAssetCache.open(
        supportDir: supportDir,
        assetVersion: '1',
        renderWidth: 1080,
        pageAspect: tall,
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(
        Directory('${root.path}/v1/${PageAssetCache.dirNameFor(1080, _phi)}')
            .existsSync(),
        isFalse,
      );
      expect(
        Directory('${root.path}/v1/${PageAssetCache.dirNameFor(1080, tall)}')
            .existsSync(),
        isTrue,
      );
      // And the new cache is genuinely empty rather than inheriting the page
      // the old shape had cached.
      expect(tallCache.has(1), isFalse);
    },
  );

  test('two shapes at one width never name the same directory', () {
    // The ladder steps ~2.5%, and the name is written to four places, so no
    // two rungs can round together.
    final names = <String>{
      for (final a in [1.618, 1.6585, 1.7, 2.0209, 2.0714, 2.12])
        PageAssetCache.dirNameFor(1080, a),
    };
    expect(names.length, 6);
    // Still starts with `w`, which is what the prune uses to tell a sibling
    // size directory from anything else under the version.
    expect(names.every((n) => n.startsWith('w1080a')), isTrue);
  });
}
