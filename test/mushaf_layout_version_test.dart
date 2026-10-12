// How a device follows the quran-image server's layout version, end to end
// over a real temp directory and a fake server:
//
//  * a fresh install downloads the version the server is on, not the bundled
//    one;
//  * a device with a complete set opens on it at once, downloads the server's
//    new version in the background without closing the gate, and keeps
//    reading the old set until the new one is complete;
//  * the next launch opens the new set and deletes the old one;
//  * a page rendered under another version than the set being built is never
//    written into it.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Rect, Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/features/quran/data/mushaf_download_controller.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/data/page_asset_cache.dart';
import 'package:quran_app/features/quran/data/quran_image_client.dart';
import 'package:quran_app/features/quran/presentation/page_fit.dart';

import 'support/fake_png.dart';

const int _width = 1092;

/// A quran-image server that renders under [version]. [headerVersion]
/// overrides the `X-Layout-Version` its page responses carry (a server that
/// moved on mid-download); [offline] makes every request fail.
class _Server {
  int version;
  int? headerVersion;

  /// Overrides the `X-Layout-Version` on layout responses only — an image and
  /// a layout that disagree.
  int? layoutHeaderVersion;

  /// Sends no `X-Layout-Version` at all.
  bool omitVersionHeader = false;

  /// The width the image is rendered at, when it should not match the layout.
  int imageWidth = _width;

  bool offline = false;
  final Map<String, int> requests = {};

  _Server(this.version);

