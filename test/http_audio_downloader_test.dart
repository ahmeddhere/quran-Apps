import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_app/features/audio/data/http_audio_downloader.dart';

/// A connection whose body never finishes until the client is closed — what a
/// 124 MB surah looks like when Stop is pressed partway.
class _EndlessClient extends http.BaseClient {
  final _bodies = <StreamController<List<int>>>[];
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = StreamController<List<int>>()..add([1, 2, 3]);
    _bodies.add(body);
    return http.StreamedResponse(body.stream, 200);
  }

  @override
  void close() {
    closed = true;
    for (final body in _bodies) {
      body.addError(http.ClientException('Connection closed'));
      unawaited(body.close());
    }
  }
}

void main() {
  group('download', () {
    test('returns the response body bytes for a 200', () async {
      final client = MockClient((request) async {
        expect(
          request.url,
          Uri.parse('https://everyayah.com/data/Alafasy_128kbps/001001.mp3'),
        );
        return http.Response.bytes([1, 2, 3], 200);
      });
      final downloader = HttpAudioDownloader(client: client);

      final bytes = await downloader.download(
        Uri.parse('https://everyayah.com/data/Alafasy_128kbps/001001.mp3'),
      );

      expect(bytes, Uint8List.fromList([1, 2, 3]));
    });

    test('reports bytes as they arrive, with the whole length', () async {
      final client = MockClient.streaming((request, _) async {
        final body = Stream<List<int>>.fromIterable([
          [1, 2],
          [3, 4],
          [5],
        ]);
        return http.StreamedResponse(body, 200, contentLength: 5);
      });
      final downloader = HttpAudioDownloader(client: client);
      final reports = <(int, int?)>[];

      final bytes = await downloader.downloadWithProgress(
        Uri.parse('https://example.com/002.mp3'),
        (received, total) => reports.add((received, total)),
      );

      expect(bytes, Uint8List.fromList([1, 2, 3, 4, 5]));
      expect(reports, [(2, 5), (4, 5), (5, 5)]);
    });

    test('throws for a non-200 status', () async {
      final client = MockClient(
        (request) async => http.Response('not found', 404),
      );
      final downloader = HttpAudioDownloader(client: client);

      await expectLater(
        downloader.download(
          Uri.parse('https://everyayah.com/data/x/001001.mp3'),
        ),
        throwsA(isA<AudioDownloadException>()),
      );
    });

    test('throws for an empty response body', () async {
      final client = MockClient(
        (request) async => http.Response.bytes([], 200),
      );
      final downloader = HttpAudioDownloader(client: client);

      await expectLater(
        downloader.download(
          Uri.parse('https://everyayah.com/data/x/001001.mp3'),
        ),
        throwsA(isA<AudioDownloadException>()),
      );
    });

    // A whole-surah file (Al-Baqarah is ~124 MB) takes far longer than any
    // fixed limit on the whole transfer; only a connection that goes quiet
    // should fail.
    test('a long download that keeps arriving is not cut off', () async {
      final client = MockClient.streaming((request, _) async {
        Stream<List<int>> body() async* {
          for (var i = 0; i < 6; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 40));
            yield [i];
          }
        }

        return http.StreamedResponse(body(), 200, contentLength: 6);
      });
      final downloader = HttpAudioDownloader(
        client: client,
        // 240 ms in all, well past either limit, but never 100 ms quiet.
        connectTimeout: const Duration(milliseconds: 100),
        idleTimeout: const Duration(milliseconds: 100),
      );

      final bytes = await downloader.download(
        Uri.parse('https://example.test/quran/reciter/002.mp3'),
      );

      expect(bytes, Uint8List.fromList([0, 1, 2, 3, 4, 5]));
    });

    test('a download that goes quiet fails', () async {
      final client = MockClient.streaming((request, _) async {
        Stream<List<int>> body() async* {
          yield [1];
          await Future<void>.delayed(const Duration(milliseconds: 300));
          yield [2];
        }

        return http.StreamedResponse(body(), 200);
      });
      final downloader = HttpAudioDownloader(
        client: client,
        connectTimeout: const Duration(milliseconds: 100),
        idleTimeout: const Duration(milliseconds: 100),
      );

      await expectLater(
        downloader.download(Uri.parse('https://example.test/x/002.mp3')),
        throwsA(isA<AudioDownloadException>()),
      );
    });

    test('a body cut short of its Content-Length fails', () async {
      final client = MockClient.streaming(
        (request, _) async =>
            http.StreamedResponse(Stream.value([1, 2]), 200, contentLength: 5),
      );
      final downloader = HttpAudioDownloader(client: client);

      await expectLater(
        downloader.download(Uri.parse('https://example.test/x/002.mp3')),
        throwsA(isA<AudioDownloadException>()),
      );
    });

    test('fetches a byte range', () async {
      final client = MockClient((request) async {
        expect(request.headers['Range'], 'bytes=10-14');
        return http.Response.bytes([1, 2, 3, 4, 5], 206);
      });
      final downloader = HttpAudioDownloader(client: client);

      final bytes = await downloader.downloadRange(
        Uri.parse('https://example.test/x/002.mp3'),
        10,
        14,
      );

      expect(bytes, Uint8List.fromList([1, 2, 3, 4, 5]));
    });

    test('a server that ignores the range still yields only the range', () {
      final client = MockClient(
        (request) async =>
            http.Response.bytes(List.generate(20, (i) => i), 200),
      );
      final downloader = HttpAudioDownloader(client: client);

      expect(
        downloader.downloadRange(Uri.parse('https://example.test/x'), 10, 14),
        completion(Uint8List.fromList([10, 11, 12, 13, 14])),
      );
    });

    test('abortInFlight cuts a download off midway', () async {
      final clients = <_EndlessClient>[];
      final downloader = HttpAudioDownloader(
        clientFactory: () {
          final client = _EndlessClient();
          clients.add(client);
          return client;
        },
      );

      final pending = downloader.download(
        Uri.parse('https://example.test/x/002.mp3'),
      );
      await Future<void>.delayed(Duration.zero);
      downloader.abortInFlight();

      await expectLater(pending, throwsA(isA<AudioDownloadException>()));
      expect(clients.first.closed, isTrue);
      // The next download gets a fresh connection.
      expect(clients, hasLength(2));
    });

    test('throws when the underlying client throws', () async {
      final client = MockClient(
        (request) async => throw Exception('network down'),
      );
      final downloader = HttpAudioDownloader(client: client);

      await expectLater(
        downloader.download(
          Uri.parse('https://everyayah.com/data/x/001001.mp3'),
        ),
        throwsA(isA<AudioDownloadException>()),
      );
    });
  });
}
