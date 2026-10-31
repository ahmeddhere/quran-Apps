// The ear in a group Subac: on a phone's own turn it listens with solo
// Subac's tries, every other phone sees the words as they come right, and
// the mic stays open — through any pause — until every word has come right
// or the reciter taps ✓, which ends the turn with its grade. Without the
// ear, the turn ends by hand.
//
// Two phones over the in-memory room, each with a scripted ear
// (hifz_fakes.dart): the reciter "speaks" one second into a try.
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/hifz/domain/hifz_lesson.dart';
import 'package:quran_app/features/hifz/domain/hifz_word.dart';
import 'package:quran_app/features/subac/data/subac_controller.dart';
import 'package:quran_app/features/subac/domain/subac_recall.dart';
import 'package:quran_app/features/subac/group/group_subac_controller.dart';
import 'package:quran_app/features/subac/group/group_subac_reciter.dart';

import '../../hifz/hifz_fakes.dart';
import 'group_subac_hub.dart';

const _ayahs = [AyahPosition(1, 1), AyahPosition(1, 2)];

void main() {
  late GroupSubacController axmed, cali;
  late GroupSubacReciter axmedEar, caliEar;

  void setUpPhones(FakeAsync async, FakeEar a, FakeEar c) {
    final hub = GroupSubacHub();
    axmed = GroupSubacController.host(
      hub.connect('a', 'Axmed'),
      name: 'Axmed',
      ayahs: _ayahs,
    );
    cali = GroupSubacController.join(hub.connect('c', 'Cali'));
    axmedEar = GroupSubacReciter(session: axmed, ear: a, words: FakeSource());
    caliEar = GroupSubacReciter(session: cali, ear: c, words: FakeSource());
    async.flushMicrotasks();
  }

  void tearDownPhones(FakeAsync async) {
    axmedEar.dispose();
    caliEar.dispose();
    axmed.dispose();
    cali.dispose();
    async.flushMicrotasks();
  }

  test('all right: the turn ends by itself, the other phone sees words and '
      'grade, and the next member is up', () {
    fakeAsync((async) {
      setUpPhones(async, FakeEar(script: [Try.good]), FakeEar());
      axmed.start();
      async.flushMicrotasks();

      expect(axmed.isMyTurn, isTrue);
      expect(axmedEar.isListening, isTrue);
      expect(caliEar.isListening, isFalse);
      expect(cali.hiddenWordsOf(1, 1), {1, 2, 3});

      async.elapse(const Duration(seconds: 1));
      expect(cali.hiddenWordsOf(1, 1), isEmpty);
      expect(cali.marks[(1, 1, 1)], HifzWordStatus.correct);

      async.elapse(SubacController.endGrace);
      async.flushMicrotasks();
      expect(cali.recallGrades[(1, 1)], SubacRecallGrade.good);
      expect(cali.grades[(1, 1)], HifzAyahGrade.good);
      expect(cali.isRevealed(1, 1), isTrue);
      expect(cali.isMyTurn, isTrue);
      expect(caliEar.isListening, isTrue);

      tearDownPhones(async);
    });
  });

  test('words left to fix keep the mic open through any pause until ✓; '
      'fixed on the next try is yellow', () {
    fakeAsync((async) {
      setUpPhones(async, FakeEar(script: [Try.bad, Try.good]), FakeEar());
      axmed.start();
      async.flushMicrotasks();

      async.elapse(const Duration(seconds: 1));
      // Only the first word came; the rest hide, and the mic waits.
      expect(cali.hiddenWordsOf(1, 1), {2, 3});
      async.elapse(const Duration(minutes: 1));
      expect(axmedEar.isListening, isTrue);
      expect(axmed.isMyTurn, isTrue);

      unawaited(axmedEar.finishTry());
      async.flushMicrotasks();
      expect(axmedEar.recallTry, 2);
      expect(axmed.isMyTurn, isTrue);

      // The mic opens again after a beat; all right, the try ends itself.
      async.elapse(
        SubacController.betweenTries +
            const Duration(seconds: 1) +
            SubacController.endGrace,
      );
      async.flushMicrotasks();
      expect(cali.recallGrades[(1, 1)], SubacRecallGrade.fixed);
      expect(cali.isMyTurn, isTrue);

      tearDownPhones(async);
    });
  });

  test('no mic: the turn waits for the reciter to end it by hand', () {
    fakeAsync((async) {
      setUpPhones(async, FakeEar()..permission = false, FakeEar());
      axmed.start();
      async.flushMicrotasks();

      expect(axmedEar.manual, isTrue);
      async.elapse(const Duration(minutes: 1));
      expect(axmed.isMyTurn, isTrue);

      axmedEar.finishByHand();
      async.flushMicrotasks();
      expect(cali.isMyTurn, isTrue);
      expect(cali.recallGrades, isEmpty);

      tearDownPhones(async);
    });
  });
}
