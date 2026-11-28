// Subac with AI listening: the reciter recites an ayah, then the reader taps
// the mic for their ayah (here a reader who taps at once), which is uncovered word by word as it is said
// right. Mistakes earn a second try, then a hint and a last try; the session
// never stops on an ayah, and ↻ goes over the ayahs that needed a hint.
//
// Driven through the same fake audio engine as subac_controller_test.dart,
// with a scripted ear (hifz_fakes.dart): the reader "speaks" one second into
// the turn and the result is reported at once.
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:quran_app/features/audio/data/audio_playback_service.dart';
import 'package:quran_app/features/audio/data/audio_queue.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/audio/domain/audio_file_naming.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/audio/domain/reciter.dart';
import 'package:quran_app/features/hifz/domain/hifz_lesson.dart';
import 'package:quran_app/features/hifz/domain/hifz_word.dart';
import 'package:quran_app/features/quran/domain/surah.dart';
import 'package:quran_app/features/subac/data/subac_controller.dart';
import 'package:quran_app/features/subac/domain/subac_phase.dart';
import 'package:quran_app/features/subac/domain/subac_setup.dart';

import '../hifz/hifz_fakes.dart';
import '../support/fake_audio_player_engine.dart';
import '../support/fake_quran_metadata_repository.dart';

Surah _surah(int number, int ayahCount) => Surah(
  number: number,
  arabicName: 'surah $number',
  transliteration: 'Surah $number',
  meaning: 'Surah $number',
  ayahCount: ayahCount,
  revelationType: RevelationType.meccan,
  startPage: 1,
);

const _reciter = Reciter(
  id: 1,
  name: 'Test Reciter',
  baseUrl: 'https://everyayah.com/data/Test_Reciter_128kbps/',
  isGapless: false,
);

