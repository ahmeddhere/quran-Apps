// Subac's deterministic state machine: reciterPlaying → userReading → next.
// The reciter recites an ayah once, then the very next
// ayah is the user's to recall — no pause between. The user's ayah stays
// hidden through `userReading` (recited from memory) and is revealed as the
// turn ends. The recall window is that ayah's own recitation length (read via
// the fake engine's probeDurations), divided by playback speed. The next ayah
// follows at once.
//
// Driven through the same FakeAudioPlayerEngine plumbing
// audio_playback_service_test.dart uses, inside fakeAsync so a whole session
// can be stepped through phase by phase without waiting on real timers.
//
// The build() harness gives every clip a 4s length and every probe a 3s
// length, so a reciter turn measures 4s and a user recall window is 3s
// (before speed scaling).

import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:quran_app/features/audio/data/audio_playback_service.dart';
import 'package:quran_app/features/audio/data/audio_queue.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/audio/domain/audio_file_naming.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/audio/domain/playback_state.dart';
import 'package:quran_app/features/audio/domain/reciter.dart';
import 'package:quran_app/features/quran/domain/surah.dart';
import 'package:quran_app/features/subac/data/subac_controller.dart';
import 'package:quran_app/features/subac/domain/subac_phase.dart';
import 'package:quran_app/features/subac/domain/subac_setup.dart';

import 'support/fake_audio_player_engine.dart';
import 'support/fake_quran_metadata_repository.dart';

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

class _Harness {
  final SubacController controller;
  final FakeAudioPlayerEngine engine;
  final AudioPlaybackService service;
  final PlaybackStateRepository playbackState;
  final Directory dir;

  _Harness(
    this.controller,
    this.engine,
    this.service,
    this.playbackState,
    this.dir,
  );

  String path(int surah, int ayah) =>
      p.join(dir.path, AudioFileNaming.fileNameFor(surah, ayah, 'mp3'));
}

