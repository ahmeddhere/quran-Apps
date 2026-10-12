// PageAssetCache is the on-disk half of the Mushaf page store: a page's PNG
// bytes plus its word geometry, in a directory keyed by render width, the
// fixed φ shape and the server's layout version.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/quran/data/page_asset_cache.dart';
import 'package:quran_app/features/quran/domain/page_layout.dart';

import 'support/fake_png.dart';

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

  test('round-trips image bytes and layout', () async {
    final cache = await PageAssetCache.open(
      supportDir: supportDir,
      renderWidth: 1080,
    );

    final bytes = fakePng(1080, 1747, List.generate(64, (i) => i));
    await cache.write(5, imageBytes: bytes, layout: layout(5));

    final read = await cache.read(5);
    expect(read, isNotNull);
    expect(read!.imageBytes, bytes);
    expect(read.layout.pageNumber, 5);
    expect(read.layout.width, 1080);
    expect(read.layout.wordBboxes.single.wordPosition, 3);
  });

  test('a page never written reads as a miss', () async {
    final cache = await PageAssetCache.open(
      supportDir: supportDir,
      renderWidth: 1080,
    );
    expect(await cache.read(42), isNull);
  });

  test(
    'has() reports whether a page is on disk — no read, no decode',
    () async {
      final cache = await PageAssetCache.open(
        supportDir: supportDir,
        renderWidth: 1080,
      );
      expect(cache.has(7), isFalse);

      await cache.write(
        7,
        imageBytes: fakePng(1080, 1747, [1, 2, 3]),
        layout: layout(7),
      );
      expect(cache.has(7), isTrue);
      expect(cache.has(8), isFalse);
    },
  );

  test('isReadable — good entry passes, damaged entries fail', () async {
    final cache = await PageAssetCache.open(
      supportDir: supportDir,
      renderWidth: 1080,
    );
    final dir = Directory(
      '${supportDir.path}/mushaf_pages/${PageAssetCache.dirNameFor(1080)}',
    );

    // Never written.
    expect(await cache.isReadable(1), isFalse);

    // Whole, well-formed.
    await cache.write(
      2,
      imageBytes: fakePng(1080, 1747, List.generate(64, (i) => i)),
      layout: layout(2),
    );
    expect(await cache.isReadable(2), isTrue);

    // Zero-byte image.
    await cache.write(3, imageBytes: Uint8List(0), layout: layout(3));
    expect(await cache.isReadable(3), isFalse);

    // Layout that is not JSON.
    await cache.write(
      4,
      imageBytes: fakePng(1080, 1747, [1, 2, 3]),
      layout: layout(4),
    );
    await File('${dir.path}/4.layout.json').writeAsString('{ not json');
    expect(await cache.isReadable(4), isFalse);
  });

  test('evict removes a page so it reads as a miss again', () async {
    final cache = await PageAssetCache.open(
      supportDir: supportDir,
      renderWidth: 1080,
    );
    await cache.write(
      9,
      imageBytes: fakePng(1080, 1747, [1, 2, 3]),
      layout: layout(9),
    );
    expect(cache.has(9), isTrue);

    await cache.evict(9);

    expect(cache.has(9), isFalse);
    expect(await cache.read(9), isNull);
  });

  test('pages live under mushaf_pages/w<width>_phi_l<version>/', () async {
    final cache = await PageAssetCache.open(
      supportDir: supportDir,
      renderWidth: 1260,
    );
    await cache.write(
      5,
      imageBytes: fakePng(1080, 1747, [9]),
      layout: layout(5),
    );

    final dir = Directory(
      '${supportDir.path}/mushaf_pages/'
      'w1260_phi_l${PageAssetCache.bundledLayoutVersion}',
    );
    expect(File('${dir.path}/5.png').existsSync(), isTrue);
    expect(File('${dir.path}/5.layout.json').existsSync(), isTrue);
  });

  test('reopening the cache never disturbs pages already on disk', () async {
    final first = await PageAssetCache.open(
      supportDir: supportDir,
      renderWidth: 1080,
    );
    await first.write(
      1,
      imageBytes: fakePng(1080, 1747, [9]),
      layout: layout(1),
    );

    final second = await PageAssetCache.open(
      supportDir: supportDir,
      renderWidth: 1080,
    );
    expect(second.has(1), isTrue);
    expect((await second.read(1))!.imageBytes, fakePng(1080, 1747, [9]));
  });

  test('a page cached at one width is never read back at another', () async {
    final narrow = await PageAssetCache.open(
      supportDir: supportDir,
      renderWidth: 1080,
    );
    await narrow.write(
      1,
      imageBytes: fakePng(1080, 1747, [9]),
      layout: layout(1),
    );

    final wide = await PageAssetCache.open(
      supportDir: supportDir,
      renderWidth: 1260,
    );
    expect(wide.has(1), isFalse);
    expect(await wide.read(1), isNull);
  });

  test(
    'pages an older build cached at a device shape are ignored, not migrated',
    () async {
      // The old flat layout and the old v<version>/w<width>a<aspect> one both
      // held pages laid out to a phone's own window — not φ.
      final root = Directory('${supportDir.path}/mushaf_pages')
        ..createSync(recursive: true);
      await File('${root.path}/12.png').writeAsBytes([1]);
      await File(
        '${root.path}/12.layout.json',
      ).writeAsString(jsonEncodeLayout(layout(12)));
      final legacyDir = Directory('${root.path}/v3/w1080a2.0209')
        ..createSync(recursive: true);
      await File('${legacyDir.path}/13.png').writeAsBytes([2]);
      await File(
        '${legacyDir.path}/13.layout.json',
      ).writeAsString(jsonEncodeLayout(layout(13)));

      final cache = await PageAssetCache.open(
        supportDir: supportDir,
        renderWidth: 1080,
      );

      expect(cache.has(12), isFalse);
      expect(cache.has(13), isFalse);
    },
  );

  test('the ink extent survives the round trip through disk', () async {
    final cache = await PageAssetCache.open(
      supportDir: supportDir,
      renderWidth: 1080,
    );
    final original = PageLayout(
      pageNumber: 50,
      width: 1080,
      height: 1747,
      inkTop: 81.5,
      inkBottom: 1666.25,
      lineHeight: 104.75,
      wordBboxes: layout(50).wordBboxes,
    );
    await cache.write(
      50,
      imageBytes: fakePng(1080, 1747, [1]),
      layout: original,
    );

    final read = (await cache.read(50))!.layout;
    expect(read.pageNumber, original.pageNumber);
    expect(read.width, original.width);
    expect(read.height, original.height);
    expect(read.inkTop, original.inkTop);
    expect(read.inkBottom, original.inkBottom);
    expect(read.lineHeight, original.lineHeight);
    expect(read.inkExtent, isNotNull);
    final word = read.wordBboxes.single;
    final want = original.wordBboxes.single;
    expect(
      [word.suraNumber, word.ayahNumber, word.wordPosition, word.lineNumber],
      [want.suraNumber, want.ayahNumber, want.wordPosition, want.lineNumber],
    );
    expect(
      [word.minX, word.maxX, word.minY, word.maxY],
      [want.minX, want.maxX, want.minY, want.maxY],
    );
  });
}

String jsonEncodeLayout(PageLayout layout) => jsonEncode({
  'page': layout.pageNumber,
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
});