void main() {
  final metadata = FakeQuranMetadataRepository([_surah(1, 7), _surah(2, 5)]);
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('subac_listening_test');
    for (var a = 1; a <= 7; a++) {
      File(
        p.join(dir.path, AudioFileNaming.fileNameFor(1, a, 'mp3')),
      ).writeAsBytesSync([1]);
    }
  });
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  late FakeAudioPlayerEngine engine;

  SubacController build(FakeEar ear) {
    final queue = AudioQueue(
      _reciter,
      const AyahPosition(1, 1),
      const AyahPosition(2, 5),
      quranMetadata: metadata,
      audioDirectory: dir,
    );
    engine = FakeAudioPlayerEngine()
      ..durationsToReturn = [const Duration(seconds: 4)];
    final service = AudioPlaybackService(queue: queue, engine: engine);
    final c = SubacController(
      playback: service,
      playbackState: PlaybackStateRepository(service),
      quranMetadata: metadata,
      ear: ear,
      words: FakeSource(),
    );
    return c;
  }

  const setup = SubacSetup(
    start: AyahPosition(1, 1),
    end: AyahPosition(1, 4),
    reciterStarts: true,
  );

  /// Starts the session and lets the reciter finish ayah 1: the reader's turn
  /// on ayah 2 is open — its beep played, the mic open by itself.
  void toFirstTurn(FakeAsync async, SubacController c) {
    c.start(setup);
    async.flushMicrotasks();
    expect(c.aiActive, isTrue);
    expect(c.phase, SubacPhase.reciterPlaying);
    engine.fireCompleted();
    async.flushMicrotasks();
    async.elapse(SubacController.cueLead);
    async.flushMicrotasks();
  }

  /// One try: the reader speaks after a second; then silence ends the turn
  /// (or, all words reached, the end grace does). Steps forward until the
  /// try has ended — the controller is between tries, or the ayah is done.
  /// The reader speaks, then — with words still to fix, the mic staying
  /// open — taps ✓. A try with everything right ends by itself first.
  void oneTry(FakeAsync async, SubacController c) {
    async.elapse(const Duration(seconds: 1) + SubacController.endGrace);
    async.flushMicrotasks();
    if (c.isListening) c.finishTurn();
    async.flushMicrotasks();
  }

  test(
    'the mic opens on the reader\'s tap; the ayah is hidden word by word',
    () {
      fakeAsync((async) {
        final ear = FakeEar(script: [Try.good]);
        final c = build(ear);
        toFirstTurn(async, c);

        expect(c.phase, SubacPhase.userReading);
        expect(c.currentAyah, const AyahPosition(1, 2));
        expect(c.isListening, isTrue);
        expect(
          c.ownsMic,
          isTrue,
          reason: 'so the reader does not take it for a call',
        );
        expect(c.isRevealed(1, 2), isFalse);
        expect(c.hiddenWordsOf(1, 2), {1, 2, 3});
        expect(
          c.hiddenWordsOf(1, 3),
          isNull,
          reason: 'a later ayah is wholly hidden',
        );

        c.stop();
        async.flushMicrotasks();
      });
    },
  );

  test(
    'all right first try: words appear, green ring, the reciter goes on',
    () {
      fakeAsync((async) {
        final ear = FakeEar(script: [Try.good]);
        final c = build(ear);
        toFirstTurn(async, c);

        async.elapse(const Duration(seconds: 1));
        async.flushMicrotasks();
        expect(
          c.hiddenWordsOf(1, 2),
          isEmpty,
          reason: 'every word said right shows',
        );
        expect(c.marks[(1, 2, 1)], HifzWordStatus.correct);

        async.elapse(SubacController.endGrace);
        async.flushMicrotasks();
        expect(c.phase, SubacPhase.reciterPlaying);
        expect(c.currentAyah, const AyahPosition(1, 3));
        expect(c.isRevealed(1, 2), isTrue);
        expect(c.grades[(1, 2)], HifzAyahGrade.good);
        expect(c.ownsMic, isFalse);
        expect(ear.turns, 1);

        c.stop();
        async.flushMicrotasks();
      });
    },
  );

  test(
    'a mistake: the words to fix stay hidden in red, a second try fixes them',
    () {
      fakeAsync((async) {
        final ear = FakeEar(script: [Try.bad, Try.good]);
        final c = build(ear);
        toFirstTurn(async, c);

        oneTry(async, c);
        expect(c.isBetweenTries, isTrue);
        expect(c.phase, SubacPhase.userReading);
        expect(c.hiddenWordsOf(1, 2), {
          2,
          3,
        }, reason: 'only the right word shows');
        expect(c.marks[(1, 2, 2)], HifzWordStatus.missed);

        async.elapse(SubacController.betweenTries);
        async.flushMicrotasks();
        expect(c.isListening, isTrue);
        expect(c.recallTry, 2);
        expect(
          c.marks[(1, 2, 2)],
          isNull,
          reason: 'a word not said yet this try shows no old red',
        );

        async.elapse(const Duration(seconds: 1) + SubacController.endGrace);
        async.flushMicrotasks();
        expect(c.currentAyah, const AyahPosition(1, 3));
        expect(
          c.grades[(1, 2)],
          HifzAyahGrade.retried,
          reason: 'fixed on the second try: yellow',
        );
        expect(c.weakAyahs, isEmpty);

        c.stop();
        async.flushMicrotasks();
      });
    },
  );

  test(
    'still wrong after two tries: the word shows as a hint, one last try, red ring',
    () {
      fakeAsync((async) {
        final ear = FakeEar(script: [Try.bad, Try.bad, Try.bad]);
        final c = build(ear);
        toFirstTurn(async, c);

        oneTry(async, c);
        async.elapse(SubacController.betweenTries);
        async.flushMicrotasks();
        oneTry(async, c);
        expect(c.isBetweenTries, isTrue);
        expect(c.hiddenWordsOf(1, 2), isEmpty, reason: 'the hints are shown');
        expect(
          c.marks[(1, 2, 2)],
          HifzWordStatus.wrong,
          reason: 'a hint is red',
        );

        async.elapse(SubacController.betweenTries);
        async.flushMicrotasks();
        expect(c.recallTry, 3);
        oneTry(async, c);

        expect(
          c.currentAyah,
          const AyahPosition(1, 3),
          reason: 'Subac never stops on an ayah',
        );
        expect(c.grades[(1, 2)], HifzAyahGrade.weak);
        expect(c.weakAyahs, [const AyahPosition(1, 2)]);
        expect(ear.turns, 3);

        c.stop();
        async.flushMicrotasks();
      });
    },
  );

  test('close words still close on the second try are accepted, no hint', () {
    fakeAsync((async) {
      final ear = FakeEar(script: [Try.close, Try.close]);
      final c = build(ear);
      toFirstTurn(async, c);

      oneTry(async, c);
      expect(c.isBetweenTries, isTrue, reason: 'close words need fixing');
      expect(c.marks[(1, 2, 2)], HifzWordStatus.unclear);
      expect(c.hiddenWordsOf(1, 2), {2, 3}, reason: 'close words stay hidden');

      async.elapse(SubacController.betweenTries);
      async.flushMicrotasks();
      oneTry(async, c);
      expect(c.currentAyah, const AyahPosition(1, 3));
      expect(c.grades[(1, 2)], HifzAyahGrade.retried);

      c.stop();
      async.flushMicrotasks();
    });
  });

  test('✓ ends the try at once', () {
    fakeAsync((async) {
      final ear = FakeEar(script: [Try.silent]);
      final c = build(ear);
      toFirstTurn(async, c);
      c.finishTurn();
      async.flushMicrotasks();
      expect(c.isListening, isFalse);
      expect(
        c.isBetweenTries,
        isTrue,
        reason: 'nothing said: every word missed',
      );

      c.stop();
      async.flushMicrotasks();
    });
  });

  test('pause drops the try and closes the mic; resume opens it again', () {
    fakeAsync((async) {
      final ear = FakeEar(script: [Try.silent, Try.good]);
      final c = build(ear);
      toFirstTurn(async, c);

      c.pause();
      async.flushMicrotasks();
      expect(c.isListening, isFalse);
      expect(c.ownsMic, isFalse);
      async.elapse(const Duration(seconds: 30));
      expect(c.phase, SubacPhase.userReading, reason: 'paused means paused');

      c.resume();
      async.flushMicrotasks();
      expect(c.isListening, isTrue);
      expect(c.recallTry, 1, reason: 'the dropped try does not count');
      async.elapse(const Duration(seconds: 1) + SubacController.endGrace);
      async.flushMicrotasks();
      expect(c.grades[(1, 2)], HifzAyahGrade.good);

      c.stop();
      async.flushMicrotasks();
    });
  });

  test(
    'a session that ends with weak ayahs: ↻ goes over just them, after their ayah before',
    () {
      fakeAsync((async) {
        final ear = FakeEar(script: [Try.bad, Try.bad, Try.bad, Try.good]);
        final c = build(ear);
        toFirstTurn(async, c);

        // Ayah 2: three bad tries, then the reciter takes ayah 3.
        for (var t = 0; t < 3; t++) {
          oneTry(async, c);
          async.elapse(SubacController.betweenTries);
          async.flushMicrotasks();
        }
        expect(c.currentAyah, const AyahPosition(1, 3));
        engine.fireCompleted();
        async.flushMicrotasks();
        // Ayah 4 (the last) said right, once the beep has played.
        async.elapse(
          SubacController.cueLead +
              const Duration(seconds: 1) +
              SubacController.endGrace,
        );
        async.flushMicrotasks();
        expect(c.phase, SubacPhase.completed);
        expect(c.recalledCount, 2);
        expect(c.recalledWell, 1);
        expect(c.weakAyahs, [const AyahPosition(1, 2)]);

        c.startWeak();
        async.flushMicrotasks();
        expect(c.phase, SubacPhase.reciterPlaying);
        expect(
          c.currentAyah,
          const AyahPosition(1, 1),
          reason: 'the ayah before the weak one',
        );
        expect(c.total, 2);
        engine.fireCompleted();
        async.flushMicrotasks();
        async.elapse(SubacController.cueLead);
        async.flushMicrotasks();
        expect(c.currentAyah, const AyahPosition(1, 2));
        expect(c.isListening, isTrue);

        c.stop();
        async.flushMicrotasks();
      });
    },
  );

  test('no mic: the turns are timed, as before', () {
    fakeAsync((async) {
      final ear = FakeEar()..permission = false;
      final c = build(ear);
      c.start(setup);
      async.flushMicrotasks();
      expect(c.aiActive, isFalse);
      engine.fireCompleted();
      async.flushMicrotasks();
      expect(c.phase, SubacPhase.userReading);
      expect(c.isListening, isFalse);
      expect(
        c.hiddenWordsOf(1, 2),
        isNull,
        reason: 'the whole ayah stays hidden',
      );
      expect(ear.turns, 0);

      c.stop();
      async.flushMicrotasks();
    });
  });

  test("no tap: the reader's turn beeps, then the mic opens by itself", () {
    fakeAsync((async) {
      final ear = FakeEar();
      final c = build(ear);
      c.start(setup);
      async.flushMicrotasks();
      engine.fireCompleted();
      async.flushMicrotasks();
      expect(c.phase, SubacPhase.userReading);
      expect(c.isStartingMic, isTrue, reason: 'the beep is playing');
      expect(c.isListening, isFalse);
      expect(ear.turns, 0, reason: 'the mic waits for the beep to end');

      async.elapse(SubacController.cueLead);
      async.flushMicrotasks();
      expect(c.isStartingMic, isFalse);
      expect(c.isListening, isTrue);
      expect(ear.turns, 1);
      c.stop();
      async.flushMicrotasks();
    });
  });

  test('a pause during the beep keeps the mic shut until Resume', () {
    fakeAsync((async) {
      final ear = FakeEar();
      final c = build(ear);
      c.start(setup);
      async.flushMicrotasks();
      engine.fireCompleted();
      async.flushMicrotasks();
      c.pause();
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 5));
      expect(ear.turns, 0, reason: 'paused means paused');
      expect(c.isStartingMic, isFalse);

      c.resume();
      async.flushMicrotasks();
      expect(c.isListening, isTrue);
      expect(ear.turns, 1);
      c.stop();
      async.flushMicrotasks();
    });
  });
}
