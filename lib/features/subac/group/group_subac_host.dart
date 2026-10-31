import '../../audio/domain/ayah_position.dart';
import '../domain/subac_recall.dart';
import 'group_subac_state.dart';

/// The referee of a group Subac: decides whose turn it is and when the
/// session moves on. It runs on the host's phone only; everyone else just
/// shows the [GroupSubacState] it publishes.
///
/// Pure: no transport, no timers. Every change returns the new state (one
/// version on) for the caller to publish, or null when nothing changed —
/// a stale or out-of-turn report is simply ignored.
///
/// Turns go round [GroupSubacState.members] in order, one ayah each. A
/// member who leaves is dropped from the rotation; if it was their turn, the
/// same ayah passes to the next member so no ayah goes unrecited. Once
/// fewer than two are left, or the host stops it ([end]), the session is
/// over for everyone.
class GroupSubacHost {
  GroupSubacState _state;

  GroupSubacHost(this._state);

  /// A new session in the lobby, [host] its first member.
  GroupSubacHost.lobby(
    GroupMember host,
    List<AyahPosition> ayahs, {
    int capacity = GroupSubacState.maxCapacity,
  }) : _state = GroupSubacState.lobby(host, ayahs, capacity: capacity);

  /// [selfId] takes over from a host who dropped, carrying on from [last] —
  /// the state every phone already holds. Anyone in it who is no longer
  /// connected (the old host among them) leaves the rotation in the same
  /// step.
  factory GroupSubacHost.takeOver(
    GroupSubacState last, {
    required String selfId,
    required List<GroupMember> connected,
  }) {
    final host = GroupSubacHost(last);
    host._state = host.sync(connected, newHostId: selfId) ?? last;
    return host;
  }

  GroupSubacState get state => _state;

  /// Who takes over from [state]'s host if it drops: the next member after
  /// it in the rotation who is still [connectedIds], wrapping round. Every
  /// phone works this out from the same state, so they all agree without a
  /// word between them. Null when no one is left.
  static String? successorOf(GroupSubacState state, Set<String> connectedIds) {
    final members = state.members;
    final from = members.indexWhere((m) => m.id == state.hostId);
    for (var step = 1; step <= members.length; step++) {
      final m = members[(from + step) % members.length];
      if (m.id != state.hostId && connectedIds.contains(m.id)) return m.id;
    }
    return null;
  }

  /// Leaves the lobby: the first member takes the first ayah.
  GroupSubacState? start() {
    final s = _state;
    if (s.phase != GroupSubacPhase.lobby || s.ayahs.isEmpty) return null;
    return _state = s.next(
      phase: GroupSubacPhase.reciting,
      index: 0,
      turnOf: s.members.first.id,
      revealedThrough: -1,
      grades: const {},
    );
  }

  /// [from] reports ayah [index] done. Ignored unless it is their turn on
  /// that very ayah — a late or duplicate report must not skip anyone.
  GroupSubacState? turnDone(String from, int index, SubacRecallGrade? grade) {
    final s = _state;
    if (s.phase != GroupSubacPhase.reciting ||
        s.turnOf != from ||
        s.index != index) {
      return null;
    }
    return _advance(grade);
  }

  /// The host ends the current turn without waiting — a member gone quiet.
  /// The ayah is revealed and the next member takes the next one.
  GroupSubacState? skip() {
    if (_state.phase != GroupSubacPhase.reciting) return null;
    return _advance(null);
  }

  /// The host stops the session for everyone.
  GroupSubacState? end() {
    if (_state.phase == GroupSubacPhase.completed) return null;
    return _state = _finished(_state);
  }

  /// [s] over: no one's turn, and every ayah reached so far shows.
  static GroupSubacState _finished(
    GroupSubacState s, {
    String? hostId,
    List<GroupMember>? members,
  }) => s.next(
    hostId: hostId,
    members: members,
    phase: GroupSubacPhase.completed,
    turnOf: null,
  );

  GroupSubacState _advance(SubacRecallGrade? grade) {
    final s = _state;
    final grades = grade == null ? null : {...s.grades, s.index: grade};
    if (s.index >= s.ayahs.length - 1) {
      return _state = s.next(
        phase: GroupSubacPhase.completed,
        turnOf: null,
        revealedThrough: s.ayahs.length - 1,
        grades: grades,
      );
    }
    return _state = s.next(
      index: s.index + 1,
      turnOf: _after(s.members, s.turnOf!, {for (final m in s.members) m.id}),
      revealedThrough: s.index,
      grades: grades,
    );
  }

  /// Brings the rotation in line with who is [connected]: newcomers join at
  /// the back, the departed leave it. With [newHostId], also hands the host's
  /// role over in the same version.
  GroupSubacState? sync(List<GroupMember> connected, {String? newHostId}) {
    final s = _state;
    final connectedIds = {for (final m in connected) m.id};
    final kept = [
      for (final m in s.members)
        if (connectedIds.contains(m.id)) m,
    ];
    final keptIds = {for (final m in kept) m.id};
    final joined = [
      for (final m in connected)
        if (!keptIds.contains(m.id)) m,
    ];
    final hostChanges = newHostId != null && newHostId != s.hostId;
    if (joined.isEmpty && kept.length == s.members.length && !hostChanges) {
      return null;
    }
    final members = [...kept, ...joined];
    if (members.isEmpty) return null;

    if (s.phase == GroupSubacPhase.reciting && members.length < 2) {
      // Subac takes two: with one left, it is over for them too.
      return _state = _finished(s, hostId: newHostId, members: members);
    }
    var turnOf = s.turnOf;
    if (turnOf != null && !keptIds.contains(turnOf)) {
      // Their ayah passes on, unrecited, to whoever was next.
      turnOf = _after(s.members, turnOf, keptIds) ?? members.first.id;
    }
    return _state = s.next(hostId: newHostId, members: members, turnOf: turnOf);
  }

  /// The first member after [id] in [order] whose id is in [eligible],
  /// wrapping round — [id] itself if no one else is.
  static String? _after(
    List<GroupMember> order,
    String id,
    Set<String> eligible,
  ) {
    final from = order.indexWhere((m) => m.id == id);
    for (var step = 1; step <= order.length; step++) {
      final m = order[(from + step) % order.length];
      if (eligible.contains(m.id)) return m.id;
    }
    return null;
  }
}
