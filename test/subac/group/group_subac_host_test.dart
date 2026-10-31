// The group Subac referee: turns go round the members one ayah each, stale
// reports are ignored, leavers pass their ayah on, and a dropped host is
// replaced by the next member in the rotation.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/subac/domain/subac_recall.dart';
import 'package:quran_app/features/subac/group/group_subac_host.dart';
import 'package:quran_app/features/subac/group/group_subac_state.dart';

const _axmed = GroupMember('a', 'Axmed');
const _cali = GroupMember('c', 'Cali');
const _faadumo = GroupMember('f', 'Faadumo');

final _mulk = [for (var a = 1; a <= 5; a++) AyahPosition(67, a)];

GroupSubacHost _threeOf(List<AyahPosition> ayahs) {
  final host = GroupSubacHost.lobby(_axmed, ayahs);
  host.sync([_axmed, _cali, _faadumo]);
  return host;
}

void main() {
  test('starts with the first member on the first ayah', () {
    final host = _threeOf(_mulk);
    final s = host.start()!;
    expect(s.phase, GroupSubacPhase.reciting);
    expect(s.index, 0);
    expect(s.turnOf, 'a');
    expect(s.revealedThrough, -1);
    expect(host.start(), isNull, reason: 'already started');
  });

  test('turns go round one ayah each, then the session completes', () {
    final host = _threeOf(_mulk)..start();
    final order = <String?>[host.state.turnOf];
    for (var i = 0; i < _mulk.length - 1; i++) {
      host.turnDone(host.state.turnOf!, i, SubacRecallGrade.good);
      order.add(host.state.turnOf);
      expect(host.state.revealedThrough, i);
    }
    expect(order, ['a', 'c', 'f', 'a', 'c']);

    final done = host.turnDone('c', 4, SubacRecallGrade.hinted)!;
    expect(done.phase, GroupSubacPhase.completed);
    expect(done.turnOf, isNull);
    expect(done.revealedThrough, 4);
    expect(done.grades[4], SubacRecallGrade.hinted);
    expect(done.grades.length, 5);
  });

  test('every change bumps the version', () {
    final host = GroupSubacHost.lobby(_axmed, _mulk);
    final v1 = host.state.version;
    host.sync([_axmed, _cali]);
    host.start();
    host.turnDone('a', 0, null);
    expect(host.state.version, v1 + 3);
  });

  test('ignores a report from the wrong member or for the wrong ayah', () {
    final host = _threeOf(_mulk)..start();
    expect(host.turnDone('c', 0, SubacRecallGrade.good), isNull);
    expect(host.turnDone('a', 1, SubacRecallGrade.good), isNull);
    host.turnDone('a', 0, SubacRecallGrade.good);
    expect(
      host.turnDone('a', 0, SubacRecallGrade.good),
      isNull,
      reason: 'a duplicate must not skip Cali',
    );
    expect(host.state.turnOf, 'c');
  });

  test('a timed turn leaves no grade', () {
    final host = _threeOf(_mulk)..start();
    host.turnDone('a', 0, null);
    expect(host.state.grades, isEmpty);
    expect(host.state.revealedThrough, 0);
  });

  test('skip moves on without a grade', () {
    final host = _threeOf(_mulk)..start();
    final s = host.skip()!;
    expect(s.index, 1);
    expect(s.turnOf, 'c');
    expect(s.grades, isEmpty);
  });

  test('joiners go to the back of the rotation, mid-session too', () {
    final host = GroupSubacHost.lobby(_axmed, _mulk)..sync([_axmed, _cali]);
    host.start();
    host.sync([_axmed, _cali, _faadumo]);
    expect(host.state.members.map((m) => m.id), ['a', 'c', 'f']);
    host.turnDone('a', 0, null);
    host.turnDone('c', 1, null);
    expect(host.state.turnOf, 'f');
  });

  test('a member leaving on their turn passes the same ayah on', () {
    final host = _threeOf(_mulk)..start();
    host.turnDone('a', 0, null); // Cali's turn on ayah 1
    final s = host.sync([_axmed, _faadumo])!;
    expect(s.members.map((m) => m.id), ['a', 'f']);
    expect(s.index, 1, reason: 'the ayah is not skipped');
    expect(s.turnOf, 'f');
  });

  test('a member leaving off their turn just leaves the rotation', () {
    final host = _threeOf(_mulk)..start(); // Axmed's turn
    host.sync([_axmed, _cali]);
    host.turnDone('a', 0, null);
    host.turnDone('c', 1, null);
    expect(host.state.turnOf, 'a', reason: 'Faadumo is gone');
  });

  test('with one left the session is over for them too', () {
    final host = GroupSubacHost.lobby(_axmed, _mulk)..sync([_axmed, _cali]);
    host.start();
    final s = host.sync([_axmed])!;
    expect(s.phase, GroupSubacPhase.completed);
    expect(s.turnOf, isNull);
  });

  test('one left in the lobby just waits for others', () {
    final host = GroupSubacHost.lobby(_axmed, _mulk)..sync([_axmed, _cali]);
    expect(host.sync([_axmed])!.phase, GroupSubacPhase.lobby);
  });

  test('the host stops it for everyone', () {
    final host = _threeOf(_mulk)..start();
    final s = host.end()!;
    expect(s.phase, GroupSubacPhase.completed);
    expect(s.turnOf, isNull);
    expect(host.end(), isNull, reason: 'already over');
  });

  test('sync with no change publishes nothing', () {
    final host = _threeOf(_mulk);
    expect(host.sync([_axmed, _cali, _faadumo]), isNull);
  });

  group('host handover', () {
    test('the successor is the next connected member after the host', () {
      final s = (_threeOf(_mulk)..start()).state;
      expect(GroupSubacHost.successorOf(s, {'c', 'f'}), 'c');
      expect(GroupSubacHost.successorOf(s, {'f'}), 'f');
      expect(GroupSubacHost.successorOf(s, {}), isNull);
    });

    test('the successor wraps round the rotation', () {
      final s = GroupSubacState.fromJson(
        (_threeOf(_mulk)..start()).state.toJson(),
      ).next(hostId: 'f', turnOf: 'a');
      expect(GroupSubacHost.successorOf(s, {'a', 'c'}), 'a');
    });

    test('taking over carries on, drops the old host, bumps the version', () {
      final old = _threeOf(_mulk)..start();
      old.turnDone('a', 0, SubacRecallGrade.good); // Cali's turn
      final last = old.state;

      final heir = GroupSubacHost.takeOver(
        last,
        selfId: 'c',
        connected: [_cali, _faadumo],
      );
      final s = heir.state;
      expect(s.hostId, 'c');
      expect(s.version, last.version + 1);
      expect(s.members.map((m) => m.id), ['c', 'f']);
      expect(s.index, 1);
      expect(s.turnOf, 'c');
      expect(s.grades[0], SubacRecallGrade.good);

      heir.turnDone('c', 1, null);
      expect(heir.state.turnOf, 'f');
    });

    test('a host who left on their turn hands the ayah on', () {
      final last = (_threeOf(_mulk)..start()).state; // Axmed's turn
      final s = GroupSubacHost.takeOver(
        last,
        selfId: 'c',
        connected: [_cali, _faadumo],
      ).state;
      expect(s.index, 0);
      expect(s.turnOf, 'c');
    });
  });
}
