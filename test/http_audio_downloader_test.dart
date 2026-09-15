import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_app/features/audio/data/http_audio_downloader.dart';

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
