// The explanation of a hadith, heard as a stretch of a recorded lesson: where
// it is found, how it is kept up to date, and how it plays.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/audio/audio_format_policy.dart';
import 'package:quran_app/features/audio/data/timing_files.dart';
import 'package:quran_app/features/hadith/data/hadith_audio_controller.dart';
import 'package:quran_app/features/hadith/data/hadith_tafsir_config.dart';
import 'package:quran_app/features/hadith/data/hadith_tafsir_timings.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/presentation/hadith_page.dart';
import 'package:quran_app/features/hadith/presentation/hadith_provider.dart';

import 'support/fake_audio_player_engine.dart';
import 'support/fake_hadith_repository.dart';

const _bukhari = HadithBook(
  id: 1,
  slug: 'bukhari',
  nameAr: 'صحيح البخاري',
  nameEn: 'Sahih al-Bukhari',
  sortOrder: 1,
);
const _muslim = HadithBook(
  id: 2,
  slug: 'muslim',
  nameAr: 'صحيح مسلم',
  nameEn: 'Sahih Muslim',
  sortOrder: 2,
);

Hadith _hadith(int number, {String? joined, int copy = 1}) => Hadith(
  id: number * 10 + copy,
  bookId: 1,
  chapterId: 10,
  hadithNumber: number,
  reference: 'Sahih al-Bukhari $number',
  inBookReference: joined,
  narrator: null,
  arabicText: 'نص $number',
  translationText: null,
  grade: null,
  hadithKey: 'bukhari:$number${copy > 1 ? '#$copy' : ''}',
);

/// Rows in the form the server publishes.
const _rows = [
  ['1', '1', 1000, 5000],
  ['1', '2', 5000, 9000],
  ['1', '3/4', 9000, 12000],
  ['2', '5', 100, 400],
  ['18', '99-1', 100, 200],
  ['18', '100', 200, 300],
  ['32', '224', 7000, 8000],
  ['33', '224', 50, 90],
  ['46', '341', 100, 200],
  ['46', '342', 200, 300],
  ['280', '2559-1', 10, 20],
  ['280', '2559-2', 20, 30],
  ['368', '3417-1', 10, 20],
  ['369', '3417-2', 30, 40],
];

