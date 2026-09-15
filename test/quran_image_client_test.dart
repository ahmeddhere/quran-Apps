// QuranImageClient is the one place the app talks to the quran-image server.
// These cover the wire contract: manifest parsing, image + layout fetch, the
// If-None-Match / 304 revalidation path, and how server errors surface.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/features/quran/data/quran_image_client.dart';

void main() {
  final base = Uri.parse('http://127.0.0.1:8080');

  String layoutJson(int page, int width) => jsonEncode({
    'page': page,
    'width': width,
    'height': (width * 1.618).floor(),
    'ptsize': width ~/ 21,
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

  group('fetchManifest', () {
    test('parses asset version, ladder and page range', () async {
      final client = QuranImageClient(
        baseUrl: base,
        client: MockClient((request) async {
          expect(request.url.path, '/v1/manifest');
          return http.Response(
            jsonEncode({
              'asset_version': 'abc123',
              'pages': {'min': 1, 'max': 604},
              'width': {
                'ladder': [360, 720, 1080, 1440],
              },
            }),
            200,
          );
        }),
      );

      final manifest = await client.fetchManifest();
      expect(manifest.assetVersion, 'abc123');
      expect(manifest.widthLadder, [360, 720, 1080, 1440]);
      expect(manifest.maxPage, 604);
      expect(manifest.snapWidth(800), 1080); // snaps up
      expect(manifest.snapWidth(360), 360);
      expect(manifest.snapWidth(99999), 1440); // clamps
    });

    test('throws QuranImageException on a non-200', () async {
      final client = QuranImageClient(
        baseUrl: base,
        client: MockClient((_) async => http.Response('boom', 500)),
      );
      await expectLater(
        client.fetchManifest(),
        throwsA(isA<QuranImageException>()),
      );
    });
  });

  group('fetchPageImage', () {
    test('returns bytes + etag on 200 and sends fmt/v', () async {
      final client = QuranImageClient(
        baseUrl: base,
        client: MockClient((request) async {
          expect(request.url.path, '/v1/pages/3');
          expect(request.url.queryParameters['w'], '1080');
          expect(request.url.queryParameters['fmt'], 'png');
          expect(request.url.queryParameters['v'], 'v1');
          return http.Response.bytes(
            Uint8List.fromList([1, 2, 3, 4]),
            200,
            headers: {'etag': '"img-etag"'},
          );
        }),
      );

      final response = await client.fetchPageImage(3, 1080, assetVersion: 'v1');
      expect(response.notModified, isFalse);
      expect(response.bytes, [1, 2, 3, 4]);
      expect(response.etag, '"img-etag"');
    });

    test('a 304 with an ETag comes back as notModified', () async {
      final client = QuranImageClient(
        baseUrl: base,
        client: MockClient((request) async {
          expect(request.headers['If-None-Match'], '"cached"');
          return http.Response('', 304);
        }),
      );

      final response = await client.fetchPageImage(
        3,
        1080,
        assetVersion: 'v1',
        etag: '"cached"',
      );
      expect(response.notModified, isTrue);
      expect(response.bytes, isNull);
    });

    test('a 503 with Retry-After carries the delay', () async {
      final client = QuranImageClient(
        baseUrl: base,
        client: MockClient(
          (_) async =>
              http.Response('busy', 503, headers: {'retry-after': '2'}),
        ),
      );
      await expectLater(
        client.fetchPageImage(3, 1080, assetVersion: 'v1'),
        throwsA(
          isA<QuranImageException>().having(
            (e) => e.retryAfter,
            'retryAfter',
            const Duration(seconds: 2),
          ),
        ),
      );
    });
  });

  // Regression: the client used to build endpoints with `baseUrl.resolve()`,
  // whose leading-slash references are absolute-from-root — so a deployment
  // mounted under a path prefix (`http://host/api`) lost that prefix and every
  // request 404'd. The 604-page download could never start.
  group('a base URL with a path prefix', () {
    final prefixed = Uri.parse('http://212.47.78.160/api');

    test('keeps the prefix on the manifest', () async {
      late Uri seen;
      final client = QuranImageClient(
        baseUrl: prefixed,
        client: MockClient((request) async {
          seen = request.url;
          return http.Response(jsonEncode({'asset_version': 'v9'}), 200);
        }),
      );

      await client.fetchManifest();
      expect(seen.toString(), 'http://212.47.78.160/api/v1/manifest');
    });

    test('keeps the prefix on the image, with the query intact', () async {
      late Uri seen;
      final client = QuranImageClient(
        baseUrl: prefixed,
        client: MockClient((request) async {
          seen = request.url;
          return http.Response.bytes(Uint8List.fromList([1]), 200);
        }),
      );

      await client.fetchPageImage(7, 1120, assetVersion: 'abc');
      expect(seen.path, '/api/v1/pages/7');
      expect(seen.queryParameters, {'w': '1120', 'fmt': 'png', 'v': 'abc'});
    });

    test('keeps the prefix on the layout', () async {
      late Uri seen;
      final client = QuranImageClient(
        baseUrl: prefixed,
        client: MockClient((request) async {
          seen = request.url;
          return http.Response(layoutJson(7, 1120), 200);
        }),
      );

      await client.fetchPageLayout(7, 1120, assetVersion: 'abc');
      expect(seen.path, '/api/v1/pages/7/layout');
      expect(seen.queryParameters, {'w': '1120', 'v': 'abc'});
    });

    test('a trailing slash on the base behaves identically', () async {
      late Uri seen;
      final client = QuranImageClient(
        baseUrl: Uri.parse('http://212.47.78.160/api/'),
        client: MockClient((request) async {
          seen = request.url;
          return http.Response(jsonEncode({'asset_version': 'v9'}), 200);
        }),
      );

      await client.fetchManifest();
      expect(seen.toString(), 'http://212.47.78.160/api/v1/manifest');
    });

    test('a bare-origin base is unaffected', () async {
      late Uri seen;
      final client = QuranImageClient(
        baseUrl: base,
        client: MockClient((request) async {
          seen = request.url;
          return http.Response(jsonEncode({'asset_version': 'v9'}), 200);
        }),
      );

      await client.fetchManifest();
      expect(seen.toString(), 'http://127.0.0.1:8080/v1/manifest');
    });
  });

  group('fetchPageLayout', () {
    test('parses the word boxes', () async {
      final client = QuranImageClient(
        baseUrl: base,
        client: MockClient((request) async {
          expect(request.url.path, '/v1/pages/3/layout');
          return http.Response(layoutJson(3, 1080), 200);
        }),
      );

      final layout = await client.fetchPageLayout(3, 1080, assetVersion: 'v1');
      expect(layout, isNotNull);
      expect(layout!.pageNumber, 3);
      expect(layout.width, 1080);
      expect(layout.wordBboxes, hasLength(1));
      expect(layout.wordBboxes.first.suraNumber, 2);
      expect(layout.wordBboxes.first.wordPosition, 1);
    });

    test('a 304 returns null (keep the cached layout)', () async {
      final client = QuranImageClient(
        baseUrl: base,
        client: MockClient((_) async => http.Response('', 304)),
      );
      final layout = await client.fetchPageLayout(
        3,
        1080,
        assetVersion: 'v1',
        etag: '"cached"',
      );
      expect(layout, isNull);
    });
  });

  // ---- the page's shape ---------------------------------------------------
  //
  // A phi page fitted to the width of a phone panel leaves ~20% of the height
  // blank above and below it, and the ink inside the image reaches within
  // ~4.5% of its own edge, so there is nothing to crop instead. The page is
  // therefore laid out to the shape of the window it will be read in, and that
  // shape has to travel with every request: it is part of what identifies the
  // image, and the word boxes are in that image's own pixel space.

  group('the page shape', () {
    test('the manifest carries the aspect ladder', () async {
      final client = QuranImageClient(
        baseUrl: base,
        client: MockClient((request) async {
          return http.Response(
            jsonEncode({
              'asset_version': 'abc123',
              'pages': {'min': 1, 'max': 604},
              'width': {
                'ladder': [1080],
              },
              'aspect': {
                'ladder': [1.618, 1.8, 2.0209, 2.12],
              },
            }),
            200,
          );
        }),
      );

      final manifest = await client.fetchManifest();
      expect(manifest.aspectLadder, [1.618, 1.8, 2.0209, 2.12]);

      // Snaps DOWN, unlike the width ladder: a page a shade shorter than its
      // window leaves a few pixels of band, where one a shade taller would
      // overflow and turn a still leaf into one that has to be scrolled.
      expect(manifest.snapAspect(2.034), 2.0209);
      expect(manifest.snapAspect(2.0209), 2.0209); // an exact rung stays
      expect(manifest.snapAspect(1.9), 1.8);
      // Outside the ladder it clamps: a squat window (a tablet, anything in
      // landscape) gets the natural page, a very tall one the tallest page.
      expect(manifest.snapAspect(1.33), 1.618);
      expect(manifest.snapAspect(5), 2.12);
      expect(manifest.snapAspect(double.nan), 1.618);
    });

    test('a manifest without one falls back to the natural page', () async {
      final client = QuranImageClient(
        baseUrl: base,
        client: MockClient(
          (request) async => http.Response(
            jsonEncode({
              'asset_version': 'abc123',
              'pages': {'min': 1, 'max': 604},
              'width': {
                'ladder': [1080],
              },
            }),
            200,
          ),
        ),
      );

      final manifest = await client.fetchManifest();
      expect(manifest.aspectLadder, [1 / Mushaf.naturalPageAspectRatio]);
      // With one rung there is nothing to choose: every window gets phi, which
      // is exactly what the server produced before it could be asked.
      expect(manifest.snapAspect(2.034), closeTo(1.618034, 1e-6));
    });

    test('image and layout ask for the same shape, spelled the same', () async {
      final asked = <String, String?>{};
      final client = QuranImageClient(
        baseUrl: base,
        client: MockClient((request) async {
          asked[request.url.path] = request.url.queryParameters['a'];
          if (request.url.path.endsWith('/layout')) {
            return http.Response(layoutJson(3, 1080), 200);
          }
          return http.Response.bytes([1, 2, 3], 200);
        }),
      );

      await client.fetchPageImage(3, 1080, assetVersion: 'v', aspect: 2.0209);
      await client.fetchPageLayout(3, 1080, assetVersion: 'v', aspect: 2.0209);

      // The same string on both, because the server's HTTP cache and our own
      // ETags are keyed on the URL: two spellings of one shape would be two
      // cache entries, and a layout fetched at a different shape would put
      // every highlight on the wrong line.
      expect(asked['/v1/pages/3'], '2.020900');
      expect(asked['/v1/pages/3/layout'], '2.020900');
      expect(asked['/v1/pages/3'], asked['/v1/pages/3/layout']);
    });

    test('no aspect asked for means no aspect sent', () async {
      Uri? seen;
      final client = QuranImageClient(
        baseUrl: base,
        client: MockClient((request) async {
          seen = request.url;
          return http.Response.bytes([1], 200);
        }),
      );

      await client.fetchPageImage(3, 1080, assetVersion: 'v');
      // Omitted rather than sent as the natural shape, so a server that does
      // not know the parameter answers exactly as it always did.
      expect(seen!.queryParameters.containsKey('a'), isFalse);
    });
  });
}