void main() {
  final metadata = FakeQuranMetadataRepository([_surah(1, 7), _surah(2, 5)]);

  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('subac_controller_test');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  void writeAyah(int surah, int ayah) {
    File(
      p.join(tempDir.path, AudioFileNaming.fileNameFor(surah, ayah, 'mp3')),
    ).writeAsBytesSync([1]);
  }

  /// Builds a controller whose every played clip reports [clipLength] and
  /// whose every probe reports [probeLength], so silence works out to
  /// half [clipLength] and user-reading to exactly [probeLength] (before
  /// speed scaling).
  _Harness build({
    Duration clipLength = const Duration(seconds: 4),
    Duration probeLength = const Duration(seconds: 3),
  }) {
    final queue = AudioQueue(
      _reciter,
      const AyahPosition(1, 1),
      const AyahPosition(2, 5),
      quranMetadata: metadata,
      audioDirectory: tempDir,
    );
    final engine = FakeAudioPlayerEngine()..durationsToReturn = [clipLength];
    for (var surah = 1; surah <= 2; surah++) {
      for (var ayah = 1; ayah <= 7; ayah++) {
        engine.probeDurations[p.join(
              tempDir.path,
              AudioFileNaming.fileNameFor(surah, ayah, 'mp3'),
            )] =
            probeLength;
      }
    }
    final service = AudioPlaybackService(queue: queue, engine: engine);
    final playbackState = PlaybackStateRepository(service);
    final controller = SubacController(
      playback: service,
      playbackState: playbackState,
      quranMetadata: metadata,
    );
    return _Harness(controller, engine, service, playbackState, tempDir);
  }

  test('reciter starts: ayah 1 shown and playing, ayah 2 hidden', () {
    fakeAsync((async) {
      for (var a = 1; a <= 4; a++) {
        writeAyah(1, a);
      }
      final h = build();
      h.controller.start(
        const SubacSetup(
          start: AyahPosition(1, 1),
          end: AyahPosition(1, 4),
          reciterStarts: true,
        ),
      );
      async.flushMicrotasks();

      expect(h.controller.phase, SubacPhase.reciterPlaying);
      expect(h.controller.currentAyah, const AyahPosition(1, 1));
      expect(h.controller.isRevealed(1, 1), isTrue);
      expect(h.controller.isRevealed(1, 2), isFalse);
      expect(h.controller.isInRange(1, 5), isFalse);
      expect(
        h.controller.isRevealed(1, 5),
        isTrue,
        reason: 'outside the range',
      );

      h.controller.stop();
      async.flushMicrotasks();
    });
  });

  test('full cycle: reciter → user recall → next reciter, timed', () {
    fakeAsync((async) {
      for (var a = 1; a <= 4; a++) {
        writeAyah(1, a);
      }
      final h = build();
      h.controller.start(
        const SubacSetup(
          start: AyahPosition(1, 1),
          end: AyahPosition(1, 4),
          reciterStarts: true,
        ),
      );
      async.flushMicrotasks();

      // Reciter ayah 1 finishes -> straight to the user's turn on ayah 2, no
      // pause between. The recall window is ayah 2's own length (3s probe).
      h.engine.fireCompleted();
      async.flushMicrotasks();
      expect(h.controller.phase, SubacPhase.userReading);
      expect(h.controller.currentAyah, const AyahPosition(1, 2));
      expect(
        h.controller.isRevealed(1, 2),
        isFalse,
        reason: 'hidden — recited from memory',
      );
      expect(h.controller.isRevealed(1, 3), isFalse);

      async.elapse(const Duration(milliseconds: 2999));
      expect(h.controller.phase, SubacPhase.userReading);
      async.elapse(const Duration(milliseconds: 2));
      async.flushMicrotasks();

      // Straight into the reciter's ayah 3 — and ayah 2, its turn
      // now over, has been revealed. The reciter never re-recites ayah 2.
      expect(h.controller.phase, SubacPhase.reciterPlaying);
      expect(h.controller.currentAyah, const AyahPosition(1, 3));
      expect(h.controller.isRevealed(1, 2), isTrue);
      expect(h.controller.isRevealed(1, 3), isTrue);

      h.controller.stop();
      async.flushMicrotasks();
    });
  });

  test('the recall window is the ayah\'s own length, divided by speed', () {
    fakeAsync((async) {
      for (var a = 1; a <= 3; a++) {
        writeAyah(1, a);
      }
      final h = build();
      h.playbackState.setSpeed(2);
      async.flushMicrotasks();

      h.controller.start(
        const SubacSetup(
          start: AyahPosition(1, 1),
          end: AyahPosition(1, 3),
          reciterStarts: true,
        ),
      );
      async.flushMicrotasks();
      h.engine.fireCompleted();
      async.flushMicrotasks();
      expect(h.controller.phase, SubacPhase.userReading);

      // Ayah 2's own length is 3s; at 2x speed the recall window is 1.5s.
      async.elapse(const Duration(milliseconds: 1499));
      expect(h.controller.phase, SubacPhase.userReading);
      async.elapse(const Duration(milliseconds: 2));
      async.flushMicrotasks();
      expect(h.controller.phase, SubacPhase.reciterPlaying);

      h.controller.stop();
      async.flushMicrotasks();
    });
  });

  test('a mid-recall speed change rescales what is left of the window', () {
    fakeAsync((async) {
      for (var a = 1; a <= 3; a++) {
        writeAyah(1, a);
      }
      final h = build();
      h.controller.start(
        const SubacSetup(
          start: AyahPosition(1, 1),
          end: AyahPosition(1, 3),
          reciterStarts: true,
        ),
      );
      async.flushMicrotasks();
      h.engine.fireCompleted();
      async.flushMicrotasks();
      expect(h.controller.phase, SubacPhase.userReading);

      // 1s into the 3s window, 2s left. Double the speed → 1s left.
      async.elapse(const Duration(seconds: 1));
      h.playbackState.setSpeed(2);
      async.flushMicrotasks();

      async.elapse(const Duration(milliseconds: 999));
      expect(h.controller.phase, SubacPhase.userReading);
      async.elapse(const Duration(milliseconds: 2));
      async.flushMicrotasks();
      expect(h.controller.phase, SubacPhase.reciterPlaying);

      h.controller.stop();
      async.flushMicrotasks();
    });
  });

  test('you start: first ayah is the user\'s, hidden for their turn', () {
    fakeAsync((async) {
      for (var a = 1; a <= 3; a++) {
        writeAyah(1, a);
      }
      final h = build();
      h.controller.start(
        const SubacSetup(
          start: AyahPosition(1, 1),
          end: AyahPosition(1, 3),
          reciterStarts: false,
        ),
      );
      async.flushMicrotasks();

      expect(h.controller.phase, SubacPhase.userReading);
      expect(
        h.controller.isRevealed(1, 1),
        isFalse,
        reason: 'the user recites it from memory',
      );
      expect(h.controller.isRevealed(1, 2), isFalse);

      // Ayah 1's own length is 3s.
      async.elapse(const Duration(milliseconds: 2999));
      expect(h.controller.phase, SubacPhase.userReading);
      async.elapse(const Duration(milliseconds: 2));
      async.flushMicrotasks();
      expect(h.controller.phase, SubacPhase.reciterPlaying);
      expect(
        h.controller.isRevealed(1, 1),
        isTrue,
        reason: 'revealed once their turn ended',
      );
      expect(h.controller.currentAyah, const AyahPosition(1, 2));

      h.controller.stop();
      async.flushMicrotasks();
    });
  });

  test('pause freezes the recall window; resume finishes it', () {
    fakeAsync((async) {
      for (var a = 1; a <= 3; a++) {
        writeAyah(1, a);
      }
      final h = build();
      h.controller.start(
        const SubacSetup(
          start: AyahPosition(1, 1),
          end: AyahPosition(1, 3),
          reciterStarts: true,
        ),
      );
      async.flushMicrotasks();
      h.engine.fireCompleted();
      async.flushMicrotasks();
      expect(h.controller.phase, SubacPhase.userReading);

      // 1s into the 3s recall window.
      async.elapse(const Duration(seconds: 1));
      h.controller.pause();
      async.flushMicrotasks();
      expect(h.controller.isPaused, isTrue);

      // Time passing while paused does nothing.
      async.elapse(const Duration(seconds: 10));
      async.flushMicrotasks();
      expect(h.controller.phase, SubacPhase.userReading);

      h.controller.resume();
      async.flushMicrotasks();
      expect(h.controller.isPaused, isFalse);

      // 2s of the 3s window was left when it paused.
      async.elapse(const Duration(milliseconds: 1999));
      expect(h.controller.phase, SubacPhase.userReading);
      async.elapse(const Duration(milliseconds: 2));
      async.flushMicrotasks();
      expect(h.controller.phase, SubacPhase.reciterPlaying);

      h.controller.stop();
      async.flushMicrotasks();
    });
  });

  test('last ayah completes the session (reciter last)', () {
    fakeAsync((async) {
      writeAyah(1, 1);
      writeAyah(1, 2);
      final h = build();
      h.controller.start(
        const SubacSetup(
          start: AyahPosition(1, 1),
          end: AyahPosition(1, 2),
          reciterStarts: false, // ayah 1 = user, ayah 2 = reciter (last)
        ),
      );
      async.flushMicrotasks();
      expect(h.controller.phase, SubacPhase.userReading);

      // Ayah 1's own length is 3s.
      async.elapse(const Duration(seconds: 3));
      async.flushMicrotasks();
      expect(h.controller.phase, SubacPhase.reciterPlaying);
      expect(h.controller.currentAyah, const AyahPosition(1, 2));

      h.engine.fireCompleted();
      async.flushMicrotasks();
      expect(h.controller.phase, SubacPhase.completed);
      expect(h.controller.isRevealed(1, 2), isTrue);

      h.controller.stop();
      async.flushMicrotasks();
    });
  });

  test('a stray second completion for a reciter ayah does not start the queue '
      'reciting the next verse', () {
    // just_audio fires `completed` more than once per clip. The first ends
    // the reciter's turn; a second must not fall through to the ordinary
    // queue and recite the ayah it is about to be the reader's turn to say.
    fakeAsync((async) {
      for (var a = 1; a <= 4; a++) {
        writeAyah(1, a);
      }
      final h = build();
      h.controller.start(
        const SubacSetup(
          start: AyahPosition(1, 1),
          end: AyahPosition(1, 4),
          reciterStarts: true,
        ),
      );
      async.flushMicrotasks();
      expect(h.engine.loadedPaths.length, 1);

      h.engine.fireCompleted();
      async.flushMicrotasks();
      expect(h.controller.phase, SubacPhase.userReading);
      expect(h.controller.currentAyah, const AyahPosition(1, 2));

      // The duplicate completion event.
      h.engine.fireCompleted();
      async.flushMicrotasks();

      expect(h.controller.phase, SubacPhase.userReading);
      expect(h.controller.currentAyah, const AyahPosition(1, 2));
      expect(
        h.engine.loadedPaths.length,
        1,
        reason: 'nothing new was loaded to play',
      );
      expect(h.service.state, PlaybackState.stopped);

      h.controller.stop();
      async.flushMicrotasks();
    });
  });

  test('a reciter ayah with no downloaded audio is skipped past', () {
    fakeAsync((async) {
      // Only the user ayahs (2, 4) are on disk; the reciter ayahs are not.
      writeAyah(1, 2);
      writeAyah(1, 4);
      final h = build();
      h.controller.start(
        const SubacSetup(
          start: AyahPosition(1, 1),
          end: AyahPosition(1, 4),
          reciterStarts: true,
        ),
      );
      async.flushMicrotasks();

      // Ayah 1 had no audio: straight to the user's turn on ayah 2.
      expect(h.controller.phase, SubacPhase.userReading);
      expect(h.controller.currentAyah, const AyahPosition(1, 2));

      // Ayah 2's own length (3s probe) is the recall window; then the reciter
      // takes ayah 3 (also missing) and passes straight through to ayah 4.
      async.elapse(const Duration(seconds: 3));
      async.flushMicrotasks();
      expect(h.controller.phase, SubacPhase.userReading);
      expect(h.controller.currentAyah, const AyahPosition(1, 4));

      h.controller.stop();
      async.flushMicrotasks();
    });
  });

  test('stop clears the session and every ayah shows again', () {
    fakeAsync((async) {
      for (var a = 1; a <= 3; a++) {
        writeAyah(1, a);
      }
      final h = build();
      h.controller.start(
        const SubacSetup(
          start: AyahPosition(1, 1),
          end: AyahPosition(1, 3),
          reciterStarts: true,
        ),
      );
      async.flushMicrotasks();
      expect(h.controller.isRevealed(1, 3), isFalse);

      h.controller.stop();
      async.flushMicrotasks();

      expect(h.controller.isActive, isFalse);
      expect(h.controller.phase, isNull);
      expect(h.controller.isRevealed(1, 3), isTrue);
      expect(h.controller.isInRange(1, 1), isFalse);
    });
  });

  group('after the user\'s turn', () {
    test('the next ayah starts the instant the user\'s turn ends', () {
      fakeAsync((async) {
        for (var a = 1; a <= 4; a++) {
          writeAyah(1, a);
        }
        final h = build();
        // reciterStarts over ayahs 1..4 → ayah 2 is the first user turn.
        h.controller.start(
          const SubacSetup(
            start: AyahPosition(1, 1),
            end: AyahPosition(1, 4),
            reciterStarts: true,
          ),
        );
        async.flushMicrotasks();
        h.engine.fireCompleted(); // reciter ayah 1 done → straight to recall
        async.flushMicrotasks();
        expect(h.controller.phase, SubacPhase.userReading);
        async.elapse(const Duration(seconds: 3)); // ayah 2's own length
        async.flushMicrotasks();

        // No pause to review — already reciting ayah 3, ayah 2 left revealed.
        expect(h.controller.phase, SubacPhase.reciterPlaying);
        expect(h.controller.currentAyah, const AyahPosition(1, 3));
        expect(h.controller.isRevealed(1, 2), isTrue);

        h.controller.stop();
        async.flushMicrotasks();
      });
    });

    test('the range\'s last ayah goes straight to completed', () {
      fakeAsync((async) {
        writeAyah(1, 1);
        writeAyah(1, 2);
        final h = build();
        // ayah 1 = reciter, ayah 2 = user and last.
        h.controller.start(
          const SubacSetup(
            start: AyahPosition(1, 1),
            end: AyahPosition(1, 2),
            reciterStarts: true,
          ),
        );
        async.flushMicrotasks();
        h.engine.fireCompleted();
        async.flushMicrotasks();
        expect(h.controller.phase, SubacPhase.userReading);

        async.elapse(const Duration(seconds: 3));
        async.flushMicrotasks();

        expect(h.controller.phase, SubacPhase.completed);
        expect(h.controller.isRevealed(1, 2), isTrue);

        h.controller.stop();
        async.flushMicrotasks();
      });
    });
  });
}