Map<String, Object?> _payload(List<List<Object>> rows) => {
  'kind': 'hadith_tafsir',
  'id': 1,
  'file_name': 'hadith_timings',
  'book': 'bukhari',
  'audio_folder': 'Tafsiir_hadith/1',
  'timings': rows,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => AudioFormatPolicy.debugPlaysOpusOverride = true);
  tearDownAll(() => AudioFormatPolicy.debugPlaysOpusOverride = null);
  setUp(AudioFormatAvailability.instance.clear);

  late Directory dir;
  late File file;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('hadith_explanation_test');
    file = File('${dir.path}/timings.json');
  });
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  HadithTafsirTimings savedTimings() {
    file.writeAsStringSync(jsonEncode(_payload(_rows)));
    return HadithTafsirTimings(file: file);
  }

  List<(String, int, int)> clips(HadithTafsirTimings timings, Hadith hadith) =>
      [
        for (final c in timings.clipsFor(_bukhari, hadith))
          (c.lesson, c.start.inMilliseconds, c.end.inMilliseconds),
      ];

  group('finding a hadith in the lessons', () {
    late HadithTafsirTimings timings;
    setUp(() async {
      timings = savedTimings();
      await timings.load();
    });

    test('by its number, in its own book only', () {
      expect(clips(timings, _hadith(2)), [('1', 5000, 9000)]);
      expect(clips(timings, _hadith(6)), isEmpty);
      expect(timings.clipsFor(_muslim, _hadith(2)), isEmpty);
    });

    test('hadiths explained together share one clip', () {
      expect(clips(timings, _hadith(3)), [('1', 9000, 12000)]);
      expect(clips(timings, _hadith(4)), [('1', 9000, 12000)]);
      expect(clips(timings, _hadith(3, joined: '4')), [('1', 9000, 12000)]);
    });

    test('joined hadiths explained in turn play as one clip', () {
      expect(clips(timings, _hadith(341, joined: '342')), [('46', 100, 300)]);
    });

    test('an explanation running into the next lesson has two clips', () {
      expect(clips(timings, _hadith(224)), [
        ('32', 7000, 8000),
        ('33', 50, 90),
      ]);
    });

    test('two hadiths sharing a number each get their own', () {
      expect(clips(timings, _hadith(2559)), [('280', 10, 20)]);
      expect(clips(timings, _hadith(2559, copy: 2)), [('280', 20, 30)]);
      expect(clips(timings, _hadith(99, copy: 2)), isEmpty);
      // The app has this one whole.
      expect(clips(timings, _hadith(3417)), [('368', 10, 20), ('369', 30, 40)]);
    });
  });

  group('sync', () {
    late List<List<Object>> published;
    String? listed;
    late List<String> requested;

    Future<HadithTafsirTimings> build() async {
      return HadithTafsirTimings(
        file: file,
        server: TimingFiles(
          baseUrl: Uri.parse('https://example.test/timings'),
          client: MockClient((request) async {
            requested.add(request.url.pathSegments.last);
            if (request.url.path.endsWith('/manifest.json')) {
              return http.Response(
                jsonEncode({
                  'format': 1,
                  'sets': [
                    // Tafsir 1: the same number, another kind.
                    {
                      'kind': 'tafsir',
                      'id': 1,
                      'name': 'old',
                      'files': [
                        {'name': 'hadith_timings', 'version': 'y'},
                      ],
                    },
                    {
                      'kind': 'quran',
                      'id': 41,
                      'name': 'Minshawi',
                      'files': [
                        {'name': 'ayah_timings', 'version': 'x'},
                      ],
                    },
                    if (listed != null)
                      {
                        'kind': 'hadith_tafsir',
                        'id': 1,
                        'name': 'Bukhari',
                        'files': [
                          {'name': 'hadith_timings', 'version': listed},
                        ],
                      },
                  ],
                }),
                200,
              );
            }
            return http.Response.bytes(
              utf8.encode(jsonEncode(_payload(published))),
              200,
            );
          }),
        ),
      );
    }

    setUp(() {
      published = [..._rows];
      listed = HadithTafsirTimings.versionOf(published);
      requested = [];
    });

    test('downloads once, and the copy serves the next launch', () async {
      final first = await build();
      expect(await first.sync(), isTrue);
      expect(clips(first, _hadith(1)), [('1', 1000, 5000)]);

      requested.clear();
      final next = await build();
      await next.load();
      expect(clips(next, _hadith(1)), [('1', 1000, 5000)]);
      expect(await next.sync(), isFalse);
      expect(requested, ['manifest.json']);
    });

    test('a set that is not the version listed is refused', () async {
      listed = 'f' * 64;
      final timings = await build();
      await expectLater(timings.sync(), throwsFormatException);
      expect(timings.isEmpty, isTrue);
      expect(file.existsSync(), isFalse);
    });

    test('a manifest without the set keeps the copy held', () async {
      final timings = await build();
      await timings.sync();
      listed = null;
      expect(await timings.sync(), isFalse);
      expect(timings.isEmpty, isFalse);
    });

    test('a damaged copy is fetched again', () async {
      file.writeAsStringSync('{"timings": [');
      final timings = await build();
      await timings.load();
      expect(timings.isEmpty, isTrue);
      expect(await timings.sync(), isTrue);
    });
  });

  group('playing', () {
    late FakeAudioPlayerEngine engine;
    late List<String> fetched;

    Future<HadithAudioController> build() async {
      final timings = savedTimings();
      await timings.load();
      engine = FakeAudioPlayerEngine()
        ..durationsToReturn = [const Duration(minutes: 1)];
      fetched = [];
      return HadithAudioController(
        engine: engine,
        cacheDirectory: dir,
        client: MockClient((request) async {
          fetched.add(request.url.path);
          return http.Response.bytes([1, 2], 200);
        }),
        explanations: timings,
        explanationConfig: HadithTafsirConfig(
          baseUrl: Uri.parse('https://example.org/Tafsiir_hadith/1'),
        ),
      );
    }

    /// Lets the fetch — real file IO — and what follows it finish.
    Future<void> settle(HadithAudioController audio) async {
      for (var i = 0; i < 200; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        if (i > 4 && audio.phase != HadithAudioPhase.loading) return;
      }
    }

    (int, int) clip() {
      final (start, end) = engine.clipCalls.last;
      return (start!.inMilliseconds, end!.inMilliseconds);
    }

    test(
      'plays the hadith\'s stretch of the lesson and no other file',
      () async {
        final audio = await build();
        await audio.play(_bukhari, _hadith(2), explanation: true);
        expect(audio.phase, HadithAudioPhase.playing);
        expect(audio.track!.explanation, isTrue);
        expect(fetched, ['/Tafsiir_hadith/1/1.opus']);
        expect(clip(), (5000, 9000));
        expect(audio.duration, const Duration(seconds: 4));
        await audio.close();
      },
    );

    test('its recording and its explanation are different tracks', () async {
      final audio = await build();
      await audio.play(_bukhari, _hadith(2), explanation: true);
      await audio.play(_bukhari, _hadith(2));
      expect(audio.track!.explanation, isFalse);
      expect(fetched.last, contains('Hadith_audio/bukhari/0002'));
      expect(engine.clipCalls, hasLength(1));
      await audio.close();
    });

    test('carries on, passing over a hadith explained with the last', () async {
      final audio = await build();
      final list = [
        for (final n in [2, 3, 4, 5, 6]) _hadith(n),
      ];
      await audio.play(_bukhari, list[1], playlist: list, explanation: true);
      expect(clip(), (9000, 12000));
      engine.fireCompleted();
      await settle(audio);
      expect(audio.track!.number, 5);
      expect(audio.track!.explanation, isTrue);
      expect(fetched, hasLength(2));
      // 6 is in no lesson: the run ends here.
      expect(audio.hasNext, isFalse);
      engine.fireCompleted();
      await settle(audio);
      expect(audio.phase, HadithAudioPhase.idle);
      await audio.close();
    });

    test('plays every clip of an explanation, then repeats it whole', () async {
      final audio = await build();
      audio.setEachRepeat(2);
      await audio.play(_bukhari, _hadith(224), explanation: true);
      final heard = [clip()];
      for (var i = 0; i < 3; i++) {
        engine.fireCompleted();
        await settle(audio);
        heard.add(clip());
      }
      expect(heard, [(7000, 8000), (50, 90), (7000, 8000), (50, 90)]);
      engine.fireCompleted();
      await settle(audio);
      expect(audio.phase, HadithAudioPhase.idle);
      await audio.close();
    });

    test('a range of hadiths explained together repeats', () async {
      final audio = await build();
      final list = [
        for (final n in [2, 3, 4]) _hadith(n),
      ];
      await audio.playRange(
        HadithAudioRange(
          book: _bukhari,
          hadiths: list,
          first: 1,
          last: 2,
          setRepeat: 2,
          explanation: true,
        ),
      );
      engine.fireCompleted();
      await settle(audio);
      expect(audio.phase, HadithAudioPhase.playing);
      expect(audio.track!.number, 3);
      engine.fireCompleted();
      await settle(audio);
      expect(audio.phase, HadithAudioPhase.idle);
      await audio.close();
    });

    test('nothing to explain where Opus does not play', () async {
      final audio = await build();
      AudioFormatPolicy.debugPlaysOpusOverride = false;
      addTearDown(() => AudioFormatPolicy.debugPlaysOpusOverride = true);
      expect(audio.canExplain(_bukhari, _hadith(1)), isFalse);
      await audio.close();
    });

    testWidgets('the headphone menu plays it and the bar names it', (
      tester,
    ) async {
      final audio = (await tester.runAsync(build))!;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(
              create: (_) => HadithProvider(
                FakeHadithRepository(
                  books: const [_bukhari],
                  chapters: const [
                    HadithChapter(
                      id: 10,
                      bookId: 1,
                      chapterNumber: 1,
                      titleAr: 'بدء الوحى',
                      titleEn: 'Revelation',
                    ),
                  ],
                  hadiths: [_hadith(2), _hadith(6)],
                ),
                books: const [_bukhari],
              ),
            ),
            ChangeNotifierProvider<HadithAudioController?>.value(value: audio),
          ],
          child: MaterialApp(
            home: HadithPage(
              book: _bukhari,
              initialHadithId: _hadith(2).id,
              onSwitchDestination: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('hadith-audio-button')), findsOneWidget);
      // One headphone button, as on the Mushaf; its menu offers both.
      await tester.tap(find.byKey(const Key('hadith-audio-button')));
      await tester.pumpAndSettle();
      expect(audio.phase, HadithAudioPhase.idle);
      expect(find.text('Hadith text'), findsWidgets);
      await tester.tap(find.text('Sh Cabdillaahi Cali Geelle'));
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      expect(audio.phase, HadithAudioPhase.playing);
      expect(
        tester.widget<Text>(find.byKey(const Key('hadith-audio-title'))).data,
        'Sahih al-Bukhari (Sh Cabdillaahi Cali Geelle)',
      );
      await tester.tap(find.byKey(const Key('hadith-audio-stop')));
      await tester.pump();

      // A hadith in no lesson has its recording alone: no menu to open.
      tester
          .widget<PageView>(find.byKey(const Key('hadith-reader-page-view')))
          .controller!
          .jumpToPage(2);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hadith-audio-button')));
      await tester.pump();
      expect(find.text('Sh Cabdillaahi Cali Geelle'), findsNothing);
      expect(audio.track!.explanation, isFalse);
      await tester.runAsync(audio.close);
    });
  });
}
