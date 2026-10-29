// Several phones in one group Subac, over an in-memory room: all screens
// agree on whose turn it is, words appear on every phone as they are said,
// and the session survives its host dropping.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/hifz/domain/hifz_word.dart';
import 'package:quran_app/features/subac/domain/subac_recall.dart';
import 'package:quran_app/features/subac/group/group_subac_controller.dart';
import 'package:quran_app/features/subac/group/group_subac_message.dart';
import 'package:quran_app/features/subac/group/group_subac_state.dart';

import 'group_subac_hub.dart';

final _mulk = [for (var a = 1; a <= 5; a++) AyahPosition(67, a)];

void main() {
  late GroupSubacHub hub;
  late GroupSubacController axmed, cali, faadumo;

  setUp(() async {
    hub = GroupSubacHub();
    axmed = GroupSubacController.host(
      hub.connect('a', 'Axmed'),
      name: 'Axmed',
      ayahs: _mulk,
    );
    cali = GroupSubacController.join(hub.connect('c', 'Cali'));
    faadumo = GroupSubacController.join(hub.connect('f', 'Faadumo'));
    await pumpEventQueue();
  });

  tearDown(() {
    for (final c in [axmed, cali, faadumo]) {
      c.dispose();
    }
  });

  List<GroupSubacController> all() => [axmed, cali, faadumo];

  test('joiners land in the lobby with everyone listed', () {
    for (final c in all()) {
      expect(c.phase, GroupSubacPhase.lobby);
      expect(c.state!.members.map((m) => m.id), ['a', 'c', 'f']);
      expect(c.isRevealed(67, 1), isTrue, reason: 'the lobby reads normally');
    }
    expect(axmed.isHost, isTrue);
    expect(cali.isHost, isFalse);
  });

  test('every phone agrees on whose turn it is', () async {
    axmed.start();
    await pumpEventQueue();
    for (final c in all()) {
      expect(c.turnMember?.name, 'Axmed');
      expect(c.currentAyah, const AyahPosition(67, 1));
      expect(c.isRevealed(67, 1), isFalse);
    }
    expect(axmed.isMyTurn, isTrue);
    expect(cali.isMyTurn, isFalse);

    axmed.finishMyTurn(SubacRecallGrade.good);
    await pumpEventQueue();
    for (final c in all()) {
      expect(c.turnMember?.name, 'Cali');
      expect(c.isRevealed(67, 1), isTrue);
      expect(c.isRevealed(67, 2), isFalse);
      expect(c.recallGrades[(67, 1)], SubacRecallGrade.good);
    }
  });

  test(
    "a member's finished turn reaches the host and moves everyone on",
    () async {
      axmed.start();
      await pumpEventQueue();
      axmed.finishMyTurn(null);
      await pumpEventQueue();
      cali.finishMyTurn(SubacRecallGrade.fixed);
      await pumpEventQueue();
      for (final c in all()) {
        expect(c.turnMember?.name, 'Faadumo');
        expect(c.recallGrades[(67, 2)], SubacRecallGrade.fixed);
      }
    },
  );

  test('only the member whose turn it is can finish it', () async {
    axmed.start();
    await pumpEventQueue();
    cali.finishMyTurn(SubacRecallGrade.good);
    await pumpEventQueue();
    expect(axmed.turnMember?.name, 'Axmed');
  });

  test('words appear on every phone as the reciter says them', () async {
    axmed.start();
    await pumpEventQueue();
    axmed.publishWords(const [
      GroupWordMark(1, shown: true, status: HifzWordStatus.correct),
      GroupWordMark(2, shown: false, status: HifzWordStatus.wrong),
      GroupWordMark(3, shown: false),
    ]);
    await pumpEventQueue();
    for (final c in all()) {
      expect(c.hiddenWordsOf(67, 1), {2, 3});
      expect(c.marks, {
        (67, 1, 1): HifzWordStatus.correct,
        (67, 1, 2): HifzWordStatus.wrong,
      });
      expect(c.hiddenWordsOf(67, 2), isNull);
    }

    axmed.finishMyTurn(SubacRecallGrade.fixed);
    await pumpEventQueue();
    for (final c in all()) {
      expect(c.marks, isEmpty, reason: 'a new turn starts clean');
      expect(c.hiddenWordsOf(67, 1), isNull);
    }
  });

  test('words from someone whose turn it is not are ignored', () async {
    axmed.start();
    await pumpEventQueue();
    cali.publishWords(const [GroupWordMark(1, shown: true)]);
    await pumpEventQueue();
    expect(faadumo.marks, isEmpty);
    expect(faadumo.hiddenWordsOf(67, 1), isNull);
  });

  test('the session completes and every ayah reads again', () async {
    axmed.start();
    await pumpEventQueue();
    for (var i = 0; i < _mulk.length; i++) {
      final reciter = all().firstWhere((c) => c.isMyTurn);
      reciter.finishMyTurn(SubacRecallGrade.good);
      await pumpEventQueue();
    }
    for (final c in all()) {
      expect(c.phase, GroupSubacPhase.completed);
      expect(c.isActive, isFalse);
      for (final a in _mulk) {
        expect(c.isRevealed(a.surah, a.ayah), isTrue);
      }
      expect(c.recallGrades.length, _mulk.length);
    }
  });

  test('a member who drops on their turn passes the ayah on', () async {
    axmed.start();
    await pumpEventQueue();
    axmed.finishMyTurn(null); // Cali's turn on ayah 2
    await pumpEventQueue();
    hub.drop('c');
    await pumpEventQueue();
    for (final c in [axmed, faadumo]) {
      expect(c.turnMember?.name, 'Faadumo');
      expect(c.currentAyah, const AyahPosition(67, 2));
    }
  });

  test('a latecomer joins the rotation and gets the state', () async {
    axmed.start();
    await pumpEventQueue();
    final xasan = GroupSubacController.join(hub.connect('x', 'Xasan'));
    addTearDown(xasan.dispose);
    await pumpEventQueue();
    expect(xasan.isActive, isTrue);
    expect(xasan.turnMember?.name, 'Axmed');
    expect(xasan.state!.members.last.name, 'Xasan');
  });

  group('host drops', () {
    test('the next member takes over and the session carries on', () async {
      axmed.start();
      await pumpEventQueue();
      axmed.finishMyTurn(SubacRecallGrade.good); // Cali's turn
      await pumpEventQueue();

      hub.drop('a');
      await pumpEventQueue();
      expect(cali.isHost, isTrue);
      expect(faadumo.isHost, isFalse);
      for (final c in [cali, faadumo]) {
        expect(c.state!.hostId, 'c');
        expect(c.state!.members.map((m) => m.id), ['c', 'f']);
        expect(c.turnMember?.name, 'Cali');
        expect(c.recallGrades[(67, 1)], SubacRecallGrade.good);
      }

      cali.finishMyTurn(null);
      await pumpEventQueue();
      expect(faadumo.turnMember?.name, 'Faadumo');
      faadumo.finishMyTurn(null);
      await pumpEventQueue();
      expect(cali.turnMember?.name, 'Cali', reason: 'Axmed is out');
    });

    test('a host dropping in the lobby hands the lobby on', () async {
      hub.drop('a');
      await pumpEventQueue();
      expect(cali.isHost, isTrue);
      expect(faadumo.state!.hostId, 'c');
      cali.start();
      await pumpEventQueue();
      expect(faadumo.turnMember?.name, 'Cali');
    });

    test('the old host comes back as an ordinary member', () async {
      axmed.start();
      await pumpEventQueue();
      hub.drop('a');
      await pumpEventQueue();
      final back = GroupSubacController.join(hub.connect('a', 'Axmed'));
      addTearDown(back.dispose);
      await pumpEventQueue();
      expect(back.isHost, isFalse);
      expect(back.state!.hostId, 'c');
      expect(back.state!.members.map((m) => m.id), ['c', 'f', 'a']);
    });

    test(
      'of two hosts, the higher version wins and the other steps down',
      () async {
        axmed.start();
        await pumpEventQueue();
        // A phone that came up as host of a fresh lobby — as after a split —
        // meets Axmed's session, which is further along.
        final split = GroupSubacController.host(
          hub.connect('z', 'Zamzam'),
          name: 'Zamzam',
          ayahs: _mulk,
        );
        addTearDown(split.dispose);
        await pumpEventQueue();
        // Zamzam's lobby (low version) must not override Axmed's session.
        expect(split.isHost, isFalse, reason: 'Axmed is ahead');
        expect(split.state!.hostId, 'a');
        expect(cali.state!.hostId, 'a');
      },
    );
  });
}
