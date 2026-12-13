import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_app/core/audio/audio_format_policy.dart';
import 'package:quran_app/features/audio/data/tafsir_audio_store.dart';
import 'package:quran_app/features/hadith/data/hadith_audio_config.dart';
import 'package:quran_app/features/hadith/data/hadith_audio_controller.dart';
import 'package:quran_app/features/hadith/data/hadith_audio_file_numbers.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_audio_player_engine.dart';

const _bukhari = HadithBook(
  id: 1,
  slug: 'bukhari',
  nameAr: 'صحيح البخاري',
  nameEn: 'Sahih al-Bukhari',
  sortOrder: 1,
);

HadithBook _book(String slug) =>
    HadithBook(id: 9, slug: slug, nameAr: slug, nameEn: slug, sortOrder: 9);

Hadith _hadith(int id, int? number) => Hadith(
  id: id,
  bookId: 1,
  chapterId: 1,
  hadithNumber: number,
  reference: 'Sahih al-Bukhari $number',
  inBookReference: null,
  narrator: null,
  arabicText: 'نص',
  translationText: null,
  grade: null,
);

Hadith _keyed(int number, String key) => Hadith(
  id: 1,
  bookId: 2,
  chapterId: 1,
  hadithNumber: number,
  reference: 'Sahih Muslim $number',
  inBookReference: null,
  narrator: null,
  arabicText: 'نص',
  translationText: null,
  grade: null,
  hadithKey: key,
);

