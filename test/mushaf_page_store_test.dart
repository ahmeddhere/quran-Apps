// MushafPageStore never revalidates a page: once on disk it is served from
// disk with no further network requests (a server layout-version change is
// handled set-wide — see mushaf_layout_version_test.dart). A fallback render is shown
// but never kept, and every page is the server's fixed φ shape.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/data/page_asset_cache.dart';
import 'package:quran_app/features/quran/data/quran_image_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final base = Uri.parse('http://127.0.0.1:8080');
  late Directory supportDir;
  late Uint8List pngBytes;

  setUpAll(() async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      const ui.Rect.fromLTWH(0, 0, 4, 4),
      ui.Paint()..color = const ui.Color(0xFF000000),
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      MushafPageStore.minRenderWidth,
      (MushafPageStore.minRenderWidth * 1.6180339887498949).floor(),
    );
    picture.dispose();
    pngBytes = (await image.toByteData(
      format: ui.ImageByteFormat.png,
    ))!.buffer.asUint8List();
    image.dispose();
  });

  setUp(() {
    supportDir = Directory.systemTemp.createTempSync('mushaf_page_store_test');
  });

  tearDown(() {
    if (supportDir.existsSync()) supportDir.deleteSync(recursive: true);
  });

  /// Every real page response says which layout version rendered it.
  final versionHeader = {
    'x-layout-version': '${PageAssetCache.bundledLayoutVersion}',
  };

  String layoutJson(int page, int width) => jsonEncode({
    'page': page,
    'width': width,
    'height': (width * 1.6180339887498949).floor(),
    'ink_top': 40,
    'ink_bottom': (width * 1.55).floor(),
    'line_height': width ~/ 10,
    'words': [
      {
        'sura': 2,
        'ayah': 6,
        'word': 1,
        'line': 1,
        'min_x': 10,
        'max_x': 90,
        'min_y': 20,
        'max_y': 80,
      },
    ],
  });

  /// A store over a MockClient that counts every request.
  Future<(MushafPageStore, int Function())> storeWithCounter() async {
    var calls = 0;
    final client = QuranImageClient(
      baseUrl: base,
      client: MockClient((request) async {
        calls++;
        if (request.url.path.endsWith('/layout')) {
          return http.Response(
            layoutJson(3, MushafPageStore.minRenderWidth),
            200,
            headers: versionHeader,
          );
        }
        return http.Response.bytes(pngBytes, 200, headers: versionHeader);
      }),
    );
    final cache = await PageAssetCache.open(
      supportDir: supportDir,
      renderWidth: MushafPageStore.minRenderWidth,
    );
    final store = MushafPageStore.test(client: client, cache: cache);
    return (store, () => calls);
  }

  /// A store whose server answers `X-Fallback: 1` while [fallback] says so,
  /// recording every URL it is asked for.
  Future<(MushafPageStore, List<Uri>)> storeWithFallback(
    bool Function() fallback,
  ) async {
    final seen = <Uri>[];
    final client = QuranImageClient(
      baseUrl: base,
      client: MockClient((request) async {
        seen.add(request.url);
        final headers = {...versionHeader, if (fallback()) 'x-fallback': '1'};
        if (request.url.path.endsWith('/layout')) {
          return http.Response(
            layoutJson(3, MushafPageStore.minRenderWidth),
            200,
            headers: headers,
          );
        }
        return http.Response.bytes(pngBytes, 200, headers: headers);
      }),
    );
    final cache = await PageAssetCache.open(
      supportDir: supportDir,
      renderWidth: MushafPageStore.minRenderWidth,
    );
    return (MushafPageStore.test(client: client, cache: cache), seen);
  }

  test('a page never fetched is fetched once, image + layout', () async {
    final (store, calls) = await storeWithCounter();
    await store.render(3);
    expect(calls(), 2); // one image request, one layout request
    // The disk write kicked off by render() is unawaited; give it a turn
    // before tearDown deletes the temp dir out from under it.
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });

  test(
    'a page already on disk is served with no network request at all',
    () async {
      final (store, calls) = await storeWithCounter();
      await store.render(3);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      store.trimMemory(); // force the next render to go back to disk

      final before = calls();
      await store.render(3);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(calls(), before, reason: 'no version check, no revalidation');
    },
  );

  test(
    'a page already on disk is served with no network even from a brand new store',
    () async {
      final (firstStore, _) = await storeWithCounter();
      await firstStore.render(3);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      // A fresh store instance over the same support dir — as a later app
      // launch would open — must reuse what is already on disk rather than
      // re-fetching it.
      final (secondStore, calls) = await storeWithCounter();
      await secondStore.render(3);

      expect(calls(), 0);
    },
  );

  test('no request carries a device-specific aspect', () async {
    final (store, seen) = await storeWithFallback(() => false);
    await store.render(3);
    await store.prefetchToDisk(4);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(seen, isNotEmpty);
    for (final url in seen) {
      expect(url.queryParameters.containsKey('a'), isFalse, reason: '$url');
    }
  });

  test('a fallback render is shown but never cached, then replaced', () async {
    var fallback = true;
    final (store, seen) = await storeWithFallback(() => fallback);

    final shown = await store.render(3);
    expect(shown.layout.pageNumber, 3);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(store.isPageCached(3), isFalse, reason: 'not written to disk');
    expect(store.renderedOrNull(3), isNull, reason: 'not kept in memory');

    // The exact width is ready now: the next open fetches and keeps it.
    fallback = false;
    final before = seen.length;
    await store.render(3);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(seen.length, before + 2);
    expect(store.isPageCached(3), isTrue);
  });

  test('the first-run download refuses to persist a fallback render', () async {
    var fallback = true;
    final (store, _) = await storeWithFallback(() => fallback);

    await expectLater(
      store.prefetchToDisk(3),
      throwsA(
        isA<QuranImageException>().having(
          (e) => e.retryAfter,
          'retryAfter',
          isNotNull,
        ),
      ),
    );
    expect(store.isPageCached(3), isFalse);

    fallback = false;
    await store.prefetchToDisk(3);
    expect(store.isPageCached(3), isTrue);
  });

  test(
    'network and cached renders give the same size and layout metadata',
    () async {
      final (first, _) = await storeWithCounter();
      final fromNetwork = await first.render(3);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final (second, calls) = await storeWithCounter();
      final fromDisk = await second.render(3);
      expect(calls(), 0, reason: 'served from disk');

      for (final layout in [fromNetwork.layout, fromDisk.layout]) {
        expect(layout.width, MushafPageStore.minRenderWidth);
        expect(layout.height, (360 * 1.6180339887498949).floor());
        expect(layout.inkExtent, isNotNull);
      }
      expect(fromDisk.layout.width, fromNetwork.layout.width);
      expect(fromDisk.layout.height, fromNetwork.layout.height);
      expect(fromDisk.layout.inkTop, fromNetwork.layout.inkTop);
      expect(fromDisk.layout.inkBottom, fromNetwork.layout.inkBottom);
      expect(fromDisk.layout.lineHeight, fromNetwork.layout.lineHeight);
      expect(fromDisk.aspectRatio, fromNetwork.aspectRatio);
      expect(
        second.aspectRatioOf(3),
        fromDisk.layout.width / fromDisk.layout.height,
        reason: 'the box is sized from the layout, not the window',
      );
    },
  );
}
