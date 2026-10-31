import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../audio/domain/ayah_position.dart';
import '../../hifz/domain/hifz_lesson.dart';
import '../../hifz/domain/hifz_word.dart';
import '../domain/subac_recall.dart';
import '../domain/subac_view.dart';
import 'group_subac_host.dart';
import 'group_subac_message.dart';
import 'group_subac_state.dart';
import 'group_subac_transport.dart';

/// One phone's side of a group Subac. Every phone shows only what the host's
/// last [GroupSubacState] says, so all screens agree; this controller keeps
/// that state, the words of the ayah being recited, and the reading rules
/// the page asks about ([isRevealed], [hiddenWordsOf], [marks], [grades]) —
/// the same questions it asks of `SubacController` (see [SubacView]).
///
/// On the host's phone it also runs the [GroupSubacHost] and publishes what
/// it decides. Should the host drop, the next member in the rotation (see
/// [GroupSubacHost.successorOf]) takes the role over from the state it
/// already holds. Should two phones both act as host for a moment, the
/// higher version wins and the other steps down.
///
/// When it is this phone's turn ([isMyTurn]) the reciting side —
/// listening, or a timer — reports through [publishWords] and
/// [finishMyTurn]. Owns [transport], and closes it on [dispose].
class GroupSubacController extends ChangeNotifier implements SubacView {
  final GroupSubacTransport transport;

  GroupSubacHost? _host;
  GroupSubacState? _state;

  /// Words of the ayah being recited, as its reciter last reported them.
  List<GroupWordMark> _words = const [];

  StreamSubscription<GroupSubacEnvelope>? _messagesSub;
  StreamSubscription<List<GroupMember>>? _connectedSub;
  bool _disposed = false;

  /// The creator's phone: a new session in the lobby over [ayahs], with
  /// this phone as host.
  GroupSubacController.host(
    this.transport, {
    required String name,
    required List<AyahPosition> ayahs,
    int capacity = GroupSubacState.maxCapacity,
  }) {
    _host = GroupSubacHost.lobby(
      GroupMember(transport.selfId, name),
      ayahs,
      capacity: capacity,
    );
    _listen();
    _publish(_host!.sync(transport.connected) ?? _host!.state);
  }

  /// A joiner's phone: shows nothing until the host's state arrives.
  GroupSubacController.join(this.transport) {
    _listen();
  }

  void _listen() {
    _messagesSub = transport.messages.listen(_onMessage);
    _connectedSub = transport.connectedChanges.listen(_onConnectedChanged);
  }

  String get selfId => transport.selfId;

  GroupSubacState? get state => _state;

  bool get isHost => _host != null;

  GroupSubacPhase? get phase => _state?.phase;

  /// A session is under way: turns are being taken.
  @override
  bool get isActive => _state?.phase == GroupSubacPhase.reciting;

  bool get isMyTurn => isActive && _state!.turnOf == selfId;

  /// Who is reciting now, or null outside a turn.
  GroupMember? get turnMember => _state?.memberById(_state?.turnOf);

  /// Every turn's words are shown as its reciter reports them.
  @override
  bool get aiActive => true;

  @override
  AyahPosition? get currentAyah => isActive ? _state!.currentAyah : null;

  @override
  bool isInRange(int surah, int ayah) =>
      _indexOf(surah, ayah) != null && _state!.phase != GroupSubacPhase.lobby;

  /// Whether [surah]/[ayah]'s text shows. Outside the range, in the lobby,
  /// and once done, everything reads normally; during the session an ayah
  /// shows once its turn is over, for good.
  @override
  bool isRevealed(int surah, int ayah) {
    final s = _state;
    if (s == null || s.phase != GroupSubacPhase.reciting) return true;
    final index = _indexOf(surah, ayah);
    if (index == null) return true;
    return index <= s.revealedThrough;
  }

  /// Word positions of [surah]/[ayah] still hidden while it is recited —
  /// the curtain lifting word by word. Null when its words are not being
  /// reported (it is wholly hidden or shown — see [isRevealed]).
  @override
  Set<int>? hiddenWordsOf(int surah, int ayah) {
    if (_words.isEmpty || !_isCurrent(surah, ayah)) return null;
    return {
      for (final w in _words)
        if (!w.shown) w.position,
    };
  }

  /// The coloured words of the ayah being recited, keyed by
  /// `(surah, ayah, wordPosition)`.
  @override
  Map<(int, int, int), HifzWordStatus> get marks {
    final ayah = currentAyah;
    if (ayah == null) return const {};
    return {
      for (final w in _words)
        if (w.status != null) (ayah.surah, ayah.ayah, w.position): w.status!,
    };
  }

