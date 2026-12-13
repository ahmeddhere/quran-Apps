import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:quran_app/core/audio/audio_format_policy.dart';
import 'package:quran_app/features/audio/data/tafsir_audio_store.dart';

/// A server holding exactly the files in [files] (by last path segment).
class _Server extends http.BaseClient {
  _Server(this.files);

  final Map<String, List<int>> files;
  final List<String> requested = [];

  /// Bytes to send before cutting the next 200 short (a dropped connection).
  int? cutAfter;

  /// Called when that cut happens.
  void Function()? onCut;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final name = request.url.pathSegments.last;
    requested.add(name);
    final body = files[name];
    if (body == null) return http.StreamedResponse(const Stream.empty(), 404);
    final range = request.headers['Range'];
    if (range != null) {
      final m = RegExp(r'bytes=(\d+)-(\d*)').firstMatch(range)!;
      final from = int.parse(m.group(1)!);
      final to = m.group(2)!.isEmpty ? body.length - 1 : int.parse(m.group(2)!);
      final slice = body.sublist(from, to + 1);
      return http.StreamedResponse(
        Stream.value(slice),
        206,
        contentLength: slice.length,
      );
    }
    final cut = cutAfter;
    if (cut != null) {
      cutAfter = null;
      onCut?.call();
      return http.StreamedResponse(
        Stream.value(body.sublist(0, cut)),
        200,
        contentLength: body.length,
      );
    }
    return http.StreamedResponse(
      Stream.value(body),
      200,
      contentLength: body.length,
    );
  }
}

class _Offline extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      Future.error(const SocketException('no route'));
}

final _opus = Uint8List.fromList(List.filled(6, 1));
final _mp3 = Uint8List.fromList(List.filled(10, 2));

void main() {
  late Directory dir;
  final availability = AudioFormatAvailability.instance;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('fmt_policy');
    availability.clear();
    AudioFormatPolicy.debugPlaysOpusOverride = true;
  });

  tearDown(() async {
    AudioFormatPolicy.debugPlaysOpusOverride = null;
    availability.clear();
    await dir.delete(recursive: true);
  });

  group('extensionsFor', () {
    test('Opus first, then the declared format, then the rest', () {
      expect(AudioFormatPolicy.extensionsFor('mp3', playsOpus: true), [
        'opus',
        'mp3',
        'm4a',
        'aac',
        'ogg',
      ]);
      expect(AudioFormatPolicy.extensionsFor('ogg', playsOpus: true), [
        'opus',
        'ogg',
        'mp3',
        'm4a',
        'aac',
      ]);
    });

    test('no Opus where the platform cannot play it', () {
      expect(AudioFormatPolicy.extensionsFor('mp3', playsOpus: false), [
        'mp3',
        'm4a',
        'aac',
        'ogg',
      ]);
    });
  });

  test('candidatesFor keeps server aliases inside each format', () {
    final urls = [
      Uri.parse('https://h/Tafsiir/1/Tafsiirka%20Xisbiga%201-aad.mp3'),
      Uri.parse('https://h/Tafsiir/1/Tafsiirka_Xisbiga_1-aad.mp3'),
    ];
    final names = AudioFormatPolicy.candidatesFor(
      urls,
    ).map((u) => u.pathSegments.last).toList();
    expect(names.take(4), [
      'Tafsiirka Xisbiga 1-aad.opus',
      'Tafsiirka_Xisbiga_1-aad.opus',
      'Tafsiirka Xisbiga 1-aad.mp3',
      'Tafsiirka_Xisbiga_1-aad.mp3',
    ]);
  });

  test('a folder with no Opus is skipped after a few misses, '
      'never the declared format', () {
    for (var i = 1; i <= AudioFormatPolicy.missesBeforeSkip; i++) {
      AudioFormatPolicy.record(Uri.parse('https://h/b/000$i.opus'), 404);
    }
    final names = AudioFormatPolicy.candidatesFor([
      Uri.parse('https://h/b/0009.mp3'),
    ]).map((u) => u.pathSegments.last);
    expect(names.first, '0009.mp3');
    expect(names, isNot(contains('0009.opus')));

    // Another folder is unaffected.
    expect(
      AudioFormatPolicy.candidatesFor([
        Uri.parse('https://h/other/0009.mp3'),
      ]).first.pathSegments.last,
      '0009.opus',
    );
  });

  group('TafsirAudioStore (Tafsiir, Hadith)', () {
    TafsirAudioStore storeFor(_Server server) => TafsirAudioStore(
      directory: dir,
      client: server,
      urlsFor: (name) => [Uri.parse('https://h/bukhari/$name')],
      retryBackoff: Duration.zero,
    );

    test('downloads only the Opus file when the server has it', () async {
      final server = _Server({'0001.opus': _opus, '0001.mp3': _mp3});
      final path = await storeFor(server).ensureDownloaded('0001.mp3');
      expect(server.requested, ['0001.opus']);
      expect(await File(path).readAsBytes(), _opus);
    });

    test('falls back to MP3 when Opus is missing', () async {
      final server = _Server({'0001.mp3': _mp3});
      final path = await storeFor(server).ensureDownloaded('0001.mp3');
      expect(server.requested, ['0001.opus', '0001.mp3']);
      expect(await File(path).readAsBytes(), _mp3);
    });

    test(
      'falls back past the declared format when it is missing too',
      () async {
        final server = _Server({'0001.m4a': _mp3});
        final path = await storeFor(server).ensureDownloaded('0001.mp3');
        expect(server.requested, ['0001.opus', '0001.mp3', '0001.m4a']);
        expect(await File(path).readAsBytes(), _mp3);
      },
    );

    test('platforms without Opus never ask for it', () async {
      AudioFormatPolicy.debugPlaysOpusOverride = false;
      final server = _Server({'0001.opus': _opus, '0001.mp3': _mp3});
      await storeFor(server).ensureDownloaded('0001.mp3');
      expect(server.requested, ['0001.mp3']);
    });

    test('a resumed download asks the same format it started with', () async {
      final server = _Server({'0001.mp3': _mp3})..cutAfter = 4;
      // Opus appears on the server between the drop and the resume: the rest
      // must still come from the MP3 the `.part` started as.
      server.onCut = () => server.files['0001.opus'] = _opus;
      final path = await storeFor(server).ensureDownloaded('0001.mp3');
      expect(server.requested, ['0001.opus', '0001.mp3', '0001.mp3']);
      expect(await File(path).readAsBytes(), _mp3);
      expect(File('$path.part.src').existsSync(), isFalse);
    });
  });

  group('resolveStream (Adkar)', () {
    test('streams Opus when present', () async {
      final server = _Server({'75.opus': _opus, '75.mp3': _mp3});
      final url = await AudioFormatPolicy.resolveStream(
        Uri.parse('https://h/audio/ar/75.mp3'),
        client: server,
      );
      expect(url.pathSegments.last, '75.opus');
    });

    test('keeps MP3, without probing it, when Opus is missing', () async {
      final server = _Server({'75.mp3': _mp3});
      final url = await AudioFormatPolicy.resolveStream(
        Uri.parse('https://h/audio/ar/75.mp3'),
        client: server,
      );
      expect(url.pathSegments.last, '75.mp3');
      expect(server.requested, ['75.opus']);
    });

    test('offline gives the declared URL', () async {
      final url = await AudioFormatPolicy.resolveStream(
        Uri.parse('https://h/audio/ar/75.mp3'),
        client: _Offline(),
      );
      expect(url.pathSegments.last, '75.mp3');
    });
  });
}