Future<void> settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  // These fakes serve any file name; Opus-first ordering is covered by
  // audio_format_policy_test.dart, so here the declared format is asked.
  setUpAll(() => AudioFormatPolicy.debugPlaysOpusOverride = false);
  tearDownAll(() => AudioFormatPolicy.debugPlaysOpusOverride = null);
  setUp(AudioFormatAvailability.instance.clear);

  group('HadithAudioConfig', () {
    final config = HadithAudioConfig(
      baseUrl: Uri.parse('https://example.org/Hadith_audio'),
    );

    test('names files with four digits, never three', () {
      expect(HadithAudioConfig.fileNameFor(1), '0001.mp3');
      expect(HadithAudioConfig.fileNameFor(12), '0012.mp3');
      expect(HadithAudioConfig.fileNameFor(345), '0345.mp3');
      expect(HadithAudioConfig.fileNameFor(7563), '7563.mp3');
    });

    test('builds the server path from the book slug and number', () {
      expect(
        config.urlFor('bukhari', 1).toString(),
        'https://example.org/Hadith_audio/bukhari/0001.mp3',
      );
      expect(
        config.urlFor('abudawud', 5274).toString(),
        'https://example.org/Hadith_audio/abudawud/5274.mp3',
      );
    });

    test('keeps the base path whether or not it ends in a slash', () {
      final slashed = HadithAudioConfig(
        baseUrl: Uri.parse('https://example.org/Hadith_audio/'),
      );
      expect(
        slashed.urlFor('malik', 7).toString(),
        'https://example.org/Hadith_audio/malik/0007.mp3',
      );
    });

    test('Musnad Ahmad lives in musnad-ahmad/ as r + five digits .ogg', () {
      expect(
        config.urlFor('ahmad', 1).toString(),
        'https://example.org/Hadith_audio/musnad-ahmad/r00001.ogg',
      );
      expect(
        config.urlFor('ahmad', 1432).toString(),
        'https://example.org/Hadith_audio/musnad-ahmad/r01432.ogg',
      );
    });

    test('every book with a folder on the server, Darimi has none', () {
      expect(HadithAudioConfig.sources.keys, {
        'bukhari',
        'muslim',
        'abudawud',
        'tirmidhi',
        'nasai',
        'ibnmajah',
        'malik',
        'ahmad',
      });
      expect(HadithAudioConfig.sourceFor('darimi'), isNull);
      expect(
        HadithAudioController.canPlay(_book('darimi'), _hadith(1, 1)),
        isFalse,
      );
    });

    test('most books find a file by the hadith number itself', () {
      expect(HadithAudioConfig.fileNumberOf('bukhari', _hadith(1, 6)), 6);
      expect(
        HadithAudioConfig.fileNumberOf('bukhari', _hadith(1, null)),
        isNull,
      );
    });

    test('Muslim and Malik find their Shamela-numbered file by hadith key', () {
      // Abdul-Baqi 9 in the DB is Shamela 97 on the server (Kitab al-Iman
      // begins at 93).
      expect(
        HadithAudioConfig.fileNumberOf('muslim', _keyed(9, 'muslim:9')),
        97,
      );
      expect(muslimAudioFileNumbers['muslim:9'], 97);
      expect(malikAudioFileNumbers, isNotEmpty);
      // Not by the number: hadith 9 without its key has no file.
      expect(HadithAudioConfig.fileNumberOf('muslim', _hadith(1, 9)), isNull);
      expect(
        HadithAudioController.canPlay(_book('muslim'), _hadith(1, 9)),
        isFalse,
      );
      // A key the table leaves out (no confident match) has no file.
      expect(
        HadithAudioConfig.fileNumberOf('malik', _keyed(1, 'malik:none')),
        isNull,
      );
    });

    test(
      'a mapped hadith fetches its Shamela file but keeps its own number',
      () {
        final track = HadithAudioTrack(_book('muslim'), _keyed(9, 'muslim:9'));
        expect(track.number, 9);
        expect(track.fileNumber, 97);
        expect(
          config.urlFor('muslim', track.fileNumber).toString(),
          'https://example.org/Hadith_audio/muslim/0097.mp3',
        );
      },
    );

    test('defaults to the capital-H folder on the project server', () {
      expect(
        HadithAudioConfig.dev.urlFor('bukhari', 1).toString(),
        'https://212.47.78.160/Hadith_audio/bukhari/0001.mp3',
      );
    });
  });

  group('HadithAudioController', () {
    late Directory cache;
    late FakeAudioPlayerEngine engine;
    late List<Uri> requested;
    late HadithAudioController controller;

    HadithAudioController build(
      Future<http.Response> Function(http.Request) handler,
    ) {
      return HadithAudioController(
        engine: engine,
        cacheDirectory: cache,
        client: MockClient((request) {
          requested.add(request.url);
          return handler(request);
        }),
        config: HadithAudioConfig(
          baseUrl: Uri.parse('https://example.org/Hadith_audio'),
        ),
      );
    }

    setUp(() {
      cache = Directory.systemTemp.createTempSync('hadith_audio_test');
      engine = FakeAudioPlayerEngine()
        ..durationsToReturn = [const Duration(seconds: 42)];
      requested = [];
    });

    tearDown(() async {
      await controller.close();
      if (cache.existsSync()) cache.deleteSync(recursive: true);
    });

    test(
      'fetches the four-digit file for the book, then plays it from disk',
      () async {
        controller = build((_) async => http.Response.bytes([1, 2, 3], 200));

        await controller.play(_bukhari, _hadith(10, 1));

        expect(
          requested.single.toString(),
          'https://example.org/Hadith_audio/bukhari/0001.mp3',
        );
        expect(engine.loadedPaths.single, endsWith('0001.mp3'));
        expect(File(engine.loadedPaths.single).readAsBytesSync(), [1, 2, 3]);
        expect(engine.playCalls, 1);
        expect(controller.phase, HadithAudioPhase.playing);
        expect(controller.duration, const Duration(seconds: 42));
        expect(controller.isActive, isTrue);
      },
    );

    test('pause then play resumes in place, without fetching again', () async {
      controller = build((_) async => http.Response.bytes([1], 200));
      final hadith = _hadith(10, 1);

      await controller.play(_bukhari, hadith);
      await controller.togglePlayPause();
      expect(controller.phase, HadithAudioPhase.paused);
      expect(engine.pauseCalls, 1);

      await controller.togglePlayPause();
      expect(controller.phase, HadithAudioPhase.playing);
      expect(requested, hasLength(1));
      expect(engine.loadedPaths, hasLength(1));
      expect(engine.seekCalls, isEmpty);
    });

    test('seek is clamped to the recording', () async {
      controller = build((_) async => http.Response.bytes([1], 200));
      await controller.play(_bukhari, _hadith(10, 1));

      await controller.seek(const Duration(minutes: 5));
      await controller.seek(const Duration(seconds: -3));

      expect(engine.seekCalls, [const Duration(seconds: 42), Duration.zero]);
    });

    test('rewind and fast-forward step 10 s each, clamped', () async {
      controller = build((_) async => http.Response.bytes([1], 200));
      await controller.play(_bukhari, _hadith(10, 1));

      await controller.fastForward();
      expect(controller.position, const Duration(seconds: 10));
      await controller.fastForward();
      await controller.rewind();
      expect(controller.position, const Duration(seconds: 10));
      await controller.fastForward();
      await controller.fastForward();
      await controller.fastForward();
      await controller.fastForward();
      expect(controller.position, const Duration(seconds: 42));
      await controller.rewind();
      await controller.rewind();
      await controller.rewind();
      await controller.rewind();
      await controller.rewind();
      expect(controller.position, Duration.zero);
    });

    test(
      'pausing keeps the position, and resuming carries on from it',
      () async {
        controller = build((_) async => http.Response.bytes([1], 200));
        final hadith = _hadith(10, 1);
        await controller.play(_bukhari, hadith);
        await controller.seek(const Duration(seconds: 17));

        await controller.pause();
        await controller.play(_bukhari, hadith);

        expect(controller.phase, HadithAudioPhase.playing);
        expect(controller.position, const Duration(seconds: 17));
        expect(engine.seekCalls, [const Duration(seconds: 17)]);
      },
    );

    test('a finished hadith goes idle, and Play starts it over', () async {
      controller = build((_) async => http.Response.bytes([1], 200));
      final hadith = _hadith(10, 1);
      await controller.play(_bukhari, hadith);

      engine.fireCompleted();
      await settle();
      expect(controller.phase, HadithAudioPhase.idle);
      expect(controller.isActive, isFalse);

      await controller.play(_bukhari, hadith);
      expect(engine.seekCalls, [Duration.zero]);
      expect(engine.loadedPaths, hasLength(1));
      expect(controller.phase, HadithAudioPhase.playing);
    });

    test('a hadith with no recording reports it as not recorded', () async {
      controller = build((_) async => http.Response('not found', 404));

      await controller.play(_bukhari, _hadith(10, 9));

      expect(controller.phase, HadithAudioPhase.failed);
      expect(controller.failure, TafsirDownloadFailure.notOnServer);
      expect(engine.loadedPaths, isEmpty);
      expect(controller.isActive, isFalse);
      expect(
        cache.listSync(recursive: true).whereType<File>(),
        isEmpty,
        reason: 'no partial file is left to be mistaken for a recording',
      );
    });

    test('no network is reported as such, and Retry fetches again', () async {
      var online = false;
      controller = build((_) async {
        if (!online) throw http.ClientException('Failed host lookup');
        return http.Response.bytes([1], 200);
      });
      final hadith = _hadith(10, 1);

      await controller.play(_bukhari, hadith);
      expect(controller.phase, HadithAudioPhase.failed);
      expect(controller.failure, TafsirDownloadFailure.noInternet);

      online = true;
      await controller.togglePlayPause();
      expect(controller.phase, HadithAudioPhase.playing);
      expect(controller.failure, isNull);
    });

    test('a hadith already fetched plays without the network', () async {
      controller = build((_) async => http.Response.bytes([7], 200));
      await controller.play(_bukhari, _hadith(10, 1));
      await controller.play(_bukhari, _hadith(11, 2));
      await controller.play(_bukhari, _hadith(10, 1));

      expect(requested.map((url) => url.pathSegments.last), [
        '0001.mp3',
        '0002.mp3',
      ]);
      expect(engine.loadedPaths, hasLength(3));
    });

    test('another hadith replaces the one playing', () async {
      controller = build((_) async => http.Response.bytes([1], 200));
      await controller.play(_bukhari, _hadith(10, 1));
      await controller.play(_bukhari, _hadith(11, 2));

      expect(engine.stopCalls, 1);
      expect(controller.track!.hadith.id, 11);
      expect(controller.phase, HadithAudioPhase.playing);
    });

    test('stop ends the session but remembers the hadith', () async {
      controller = build((_) async => http.Response.bytes([1], 200));
      await controller.play(_bukhari, _hadith(10, 1));
      await controller.stop();

      expect(controller.phase, HadithAudioPhase.idle);
      expect(controller.isActive, isFalse);
      expect(controller.track!.hadith.id, 10);
      expect(engine.stopCalls, 1);
    });

    test('a hadith without a number is never fetched', () async {
      controller = build((_) async => http.Response.bytes([1], 200));
      final unnumbered = _hadith(10, null);

      expect(HadithAudioController.canPlay(_bukhari, unnumbered), isFalse);
      await controller.play(_bukhari, unnumbered);
      expect(requested, isEmpty);
      expect(controller.phase, HadithAudioPhase.idle);
    });

    test('a book with no recordings is never fetched', () async {
      controller = build((_) async => http.Response.bytes([1], 200));

      await controller.play(_book('muslim'), _hadith(10, 1));
      await controller.prefetch(_book('muslim'), [_hadith(11, 2)]);

      expect(requested, isEmpty);
      expect(controller.phase, HadithAudioPhase.idle);
    });

    test('Musnad Ahmad is fetched under its own folder and name', () async {
      controller = build((_) async => http.Response.bytes([1], 200));

      await controller.play(_book('ahmad'), _hadith(10, 7));

      expect(
        requested.single.toString(),
        'https://example.org/Hadith_audio/musnad-ahmad/r00007.ogg',
      );
      expect(controller.phase, HadithAudioPhase.playing);
    });

    test(
      'playing fetches that hadith first, then the next nine — not ten',
      () async {
        controller = build((_) async => http.Response.bytes([1], 200));
        final upcoming = [for (var n = 2; n <= 15; n++) _hadith(100 + n, n)];

        await controller.play(_bukhari, _hadith(101, 1), upcoming: upcoming);
        await controller.pendingPrefetch;

        expect(requested.map((url) => url.pathSegments.last), [
          for (var n = 1; n <= 10; n++) HadithAudioConfig.fileNameFor(n),
        ]);
        expect(engine.loadedPaths, hasLength(1), reason: 'only one plays');
      },
    );

    test('prefetch skips a hadith not recorded yet and carries on', () async {
      controller = build(
        (request) async => request.url.pathSegments.last.startsWith('0003.')
            ? http.Response('not found', 404)
            : http.Response.bytes([1], 200),
      );

      await controller.prefetch(_bukhari, [
        _hadith(2, 2),
        _hadith(3, 3),
        _hadith(4, 4),
      ]);

      // 0003 is asked in every fallback format before it is skipped.
      expect(requested.map((url) => url.pathSegments.last), [
        '0002.mp3',
        '0003.mp3',
        '0003.m4a',
        '0003.aac',
        '0003.ogg',
        '0004.mp3',
      ]);

      // What was fetched ahead plays with no further request.
      requested.clear();
      await controller.play(_bukhari, _hadith(4, 4));
      expect(requested, isEmpty);
      expect(controller.phase, HadithAudioPhase.playing);
    });

    test('a newer prefetch replaces the older one', () async {
      controller = build((_) async => http.Response.bytes([1], 200));

      final older = controller.prefetch(_bukhari, [
        for (var n = 1; n <= 9; n++) _hadith(n, n),
      ]);
      final newer = controller.prefetch(_bukhari, [_hadith(50, 50)]);
      await Future.wait([older, newer]);

      // The older run stops after the file it already had on its way.
      expect(
        requested.map((url) => url.pathSegments.last),
        unorderedEquals(['0001.mp3', '0050.mp3']),
      );
    });

    Future<void> finish() async {
      engine.fireCompleted();
      // Let the completion's follow-up (a replay or the next fetch) land.
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    }

    test('Repeat plays the same hadith again before it ends', () async {
      controller = build((_) async => http.Response.bytes([1], 200));
      controller.setEachRepeat(2);
      await controller.play(_bukhari, _hadith(10, 1));

      await finish();
      expect(controller.phase, HadithAudioPhase.playing);
      expect(engine.seekCalls.last, Duration.zero);
      expect(engine.playCalls, 2);

      await finish();
      expect(controller.phase, HadithAudioPhase.idle);
    });

    test('a range plays From to To, repeats the set, then stops', () async {
      controller = build((_) async => http.Response.bytes([1], 200));
      final list = [for (var n = 1; n <= 4; n++) _hadith(100 + n, n)];

      await controller.playRange(
        HadithAudioRange(
          book: _bukhari,
          hadiths: list,
          first: 1,
          last: 2,
          setRepeat: 2,
        ),
      );
      final heard = <int>[controller.track!.number];
      for (var i = 0; i < 4; i++) {
        await finish();
        if (controller.phase == HadithAudioPhase.playing) {
          heard.add(controller.track!.number);
        }
      }

      expect(heard, [2, 3, 2, 3]);
      expect(controller.phase, HadithAudioPhase.idle);
    });

    test('with "only the range" off, playback carries on past To', () async {
      controller = build((_) async => http.Response.bytes([1], 200));
      final list = [for (var n = 1; n <= 3; n++) _hadith(100 + n, n)];

      await controller.playRange(
        HadithAudioRange(
          book: _bukhari,
          hadiths: list,
          first: 0,
          last: 0,
          onlyRange: false,
        ),
      );
      await finish();
      expect(controller.track!.number, 2);
      await finish();
      expect(controller.track!.number, 3);
      await finish();
      expect(controller.phase, HadithAudioPhase.idle);
    });

    test('speed carries over to the next hadith', () async {
      controller = build((_) async => http.Response.bytes([1], 200));
      await controller.play(_bukhari, _hadith(10, 1));
      await controller.cycleSpeed();
      expect(controller.speed, 1.25);

      await controller.play(_bukhari, _hadith(11, 2));
      expect(engine.speedCalls.last, 1.25);
    });

    test('with the reader list, playback carries on until Stop', () async {
      controller = build((_) async => http.Response.bytes([1], 200));
      final list = [
        _hadith(101, 1),
        _hadith(102, null), // no recording: passed over
        _hadith(103, 3),
        _hadith(104, 4),
      ];

      await controller.play(_bukhari, list[0], playlist: list);
      await finish();
      expect(controller.phase, HadithAudioPhase.playing);
      expect(controller.track!.number, 3);

      await controller.stop();
      expect(controller.isActive, isFalse);
      expect(controller.track!.number, 3);
    });

    test('carries on to the end of the list, then goes idle', () async {
      controller = build((_) async => http.Response.bytes([1], 200));
      final list = [_hadith(101, 1), _hadith(102, 2)];

      await controller.play(_bukhari, list[0], playlist: list);
      await finish();
      expect(controller.track!.number, 2);
      await finish();
      expect(controller.phase, HadithAudioPhase.idle);
    });

    test('Repeat plays each hadith its times, then moves on', () async {
      controller = build((_) async => http.Response.bytes([1], 200));
      controller.setEachRepeat(2);
      final list = [_hadith(101, 1), _hadith(102, 2)];

      await controller.play(_bukhari, list[0], playlist: list);
      await finish();
      expect(controller.track!.number, 1);
      await finish();
      expect(controller.track!.number, 2);
    });

    test('a hadith missing on the server is skipped, not a stop', () async {
      controller = build(
        (request) async => request.url.path.contains('/0002.')
            ? http.Response('', 404)
            : http.Response.bytes([1], 200),
      );
      final list = [_hadith(101, 1), _hadith(102, 2), _hadith(103, 3)];

      await controller.play(_bukhari, list[0], playlist: list);
      await finish();
      await settle();
      expect(controller.phase, HadithAudioPhase.playing);
      expect(controller.track!.number, 3);
    });

    test('next and previous move through the list', () async {
      controller = build((_) async => http.Response.bytes([1], 200));
      final list = [_hadith(101, 1), _hadith(102, 2), _hadith(103, 3)];

      await controller.play(_bukhari, list[1], playlist: list);
      expect(controller.hasPrevious, isTrue);
      expect(controller.hasNext, isTrue);

      await controller.next();
      expect(controller.track!.number, 3);
      expect(controller.hasNext, isFalse);
      await controller.next();
      expect(controller.track!.number, 3);

      await controller.previous();
      await controller.previous();
      expect(controller.track!.number, 1);
      expect(controller.phase, HadithAudioPhase.playing);
    });

    test('speed and Repeat are kept for the next session', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      controller = HadithAudioController(
        engine: engine,
        cacheDirectory: cache,
        client: MockClient((_) async => http.Response.bytes([1], 200)),
        prefs: prefs,
      );
      await controller.setSpeed(1.5);
      controller.setEachRepeat(3);
      await controller.close();

      engine = FakeAudioPlayerEngine()
        ..durationsToReturn = [const Duration(seconds: 42)];
      controller = HadithAudioController(
        engine: engine,
        cacheDirectory: cache,
        client: MockClient((_) async => http.Response.bytes([1], 200)),
        config: HadithAudioConfig(
          baseUrl: Uri.parse('https://example.org/Hadith_audio'),
        ),
        prefs: prefs,
      );
      expect(controller.speed, 1.5);
      expect(controller.eachRepeat, 3);
      await controller.play(_bukhari, _hadith(10, 1));
      expect(engine.speedCalls.last, 1.5);
    });
  });
}
