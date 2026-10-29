// The group Subac wire format: a state and every message survive
// encode → decode, ayah ranges travel as compact runs, and anything
// unreadable is dropped rather than thrown.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/hifz/domain/hifz_word.dart';
import 'package:quran_app/features/subac/domain/subac_recall.dart';
import 'package:quran_app/features/subac/group/group_subac_message.dart';
import 'package:quran_app/features/subac/group/group_subac_state.dart';

void main() {
  // The end of Al-Mulk into the start of Al-Qalam: two runs.
  final ayahs = [
    for (var a = 28; a <= 30; a++) AyahPosition(67, a),
    for (var a = 1; a <= 4; a++) AyahPosition(68, a),
  ];
  final state = GroupSubacState(
    version: 7,
    hostId: 'a',
    members: const [GroupMember('a', 'Axmed'), GroupMember('c', 'Cali')],
    ayahs: ayahs,
    phase: GroupSubacPhase.reciting,
    index: 3,
    turnOf: 'c',
    revealedThrough: 2,
    grades: const {0: SubacRecallGrade.good, 2: SubacRecallGrade.fixed},
    capacity: 4,
  );

  void expectSameState(GroupSubacState a, GroupSubacState b) {
    expect(a.version, b.version);
    expect(a.hostId, b.hostId);
    expect(a.members, b.members);
    expect(a.ayahs, b.ayahs);
    expect(a.phase, b.phase);
    expect(a.index, b.index);
    expect(a.turnOf, b.turnOf);
    expect(a.revealedThrough, b.revealedThrough);
    expect(a.grades, b.grades);
    expect(a.capacity, b.capacity);
  }

  test('a state survives the round trip', () {
    final back = GroupSubacMessage.decode(StateMessage(state).encode());
    expectSameState((back! as StateMessage).state, state);
  });

  test('ayahs travel as [surah, first, last] runs', () {
    expect(state.toJson()['runs'], [
      [67, 28, 30],
      [68, 1, 4],
    ]);
  });

  test('a whole Juz 30 state stays small', () {
    final juz30 = [
      for (var a = 1; a <= 40; a++) AyahPosition(78, a),
      for (var s = 79; s <= 114; s++)
        for (var a = 1; a <= 10; a++) AyahPosition(s, a),
    ];
    final big = GroupSubacState.lobby(const GroupMember('a', 'Axmed'), juz30);
    expect(StateMessage(big).encode().length, lessThan(2000));
  });

  test('a lobby state, with no turn, survives too', () {
    final lobby = GroupSubacState.lobby(const GroupMember('a', 'Axmed'), ayahs);
    final back = GroupSubacMessage.decode(StateMessage(lobby).encode());
    expectSameState((back! as StateMessage).state, lobby);
  });

  test('words survive the round trip', () {
    const words = [
      GroupWordMark(1, shown: true, status: HifzWordStatus.correct),
      GroupWordMark(2, shown: false, status: HifzWordStatus.unclear),
      GroupWordMark(3, shown: false),
    ];
    final back =
        GroupSubacMessage.decode(const WordsMessage(3, words).encode())!
            as WordsMessage;
    expect(back.index, 3);
    expect(back.words, words);
  });

  test('turn done survives the round trip, with or without a grade', () {
    final graded =
        GroupSubacMessage.decode(
              const TurnDoneMessage(3, SubacRecallGrade.hinted).encode(),
            )!
            as TurnDoneMessage;
    expect(graded.index, 3);
    expect(graded.grade, SubacRecallGrade.hinted);

    final timed =
        GroupSubacMessage.decode(const TurnDoneMessage(4, null).encode())!
            as TurnDoneMessage;
    expect(timed.grade, isNull);
  });

  test('an unknown kind or garbage decodes to null', () {
    expect(
      GroupSubacMessage.decode(utf8.encode('{"t":"fromTheFuture"}')),
      isNull,
    );
    expect(GroupSubacMessage.decode(utf8.encode('not json')), isNull);
    expect(GroupSubacMessage.decode(utf8.encode('{"t":"words"}')), isNull);
  });
}