  http.Client get client => MockClient((request) async {
    final path = request.url.path;
    requests.update(path, (n) => n + 1, ifAbsent: () => 1);
    if (offline) throw const SocketException('offline');
    if (path == '/v1/manifest') {
      return http.Response(jsonEncode({'layout_version': version}), 200);
    }
    final imageVersion = headerVersion ?? version;
    final layoutVersion = layoutHeaderVersion ?? imageVersion;
    Map<String, String> header(int v) =>
        omitVersionHeader ? {} : {'x-layout-version': '$v'};
    final page = int.parse(path.split('/')[3]);
    if (path.endsWith('/layout')) {
      final headers = header(layoutVersion);
      return http.Response(
        jsonEncode({
          'page': page,
          'width': _width,
          'height': 1766,
          'words': [
            {
              'sura': 1,
              'ayah': 1,
              'word': 1,
              'line': 1,
              'min_x': 1,
              'max_x': 2,
              'min_y': 1,
              'max_y': 2,
            },
          ],
        }),
        200,
        headers: headers,
      );
    }
    // The bytes say which version rendered them, so a test can tell sets apart.
    return http.Response.bytes(
      fakePng(imageWidth, (imageWidth * 1.6180339887498949).floor(), [
        version,
        imageVersion,
      ]),
      200,
      headers: header(imageVersion),
    );
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory supportDir;
  setUp(() {
    supportDir = Directory.systemTemp.createTempSync('mushaf_layout_version');
  });
  tearDown(() {
    if (supportDir.existsSync()) supportDir.deleteSync(recursive: true);
  });

  Directory dirFor(int version) => Directory(
    '${supportDir.path}/mushaf_pages/'
    '${PageAssetCache.dirNameFor(_width, layoutVersion: version)}',
  );

  /// What `MushafPageStore.open` does at launch, against [supportDir].
  Future<MushafPageStore> launch(_Server server) async => MushafPageStore.test(
    client: QuranImageClient(
      baseUrl: Uri.parse('http://server'),
      client: server.client,
    ),
    cache: await PageAssetCache.openActive(
      supportDir: supportDir,
      renderWidth: _width,
    ),
    renderWidth: _width,
    supportDir: supportDir,
  );

  MushafDownloadController controllerFor(MushafPageStore store) =>
      MushafDownloadController(
        store: store,
        retryBackoff: Duration.zero,
        passBackoff: Duration.zero,
        autoRetryBackoff: Duration.zero,
      );

  Future<void> settle(
    bool Function() done, {
    Duration timeout = const Duration(seconds: 60),
  }) async {
    final end = DateTime.now().add(timeout);
    while (!done()) {
      if (DateTime.now().isAfter(end)) fail('condition not met in $timeout');
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  /// Lets an unawaited background check finish.
  Future<void> drain() =>
      Future<void>.delayed(const Duration(milliseconds: 200));

  /// The first byte of a cached image: which version the fake server rendered.
  int bytesVersionOnDisk(int version, int page) => File(
    '${dirFor(version).path}/$page.png',
  ).readAsBytesSync()[fakePngHeaderLength];

  test('a fresh install downloads the version the server is on', () async {
    final server = _Server(7); // not the bundled version
    final store = await launch(server);
    final controller = controllerFor(store);
    await settle(() => controller.isComplete);

    expect(store.layoutVersion, 7);
    expect(dirFor(7).existsSync(), isTrue);
    expect(
      File('${dirFor(7).path}/${Mushaf.lastPage}.png').existsSync(),
      isTrue,
    );
    expect(
      File(
        '${supportDir.path}/mushaf_pages/active_w$_width',
      ).readAsStringSync(),
      '7',
    );
    controller.dispose();
    await drain();
  });

  test('a server bump is downloaded in the background, then switched to on '
      'the next launch, and the old set is deleted', () async {
    final server = _Server(3);

    // Launch 1: first run on version 3.
    var store = await launch(server);
    var controller = controllerFor(store);
    await settle(() => controller.isComplete);
    await drain();
    expect(store.layoutVersion, 3);
    controller.dispose();

    // The server moves to version 4.
    server.version = 4;

    // Launch 2: opens on the complete v3 set at once — the gate never closes —
    // and builds v4 beside it.
    store = await launch(server);
    controller = controllerFor(store);
    expect(store.layoutVersion, 3);
    final statuses = <MushafDownloadStatus>{};
    controller.addListener(() => statuses.add(controller.status));
    await settle(() => controller.updateReady);

    expect(statuses, {MushafDownloadStatus.complete});
    expect(controller.isComplete, isTrue);
    expect(store.layoutVersion, 3, reason: 'reader keeps the old set');
    expect(dirFor(3).existsSync(), isTrue);
    for (final page in [1, 300, Mushaf.lastPage]) {
      expect(bytesVersionOnDisk(3, page), 3);
      expect(bytesVersionOnDisk(4, page), 4);
    }
    controller.dispose();

    // Launch 3: opens the v4 set, and clears v3 away.
    store = await launch(server);
    controller = controllerFor(store);
    expect(store.layoutVersion, 4);
    await settle(() => !dirFor(3).existsSync());
    expect(controller.isComplete, isTrue);
    expect(dirFor(4).existsSync(), isTrue);
    controller.dispose();
    await drain();
  });

  test('a page rendered under another version never joins the set being '
      'built', () async {
    final server = _Server(3);
    var store = await launch(server);
    var controller = controllerFor(store);
    await settle(() => controller.isComplete);
    await drain();
    controller.dispose();

    // The manifest says 4, but every page comes back stamped 5: the server
    // moved on again mid-download.
    server
      ..version = 4
      ..headerVersion = 5;
    store = await launch(server);
    controller = controllerFor(store);
    // The update starts (targeting 4), every page is refused, and it gives up.
    await settle(() => controller.updateTargetVersion == 4);
    await settle(() => controller.updateTargetVersion == null);

    expect(controller.updateReady, isFalse);
    expect(store.layoutVersion, 3);
    final written = dirFor(4).existsSync()
        ? dirFor(4).listSync().whereType<File>().length
        : 0;
    expect(written, 0, reason: 'no v5 page may land in the v4 set');
    controller.dispose();
    await drain();
  });

  test('offline, a device with a complete set opens on it and deletes '
      'nothing', () async {
    final server = _Server(3);
    var store = await launch(server);
    var controller = controllerFor(store);
    await settle(() => controller.isComplete);
    await drain();
    controller.dispose();

    // A stray directory a prune would remove.
    final stray = Directory('${supportDir.path}/mushaf_pages/w999_phi_l1')
      ..createSync(recursive: true);

    server.offline = true;
    store = await launch(server);
    controller = controllerFor(store);
    expect(controller.isComplete, isTrue);
    expect(store.layoutVersion, 3);
    await drain();
    expect(stray.existsSync(), isTrue);
    expect(controller.updateReady, isFalse);
    controller.dispose();
  });

  test('offline on a fresh install, the download fails rather than '
      'claiming a set', () async {
    final server = _Server(3)..offline = true;
    final store = await launch(server);
    final controller = controllerFor(store);
    await settle(() => controller.status == MushafDownloadStatus.failed);
    expect(
      File('${supportDir.path}/mushaf_pages/active_w$_width').existsSync(),
      isFalse,
    );
    controller.dispose();
  });

  group('PageAssetCache.openActive', () {
    Future<PageAssetCache> fill(int version) async {
      final cache = await PageAssetCache.open(
        supportDir: supportDir,
        renderWidth: _width,
        layoutVersion: version,
      );
      for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
        File(
          '${dirFor(version).path}/$page.png',
        ).writeAsBytesSync(fakePng(_width, 1766, [version]));
        File(
          '${dirFor(version).path}/$page.layout.json',
        ).writeAsStringSync('{}');
      }
      return cache;
    }

    Future<int> active() async => (await PageAssetCache.openActive(
      supportDir: supportDir,
      renderWidth: _width,
    )).layoutVersion;

    test('with nothing on disk, starts in the bundled version', () async {
      expect(await active(), PageAssetCache.bundledLayoutVersion);
    });

    test('prefers the set the pointer names, even a lower version', () async {
      await fill(5);
      final rolledBack = await fill(3);
      await rolledBack.markActive();
      expect(await active(), 3);
    });

    test('without a pointer, the highest complete set', () async {
      await fill(3);
      await fill(5);
      expect(await active(), 5);
    });

    test('never an incomplete set', () async {
      await fill(3);
      final partial = await PageAssetCache.open(
        supportDir: supportDir,
        renderWidth: _width,
        layoutVersion: 6,
      );
      File('${dirFor(6).path}/1.png').writeAsBytesSync([6]);
      File('${dirFor(6).path}/1.layout.json').writeAsStringSync('{}');
      await partial.markActive(); // a pointer at a set that is not complete
      expect(await active(), 3);
    });

    test('pruneExcept keeps the named sets and the pointers only', () async {
      final keep = await fill(3);
      await keep.markActive();
      await fill(2);
      final root = Directory('${supportDir.path}/mushaf_pages');
      File('${root.path}/12.png').writeAsBytesSync([1]); // a flat legacy page
      Directory('${root.path}/v3/w1080a2.02').createSync(recursive: true);

      await PageAssetCache.pruneExcept([keep]);

      expect(
        root
            .listSync()
            .map((e) => e.uri.pathSegments.where((s) => s.isNotEmpty).last)
            .toSet(),
        {
          PageAssetCache.dirNameFor(_width, layoutVersion: 3),
          'active_w$_width',
        },
      );
    });
  });

  // ---- rule 1 + 2: a PNG and its layout.json are always one pair --------

  group('a PNG and a layout are only ever kept as a pair', () {
    Future<MushafPageStore> storeOnEmptySet(_Server server) async {
      final store = await launch(server);
      await store.retarget(server.version);
      return store;
    }

    test('an image without X-Layout-Version is refused', () async {
      final server = _Server(PageAssetCache.bundledLayoutVersion)
        ..omitVersionHeader = true;
      final store = await storeOnEmptySet(server);
      await expectLater(
        store.prefetchToDisk(1),
        throwsA(isA<QuranImageException>()),
      );
      await expectLater(store.render(1), throwsA(isA<QuranImageException>()));
      expect(store.isPageCached(1), isFalse);
    });

    test('an image and a layout of different versions are refused', () async {
      final server = _Server(4)..layoutHeaderVersion = 5;
      final store = await storeOnEmptySet(server);
      await expectLater(
        store.prefetchToDisk(1),
        throwsA(isA<QuranImageException>()),
      );
      await expectLater(store.render(1), throwsA(isA<QuranImageException>()));
      expect(store.isPageCached(1), isFalse);
    });

    test('an image of another width than its layout is refused', () async {
      final server = _Server(4)..imageWidth = 1029;
      final store = await storeOnEmptySet(server);
      await expectLater(
        store.prefetchToDisk(1),
        throwsA(isA<QuranImageException>()),
      );
      await expectLater(store.render(1), throwsA(isA<QuranImageException>()));
      expect(store.isPageCached(1), isFalse);
    });

    test('the cache refuses to write a mismatched pair', () async {
      final cache = await PageAssetCache.open(
        supportDir: supportDir,
        renderWidth: _width,
      );
      final server = _Server(4);
      final layout = (await QuranImageClient(
        baseUrl: Uri.parse('http://server'),
        client: server.client,
      ).fetchPageLayout(1, _width, assetVersion: 'x')).layout;
      await cache.write(1, imageBytes: fakePng(1029, 1664), layout: layout);
      expect(cache.has(1), isFalse);
      await cache.write(1, imageBytes: fakePng(_width, 1766), layout: layout);
      expect(cache.has(1), isTrue);
    });

    test('a pair broken on disk is neither read nor verified', () async {
      final server = _Server(4);
      final store = await storeOnEmptySet(server);
      await store.prefetchToDisk(1);
      await store.prefetchToDisk(2);
      expect(await store.verifyPageReadable(1), isTrue);
      final dir = dirFor(4).path;

      // A PNG from another width swapped in beside page 1's layout.
      File('$dir/1.png').writeAsBytesSync(fakePng(1029, 1664));
      expect(await store.verifyPageReadable(1), isFalse);

      // Page 2's layout stamped with another version.
      final json =
          jsonDecode(File('$dir/2.layout.json').readAsStringSync())
              as Map<String, dynamic>;
      expect(json['layout_version'], 4, reason: 'written with its version');
      json['layout_version'] = 3;
      File('$dir/2.layout.json').writeAsStringSync(jsonEncode(json));
      expect(await store.verifyPageReadable(2), isFalse);

      final cache = await PageAssetCache.open(
        supportDir: supportDir,
        renderWidth: _width,
        layoutVersion: server.version,
      );
      expect(await cache.read(1), isNull);
      expect(await cache.read(2), isNull);
    });
  });

  // ---- rule 3: the page is never stretched -------------------------------

  group('fitPageRect never stretches the page', () {
    test('a box of the page shape is filled exactly', () {
      final rect = fitPageRect(const Size(1092, 1766), 1092, 1766);
      expect(rect, const Rect.fromLTWH(0, 0, 1092, 1766));
    });

    test('a taller box letterboxes top and bottom, keeps the ratio', () {
      final rect = fitPageRect(const Size(360, 800), 1092, 1766);
      expect(rect.width, 360);
      expect(rect.width / rect.height, closeTo(1092 / 1766, 1e-9));
      expect(rect.top, closeTo((800 - rect.height) / 2, 1e-9));
    });

    test('a wider box letterboxes the sides, keeps the ratio', () {
      final rect = fitPageRect(const Size(1000, 583), 1092, 1766);
      expect(rect.height, 583);
      expect(rect.width / rect.height, closeTo(1092 / 1766, 1e-9));
      expect(rect.left, closeTo((1000 - rect.width) / 2, 1e-9));
    });

    test('the store sizes every box to the set\'s exact image shape', () async {
      final server = _Server(3);
      final store = await launch(server);
      final controller = controllerFor(store);
      await settle(() => controller.isComplete);
      // Nothing decoded yet, so this comes from the set's own layouts — the
      // image's exact 1092x1766, not an approximation of φ.
      expect(store.aspectRatioOf(300), 1092 / 1766);
      expect(store.narrowestAspectRatio, 1092 / 1766);
      controller.dispose();
      await drain();
    });
  });

  // ---- rule 4: the active set is never deleted before its replacement
  // is complete and verified -------------------------------------------

  group('the active set survives until its replacement is verified', () {
    Future<PageAssetCache> fillSet(int version) async {
      final cache = await PageAssetCache.open(
        supportDir: supportDir,
        renderWidth: _width,
        layoutVersion: version,
      );
      final server = _Server(version);
      final layout = (await QuranImageClient(
        baseUrl: Uri.parse('http://server'),
        client: server.client,
      ).fetchPageLayout(1, _width, assetVersion: 'x')).layout;
      for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
        await cache.write(
          page,
          imageBytes: fakePng(_width, 1766, [version]),
          layout: layout,
        );
      }
      return cache;
    }

    test('pruning never runs on behalf of an unverified set', () async {
      final active = await fillSet(3);
      await active.markActive();
      final unverified = await fillSet(4); // every file, never verified

      await PageAssetCache.pruneExcept([unverified]);
      expect(dirFor(3).existsSync(), isTrue);

      await PageAssetCache.pruneExcept([active]);
      expect(dirFor(3).existsSync(), isTrue);
      expect(dirFor(4).existsSync(), isFalse);
    });

    test('a complete but unverified newer set never displaces a verified '
        'one', () async {
      final active = await fillSet(3);
      await active.markActive();
      await fillSet(4); // stalled at the last step: no verification, no pointer

      final opened = await PageAssetCache.openActive(
        supportDir: supportDir,
        renderWidth: _width,
      );
      expect(opened.layoutVersion, 3);
    });

    test('a set left unverified by an older build is verified before the '
        'reader is let in, and only then can anything be pruned', () async {
      await fillSet(3); // complete, no .verified marker, no pointer
      final stray = Directory('${supportDir.path}/mushaf_pages/w999_phi_l1')
        ..createSync(recursive: true);

      final server = _Server(3);
      final store = await launch(server);
      expect(store.isSetVerified, isFalse);
      final controller = controllerFor(store);
      final statuses = <MushafDownloadStatus>[];
      controller.addListener(() => statuses.add(controller.status));
      await settle(() => controller.isComplete);
      expect(statuses, contains(MushafDownloadStatus.verifying));
      expect(store.isSetVerified, isTrue);
      await settle(() => !stray.existsSync());
      expect(dirFor(3).existsSync(), isTrue);
      controller.dispose();
      await drain();
    });

    test('an update that fails verification keeps the old set and does not '
        'switch', () async {
      final server = _Server(3);
      var store = await launch(server);
      var controller = controllerFor(store);
      await settle(() => controller.isComplete);
      await drain();
      controller.dispose();

      // v4 pages come back as a width that never pairs with their layout.
      server
        ..version = 4
        ..imageWidth = 1029;
      store = await launch(server);
      controller = controllerFor(store);
      await settle(() => controller.updateTargetVersion == 4);
      await settle(() => controller.updateTargetVersion == null);
      expect(controller.updateReady, isFalse);
      controller.dispose();
      await drain();

      // Next launch: still v3, complete and verified.
      final opened = await PageAssetCache.openActive(
        supportDir: supportDir,
        renderWidth: _width,
      );
      expect(opened.layoutVersion, 3);
      expect(opened.isVerified, isTrue);
    });
  });

  test('QuranImageClient.fetchLayoutVersion reads the manifest', () async {
    final server = _Server(9);
    final client = QuranImageClient(
      baseUrl: Uri.parse('http://server'),
      client: server.client,
    );
    expect(await client.fetchLayoutVersion(), 9);
    final image = await client.fetchPageImage(1, _width, assetVersion: 'x');
    expect(image.layoutVersion, 9);
    server.offline = true;
    expect(client.fetchLayoutVersion(), throwsA(isA<QuranImageException>()));
  });
}
