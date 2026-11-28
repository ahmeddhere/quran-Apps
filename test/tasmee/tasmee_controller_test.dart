// The Tasmee' (recite-from-memory) session flow, with a fake ear (mic +
// speech model) on a fake clock: hands-free — the mic opens once and stays
// open from ayah to ayah — words appear only in order, a word not right
// holds back the rest until it is said again, the second miss on a word
// gives it as a hint, an ayah with three mistakes is recited again, and what
// the Mushaf page hides.
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/hifz/data/hifz_controller.dart';
import 'package:quran_app/features/hifz/domain/hifz_word.dart';
import 'package:quran_app/features/subac/domain/subac_recall.dart';
import 'package:quran_app/features/tasmee/data/tasmee_controller.dart';

import '../hifz/hifz_fakes.dart';

void main() {
  late FakeEar ear;
  late TasmeeController tasmee;

  void setUpSession({List<Try> script = const [], Try fallback = Try.good}) {
    ear = FakeEar(script: script, fallback: fallback);
    tasmee = TasmeeController(ear: ear, source: FakeSource());
  }

  const a1 = AyahPosition(1, 1);
  const a2 = AyahPosition(1, 2);

  /// The fake reader speaks a second in; a pause then counts them stuck.
  const untilSilence = Duration(milliseconds: 4400);

  /// Three mistakes in one ayah: a word missed, then given as a hint after
  /// a second miss, then the next word missed — then said right.
  const threeMistakes = [Try.bad, Try.firstWrong, Try.bad, Try.good];

  test('the mic opens by itself and goes on from ayah to ayah', () {
    fakeAsync((async) {
      setUpSession();
      tasmee.start(a1, a2);
      async.flushMicrotasks();
      expect(tasmee.phase, TasmeePhase.listening, reason: 'no tap to start');
      expect(ear.turns, 1);
      expect(tasmee.current!.isShown(0), isFalse, reason: 'hidden at first');

      async.elapse(const Duration(seconds: 1));
      expect(tasmee.current!.isShown(2), isTrue, reason: 'said right: shown');
      async.elapse(TasmeeController.endGrace);
      expect(tasmee.current!.ayah, a2, reason: 'on to the next, no tap');
      expect(tasmee.phase, TasmeePhase.listening);
      expect(tasmee.isRevealed(1, 1), isTrue);
      expect(tasmee.ownsMic, isTrue, reason: 'the mic never closed');
      expect(ear.rematches, 1);

      async.elapse(const Duration(seconds: 2));
      async.flushMicrotasks();
      expect(tasmee.phase, TasmeePhase.done);
      expect(tasmee.tally, (good: 2, fixed: 0, hinted: 0));
      expect(tasmee.mistakes, 0);
      expect(ear.turns, 1, reason: 'one mic opening for the whole session');
      expect(tasmee.ownsMic, isFalse, reason: 'closed at the end');
    });
  });

  test('a word not remembered is marked; the mic stays open for it', () {
    fakeAsync((async) {
      setUpSession(script: [Try.bad, Try.good]);
      tasmee.start(a1, a1);
      async.flushMicrotasks();
      async.elapse(untilSilence);
      final ayah = tasmee.current!;
      expect(tasmee.phase, TasmeePhase.listening, reason: 'mic still open');
      expect(ear.turns, 1, reason: 'never closed and reopened');
      expect(ear.rematches, 1, reason: 'matching starts over from the word');
      expect(tasmee.mistakes, 1, reason: 'the phone vibrates on this');
      expect(ayah.isShown(0), isTrue);
      expect(ayah.isShown(1), isFalse);
      expect(ayah.markOf(1), HifzWordStatus.wrong, reason: 'its cover is red');
      expect(ayah.isShown(2), isFalse);

      async.elapse(const Duration(seconds: 2));
      async.flushMicrotasks();
      expect(tasmee.phase, TasmeePhase.done);
      expect(ayah.grade, SubacRecallGrade.fixed);
      expect(ear.turns, 1);
    });
  });

  test('past a wrong word nothing shows, even words heard right', () {
    fakeAsync((async) {
      setUpSession(script: [Try.skipSecond, Try.silent]);
      tasmee.start(a1, a1);
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 1));
      async.flushMicrotasks();
      final ayah = tasmee.current!;
      expect(tasmee.mistakes, 1, reason: 'at once, no waiting for a pause');
      expect(tasmee.phase, TasmeePhase.listening);
      expect(ear.rematches, 1);
      expect(ayah.isShown(0), isTrue);
      expect(ayah.isShown(1), isFalse);
      expect(ayah.isShown(2), isFalse, reason: 'heard right, but after it');
      expect(ayah.markOf(1), HifzWordStatus.wrong);
      expect(ayah.markOf(2), isNull);
    });
  });

  test('the second miss on the same word gives it as a hint', () {
    fakeAsync((async) {
      setUpSession(script: [Try.firstWrong, Try.firstWrong, Try.good]);
      tasmee.start(a1, a1);
      async.flushMicrotasks();
      async.elapse(untilSilence);
      final ayah = tasmee.current!;
      expect(ayah.isShown(0), isFalse);
      expect(ayah.misses, {0: 1});

      // Thinking it over (silent) is not a second miss — not before the
      // long wait.
      async.elapse(const Duration(seconds: 5));
      expect(tasmee.mistakes, 1);
      // Says it wrong again; after the pause that follows, it is given.
      async.elapse(const Duration(seconds: 6));
      expect(tasmee.mistakes, 2);
      expect(ayah.hinted, {0});
      expect(ayah.isShown(0), isTrue, reason: 'the hint shows the word');
      expect(ayah.markOf(0), HifzWordStatus.wrong);
      expect(ayah.cursor, greaterThanOrEqualTo(1), reason: 'goes on after it');

      async.elapse(const Duration(seconds: 2));
      async.flushMicrotasks();
      expect(tasmee.phase, TasmeePhase.done);
      expect(ayah.grade, SubacRecallGrade.hinted);
      expect(ear.turns, 1, reason: 'one mic opening for the whole ayah');
      expect(tasmee.weakAyahs, [a1]);
    });
  });

  test('silence before the reader begins costs nothing; the mic waits', () {
    fakeAsync((async) {
      setUpSession(script: [Try.silent]);
      tasmee.start(a1, a1);
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 30));
      expect(tasmee.phase, TasmeePhase.listening, reason: 'still listening');
      expect(tasmee.ownsMic, isTrue);
      expect(tasmee.current!.misses, isEmpty);
      expect(tasmee.mistakes, 0);
    });
  });

  test('a pause at the start of the next ayah is not a mistake', () {
    fakeAsync((async) {
      setUpSession(script: [Try.good, Try.silent]);
      tasmee.start(a1, a2);
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 2));
      expect(tasmee.current!.ayah, a2);
      async.elapse(const Duration(seconds: 20));
      expect(tasmee.mistakes, 0, reason: "the last ayah's voice is not this");
      expect(tasmee.phase, TasmeePhase.listening);
    });
  });

  test('three mistakes in an ayah: shown in full, then recited again', () {
    fakeAsync((async) {
      setUpSession(script: threeMistakes);
      tasmee.start(a1, a1);
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 20));
      expect(tasmee.mistakes, 3);
      expect(tasmee.phase, TasmeePhase.ayahDone, reason: 'a look before');
      expect(tasmee.isRevealed(1, 1), isTrue, reason: 'shown in full');
      expect(tasmee.ownsMic, isTrue, reason: 'the mic stays open');

      async.elapse(TasmeeController.reviewPause);
      expect(tasmee.phase, TasmeePhase.listening, reason: 'again, by itself');
      expect(tasmee.current!.attempt, 2);
      expect(tasmee.isRevealed(1, 1), isFalse, reason: 'covered again');

      async.elapse(const Duration(seconds: 2));
      async.flushMicrotasks();
      expect(tasmee.phase, TasmeePhase.done);
      expect(tasmee.current!.grade, SubacRecallGrade.fixed);
      expect(tasmee.weakAyahs, [a1], reason: 'it needed a repeat');
      expect(ear.turns, 1);
    });
  });

  test('fewer than three mistakes: straight on to the next ayah', () {
    fakeAsync((async) {
      setUpSession(script: [Try.bad, Try.good]);
      tasmee.start(a1, a2);
      async.flushMicrotasks();
      async.elapse(untilSilence + const Duration(seconds: 2));
      expect(tasmee.current!.ayah, a2);
      expect(tasmee.phase, TasmeePhase.listening);
    });
  });

  test('the repeat can be skipped', () {
    fakeAsync((async) {
      setUpSession(script: threeMistakes);
      tasmee.start(a1, a2);
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 20));
      expect(tasmee.phase, TasmeePhase.ayahDone);
      tasmee.next();
      expect(tasmee.current!.ayah, a2);
      expect(tasmee.phase, TasmeePhase.listening);
      async.elapse(TasmeeController.reviewPause);
      expect(tasmee.current!.ayah, a2, reason: 'the repeat is called off');
    });
  });

  test('Done ends the try at once; the mic stays open', () {
    fakeAsync((async) {
      setUpSession(script: [Try.bad, Try.good]);
      tasmee.start(a1, a1);
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 1));
      tasmee.finishTry();
      async.elapse(TasmeeController.endGrace);
      expect(tasmee.phase, TasmeePhase.listening);
      expect(tasmee.mistakes, 1);
      expect(tasmee.current!.cursor, 1);
      expect(ear.rematches, 1, reason: 'goes on from the word, mic open');

      async.elapse(const Duration(seconds: 2));
      async.flushMicrotasks();
      expect(tasmee.phase, TasmeePhase.done);
      expect(tasmee.current!.grade, SubacRecallGrade.fixed);
    });
  });

  test('repeat weak ayahs takes only those not right first time', () {
    fakeAsync((async) {
      setUpSession(script: [Try.good, Try.bad, Try.good]);
      tasmee.start(a1, a2);
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 2));
      async.elapse(untilSilence + const Duration(seconds: 2));
      async.flushMicrotasks();
      expect(tasmee.phase, TasmeePhase.done);
      expect(tasmee.weakAyahs, [a2]);

      tasmee.startWeak();
      async.flushMicrotasks();
      expect(tasmee.recalls.map((r) => r.ayah), [a2]);
      expect(tasmee.phase, TasmeePhase.listening);
    });
  });

  test('the page: ayahs ahead hidden, the current one word by word', () {
    fakeAsync((async) {
      setUpSession(script: [Try.bad, Try.silent]);
      tasmee.start(a1, a2);
      async.flushMicrotasks();
      expect(tasmee.isInRange(1, 3), isFalse);
      expect(tasmee.isRevealed(1, 3), isTrue, reason: 'outside the range');
      expect(tasmee.isRevealed(1, 1), isFalse);
      expect(tasmee.hiddenWordsOf(1, 1), {1, 2, 3});
      expect(tasmee.hiddenWordsOf(1, 2), isNull, reason: 'wholly covered');

      async.elapse(untilSilence);
      expect(tasmee.hiddenWordsOf(1, 1), {2, 3});
      expect(tasmee.marks[(1, 1, 1)], HifzWordStatus.correct);
      expect(tasmee.marks[(1, 1, 2)], HifzWordStatus.wrong);

      tasmee.stop();
      async.flushMicrotasks();
      expect(tasmee.isActive, isFalse);
      expect(tasmee.ownsMic, isFalse);
      expect(tasmee.isRevealed(1, 2), isTrue);
      expect(tasmee.marks, isEmpty);
    });
  });

  test('no microphone: the session stops with that error', () {
    fakeAsync((async) {
      setUpSession();
      ear.permission = false;
      tasmee.start(a1, a1);
      async.flushMicrotasks();
      expect(tasmee.phase, TasmeePhase.error);
      expect(tasmee.error, HifzError.micDenied);
    });
  });

  test('after a mistake the words done can be said again, at no cost', () {
    fakeAsync((async) {
      setUpSession(script: [Try.bad, Try.good]);
      tasmee.start(a1, a1);
      async.flushMicrotasks();
      async.elapse(untilSilence);
      final ayah = tasmee.current!;
      expect(ayah.cursor, 1);
      // The mic now listens over the whole ayah, the done word optional: the
      // reader may start it over or go on from the word.
      final words = ayah.listenWords;
      expect(words.length, 3);
      expect(words[0].optional, isTrue, reason: 'said already: free to repeat');
      expect(words[1].optional, isFalse);
      expect(ayah.misses, {1: 1}, reason: 'only the word missed is counted');
    });
  });

  test('silence after a mistake waits a long while before it counts', () {
    fakeAsync((async) {
      setUpSession(script: [Try.bad, Try.silent]);
      tasmee.start(a1, a1);
      async.flushMicrotasks();
      async.elapse(untilSilence);
      expect(tasmee.mistakes, 1);
      async.elapse(const Duration(seconds: 6));
      expect(tasmee.mistakes, 1, reason: 'still thinking');
      async.elapse(const Duration(seconds: 4));
      expect(tasmee.mistakes, 2, reason: 'a long silence: not remembered');
    });
  });
}