  /// How each listened ayah went, keyed by `(surah, ayah)`.
  Map<(int, int), SubacRecallGrade> get recallGrades {
    final s = _state;
    if (s == null) return const {};
    return {
      for (final e in s.grades.entries)
        if (e.key < s.ayahs.length)
          (s.ayahs[e.key].surah, s.ayahs[e.key].ayah): e.value,
    };
  }

  /// The ring round each ayah done with, in the colours solo Subac uses.
  @override
  Map<(int, int), HifzAyahGrade> get grades => {
    for (final e in recallGrades.entries)
      e.key: switch (e.value) {
        SubacRecallGrade.good => HifzAyahGrade.good,
        SubacRecallGrade.fixed => HifzAyahGrade.retried,
        SubacRecallGrade.hinted => HifzAyahGrade.weak,
      },
  };

  // ---- what this phone does --------------------------------------------

  /// The host leaves the lobby and the first turn begins.
  void start() => _publish(_host?.start());

  /// The host ends the current turn — a member gone quiet.
  void skip() => _publish(_host?.skip());

  /// The host stops the session for everyone.
  void end() => _publish(_host?.end());

  /// While it is this phone's turn: how its words stand so far.
  void publishWords(List<GroupWordMark> words) {
    if (!isMyTurn) return;
    _words = List.unmodifiable(words);
    notifyListeners();
    _send(WordsMessage(_state!.index, _words));
  }

  /// This phone's turn is over. [grade] is null for a timed turn.
  void finishMyTurn(SubacRecallGrade? grade) {
    if (!isMyTurn) return;
    final index = _state!.index;
    final host = _host;
    if (host != null) {
      _publish(host.turnDone(selfId, index, grade));
    } else {
      _send(TurnDoneMessage(index, grade));
    }
  }

  // ---- what arrives ----------------------------------------------------

  void _onMessage(GroupSubacEnvelope envelope) {
    if (_disposed) return;
    switch (envelope.message) {
      case StateMessage(:final state):
        _receiveState(state);
      case WordsMessage(:final index, :final words):
        final s = _state;
        if (s == null || s.turnOf != envelope.from || s.index != index) {
          return;
        }
        _words = words;
        notifyListeners();
      case TurnDoneMessage(:final index, :final grade):
        _publish(_host?.turnDone(envelope.from, index, grade));
    }
  }

  void _receiveState(GroupSubacState incoming) {
    final current = _state;
    if (current != null && !_supersedes(incoming, current)) return;
    if (_host != null && incoming.hostId != selfId) {
      // Another phone's state outranks ours: it is the host now.
      _host = null;
    }
    _setState(incoming);
  }

  /// Whether [a] replaces [b]: a higher version, or — two hosts having
  /// published the same version — the one with the lower host id, so every
  /// phone settles on the same one.
  static bool _supersedes(GroupSubacState a, GroupSubacState b) =>
      a.version > b.version ||
      (a.version == b.version && a.hostId.compareTo(b.hostId) < 0);

  void _onConnectedChanged(List<GroupMember> connected) {
    if (_disposed) return;
    final host = _host;
    if (host != null) {
      _publish(host.sync(connected));
      return;
    }
    final s = _state;
    if (s == null || connected.any((m) => m.id == s.hostId)) return;
    final ids = {for (final m in connected) m.id};
    if (GroupSubacHost.successorOf(s, ids) != selfId) return;
    final takeOver = _host = GroupSubacHost.takeOver(
      s,
      selfId: selfId,
      connected: connected,
    );
    _publish(takeOver.state);
  }

  // ---- plumbing --------------------------------------------------------

  void _publish(GroupSubacState? state) {
    if (state == null || _disposed) return;
    _setState(state);
    _send(StateMessage(state));
  }

  void _setState(GroupSubacState state) {
    final before = _state;
    if (before == null ||
        before.index != state.index ||
        before.phase != state.phase ||
        before.turnOf != state.turnOf) {
      _words = const [];
    }
    _state = state;
    notifyListeners();
  }

  void _send(GroupSubacMessage message) {
    unawaited(
      transport.send(message).catchError((Object e) {
        debugPrint('Group Subac: send failed ($e)');
      }),
    );
  }

  int? _indexOf(int surah, int ayah) {
    final s = _state;
    if (s == null) return null;
    final i = s.ayahs.indexOf(AyahPosition(surah, ayah));
    return i < 0 ? null : i;
  }

  bool _isCurrent(int surah, int ayah) {
    final a = currentAyah;
    return a != null && a.surah == surah && a.ayah == ayah;
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_messagesSub?.cancel());
    unawaited(_connectedSub?.cancel());
    unawaited(transport.close());
    super.dispose();
  }
}
