import 'package:flutter/foundation.dart';

import '../../audio/domain/ayah_position.dart';
import '../domain/subac_recall.dart';

/// One person in a group Subac: [id] is what the transport knows them by,
/// [name] what the others see.
@immutable
class GroupMember {
  final String id;
  final String name;

  const GroupMember(this.id, this.name);

  Map<String, Object?> toJson() => {'id': id, 'name': name};

  static GroupMember fromJson(Map<String, Object?> json) =>
      GroupMember(json['id']! as String, json['name']! as String);

  @override
  bool operator ==(Object other) =>
      other is GroupMember && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);

  @override
  String toString() => 'GroupMember($id, $name)';
}

/// Where a group Subac is: gathering in the lobby, taking turns, or done.
enum GroupSubacPhase { lobby, reciting, completed }

/// Everything every phone in a group Subac shows, as the host last decided
/// it. The host publishes the whole of it on every change, with [version]
/// one higher each time; a phone keeps only the highest version it has seen,
/// so one that missed a message is put right by the next.
@immutable
class GroupSubacState {
  /// Rises by one with every change. When two phones both think they are
  /// the host (see `GroupSubacHost`) the higher version wins.
  final int version;

  /// The member whose phone decides the turns.
  final String hostId;

  /// The rotation, in turn order. Joiners go to the back.
  final List<GroupMember> members;

  /// The session's ayahs, in reciting order.
  final List<AyahPosition> ayahs;

  final GroupSubacPhase phase;

  /// Index into [ayahs] of the ayah being recited; -1 in the lobby.
  final int index;

  /// The member reciting [index]; null outside [GroupSubacPhase.reciting].
  final String? turnOf;

  /// Highest index whose text shows for good; -1 before any.
  final int revealedThrough;

  /// How each listened ayah went, by index. A timed turn has none.
  final Map<int, SubacRecallGrade> grades;

  /// The most members the creator opened the session for.
  final int capacity;

  /// The most any session can hold.
  static const int maxCapacity = 10;

  const GroupSubacState({
    required this.version,
    required this.hostId,
    required this.members,
    required this.ayahs,
    required this.phase,
    required this.index,
    required this.turnOf,
    required this.revealedThrough,
    required this.grades,
    this.capacity = maxCapacity,
  });

  /// A new session gathering in the lobby, [host] its only member.
  factory GroupSubacState.lobby(
    GroupMember host,
    List<AyahPosition> ayahs, {
    int capacity = maxCapacity,
  }) => GroupSubacState(
    version: 1,
    hostId: host.id,
    members: List.unmodifiable([host]),
    ayahs: List.unmodifiable(ayahs),
    phase: GroupSubacPhase.lobby,
    index: -1,
    turnOf: null,
    revealedThrough: -1,
    grades: const {},
    capacity: capacity,
  );

  AyahPosition? get currentAyah =>
      index >= 0 && index < ayahs.length ? ayahs[index] : null;

  GroupMember? memberById(String? id) {
    for (final m in members) {
      if (m.id == id) return m;
    }
    return null;
  }

  /// A copy one version on, with the given fields changed. [turnOf] is
  /// always given, since null is a value it takes.
  GroupSubacState next({
    String? hostId,
    List<GroupMember>? members,
    List<AyahPosition>? ayahs,
    GroupSubacPhase? phase,
    int? index,
    required String? turnOf,
    int? revealedThrough,
    Map<int, SubacRecallGrade>? grades,
  }) => GroupSubacState(
    version: version + 1,
    hostId: hostId ?? this.hostId,
    members: members == null ? this.members : List.unmodifiable(members),
    ayahs: ayahs == null ? this.ayahs : List.unmodifiable(ayahs),
    phase: phase ?? this.phase,
    index: index ?? this.index,
    turnOf: turnOf,
    revealedThrough: revealedThrough ?? this.revealedThrough,
    grades: grades == null ? this.grades : Map.unmodifiable(grades),
    capacity: capacity,
  );

  Map<String, Object?> toJson() => {
    'v': version,
    'host': hostId,
    'members': [for (final m in members) m.toJson()],
    'runs': _runsOf(ayahs),
    'phase': phase.name,
    'index': index,
    'turn': turnOf,
    'revealed': revealedThrough,
    'grades': {for (final e in grades.entries) '${e.key}': e.value.name},
    'cap': capacity,
  };

  static GroupSubacState fromJson(Map<String, Object?> json) {
    final grades = (json['grades']! as Map).cast<String, Object?>();
    return GroupSubacState(
      version: json['v']! as int,
      hostId: json['host']! as String,
      members: List.unmodifiable([
        for (final m in json['members']! as List)
          GroupMember.fromJson((m as Map).cast<String, Object?>()),
      ]),
      ayahs: List.unmodifiable(_ayahsOf(json['runs']! as List)),
      phase: GroupSubacPhase.values.byName(json['phase']! as String),
      index: json['index']! as int,
      turnOf: json['turn'] as String?,
      revealedThrough: json['revealed']! as int,
      grades: Map.unmodifiable({
        for (final e in grades.entries)
          int.parse(e.key): SubacRecallGrade.values.byName(e.value! as String),
      }),
      capacity: json['cap'] as int? ?? maxCapacity,
    );
  }

  /// The ayahs as `[surah, first, last]` runs — a whole Juz' 30 is 37 short
  /// lists rather than 564 pairs, keeping a state well inside one data
  /// message.
  static List<List<int>> _runsOf(List<AyahPosition> ayahs) {
    final runs = <List<int>>[];
    for (final a in ayahs) {
      final last = runs.isEmpty ? null : runs.last;
      if (last != null && last[0] == a.surah && last[2] + 1 == a.ayah) {
        last[2] = a.ayah;
      } else {
        runs.add([a.surah, a.ayah, a.ayah]);
      }
    }
    return runs;
  }

  static List<AyahPosition> _ayahsOf(List<Object?> runs) {
    final ayahs = <AyahPosition>[];
    for (final r in runs) {
      final run = (r! as List).cast<int>();
      for (var a = run[1]; a <= run[2]; a++) {
        ayahs.add(AyahPosition(run[0], a));
      }
    }
    return ayahs;
  }

  @override
  String toString() =>
      'GroupSubacState(v$version, host $hostId, ${phase.name}, '
      '$index/${ayahs.length} by $turnOf)';
}
