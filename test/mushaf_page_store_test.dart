// Once the first-run download is verified, MushafDownloadController seals the
// store: from then on the reader is served entirely from the disk cache and no
// page is revalidated against the server. These check that seal.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_app/core/constants/mushaf.dart';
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
    final image = await picture.toImage(4, 4);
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

  String layoutJson(int page, int width) => jsonEncode({
    'page': page,
    'width': width,
    'height': (width * 1.618).floor(),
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

  /// A store over a MockClient that counts every request, its page already
  /// fetched once and written to disk.
  Future<(MushafPageStore, int Function())> primedStore() async {
    var calls = 0;
    final client = QuranImageClient(
      baseUrl: base,
      client: MockClient((request) async {
        calls++;
        if (request.url.path.endsWith('/layout')) {
          return http.Response(
            layoutJson(3, MushafPageStore.minRenderWidth),
            200,
          );
        }
        return http.Response.bytes(pngBytes, 200, headers: {'etag': '"img"'});
      }),
    );
    final cache = await PageAssetCache.open(
      supportDir: supportDir,
      assetVersion: 'v1',
      renderWidth: MushafPageStore.minRenderWidth,
      pageAspect: 1 / Mushaf.naturalPageAspectRatio,
    );
    final store = MushafPageStore.test(client: client, cache: cache);

    await store.render(3); // image + layout, then an unawaited disk write
    await Future<void>.delayed(const Duration(milliseconds: 50));
    store.trimMemory(); // force the next render to go back to disk
    return (store, () => calls);
  }

  test(
    'a sealed store serves a cached page with no further requests',
    () async {
      final (store, calls) = await primedStore();
      final before = calls();

      store.sealOffline();
      await store.render(3);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(calls(), before, reason: 'sealed: disk only, no revalidation');
    },
  );

  test('an unsealed store still revalidates a cached page', () async {
    final (store, calls) = await primedStore();
    final before = calls();

    await store.render(3);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(calls(), greaterThan(before));
  });
}
