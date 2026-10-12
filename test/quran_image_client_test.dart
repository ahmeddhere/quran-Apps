// QuranImageClient is the one place the app talks to the quran-image server.
// These cover the wire contract: image + layout fetch, and how server errors
// surface. The manifest's layout_version (how a device learns its pages are
// out of date) is covered in mushaf_layout_version_test.dart; there is no
// conditional-fetch (ETag) support — a page is fetched once per version.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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

  group('fetchPageImage', () {
    test('returns bytes on 200 and sends fmt/v', () async {
      final client = QuranImageClient(
        baseUrl: base,
        client: MockClient((request) async {
          expect(request.url.path, '/v1/pages/3');
          expect(request.url.queryParameters['w'], '1080');
          expect(request.url.queryParameters['fmt'], 'png');
          expect(request.url.queryParameters['v'], 'v1');
          return http.Response.bytes(Uint8List.fromList([1, 2, 3, 4]), 200);
        }),
      );

      final response = await client.fetchPageImage(3, 1080, assetVersion: 'v1');
      expect(response.bytes, [1, 2, 3, 4]);
    });

    test('throws QuranImageException on a non-200', () async {
      final client = QuranImageClient(
        baseUrl: base,
        client: MockClient((_) async => http.Response('boom', 500)),
      );
      await expectLater(
        client.fetchPageImage(3, 1080, assetVersion: 'v1'),
        throwsA(isA<QuranImageException>()),
      );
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
          return http.Response.bytes(Uint8List.fromList([1]), 200);
        }),
      );

      await client.fetchPageImage(7, 1120, assetVersion: 'abc');
      expect(seen.path, '/api/v1/pages/7');
    });

    test('a bare-origin base is unaffected', () async {
      late Uri seen;
      final client = QuranImageClient(
        baseUrl: base,
        client: MockClient((request) async {
          seen = request.url;
          return http.Response.bytes(Uint8List.fromList([1]), 200);
        }),
      );

      await client.fetchPageImage(7, 1120, assetVersion: 'abc');
      expect(seen.toString(), startsWith('http://127.0.0.1:8080/v1/pages/7'));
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

      final response = await client.fetchPageLayout(
        3,
        1080,
        assetVersion: 'v1',
      );
      final layout = response.layout;
      expect(response.isFallback, isFalse);
      expect(layout.pageNumber, 3);
      expect(layout.width, 1080);
      expect(layout.wordBboxes, hasLength(1));
      expect(layout.wordBboxes.first.suraNumber, 2);
      expect(layout.wordBboxes.first.wordPosition, 1);
    });

    test('throws QuranImageException on a non-200', () async {
      final client = QuranImageClient(
        baseUrl: base,
        client: MockClient((_) async => http.Response('boom', 500)),
      );
      await expectLater(
        client.fetchPageLayout(3, 1080, assetVersion: 'v1'),
        throwsA(isA<QuranImageException>()),
      );
    });
  });

  // ---- the page's shape ---------------------------------------------------
  //
  // Every page is the server's fixed 1:φ. The client must never ask for a
  // device-specific shape: that made the page a different rectangle on every
  // phone, and one cache directory could end up holding several of them.

  group('the page shape', () {
    test(
      'neither the image nor the layout request carries an aspect',
      () async {
        final seen = <Uri>[];
        final client = QuranImageClient(
          baseUrl: base,
          client: MockClient((request) async {
            seen.add(request.url);
            if (request.url.path.endsWith('/layout')) {
              return http.Response(layoutJson(3, 1080), 200);
            }
            return http.Response.bytes([1, 2, 3], 200);
          }),
        );

        await client.fetchPageImage(3, 1080, assetVersion: 'v');
        await client.fetchPageLayout(3, 1080, assetVersion: 'v');

        expect(seen, hasLength(2));
        for (final url in seen) {
          expect(url.queryParameters.containsKey('a'), isFalse, reason: '$url');
        }
      },
    );
  });

  // ---- X-Fallback ----------------------------------------------------------
  //
  // While the exact width is still rendering, the server answers with the
  // nearest width it has and marks it `X-Fallback: 1`. The client has to say
  // so, or the store would keep the stand-in as the page for good.

  group('X-Fallback', () {
    QuranImageClient clientWith(Map<String, String> headers) =>
        QuranImageClient(
          baseUrl: base,
          client: MockClient((request) async {
            if (request.url.path.endsWith('/layout')) {
              return http.Response(layoutJson(3, 1080), 200, headers: headers);
            }
            return http.Response.bytes([1, 2, 3], 200, headers: headers);
          }),
        );

    test('is reported on the image and on the layout', () async {
      final client = clientWith({'x-fallback': '1'});
      final image = await client.fetchPageImage(3, 1260, assetVersion: 'v');
      final layout = await client.fetchPageLayout(3, 1260, assetVersion: 'v');
      expect(image.isFallback, isTrue);
      expect(layout.isFallback, isTrue);
    });

    test('is not reported when the header is absent', () async {
      final client = clientWith(const {});
      final image = await client.fetchPageImage(3, 1080, assetVersion: 'v');
      final layout = await client.fetchPageLayout(3, 1080, assetVersion: 'v');
      expect(image.isFallback, isFalse);
      expect(layout.isFallback, isFalse);
    });
  });
}
