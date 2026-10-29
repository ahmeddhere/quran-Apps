import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../hifz/domain/hifz_word.dart';
import '../domain/subac_recall.dart';
import 'group_subac_state.dart';

/// What the phones of a group Subac say to each other, as JSON with its kind
/// in `t`. The sender is not in the message: the transport says who sent it.
sealed class GroupSubacMessage {
  const GroupSubacMessage();

  Map<String, Object?> toJson();

  Uint8List encode() => utf8.encode(jsonEncode(toJson()));

  /// Null for anything that is not a message this build understands — a
  /// newer app's kind, or garbage — which the receiver ignores.
  static GroupSubacMessage? decode(List<int> bytes) {
    try {
      final json = (jsonDecode(utf8.decode(bytes)) as Map)
          .cast<String, Object?>();
      return switch (json['t']) {
        'state' => StateMessage(
          GroupSubacState.fromJson((json['s']! as Map).cast<String, Object?>()),
        ),
        'words' => WordsMessage(
          json['i']! as int,
          List.unmodifiable([
            for (final w in json['w']! as List)
              GroupWordMark.fromJson((w! as List).cast<Object?>()),
          ]),
        ),
        'turnDone' => TurnDoneMessage(
          json['i']! as int,
          json['g'] == null
              ? null
              : SubacRecallGrade.values.byName(json['g']! as String),
        ),
        _ => null,
      };
    } on Object catch (e) {
      debugPrint('Group Subac: dropped a message it cannot read ($e)');
      return null;
    }
  }
}

/// From the host: the whole of the session as it now stands.
class StateMessage extends GroupSubacMessage {
  final GroupSubacState state;

  const StateMessage(this.state);

  @override
  Map<String, Object?> toJson() => {'t': 'state', 's': state.toJson()};
}

/// From the member reciting: how the words of ayah [index] stand so far, so
/// every phone shows them appearing as they are said right.
class WordsMessage extends GroupSubacMessage {
  final int index;
  final List<GroupWordMark> words;

  const WordsMessage(this.index, this.words);

  @override
  Map<String, Object?> toJson() => {
    't': 'words',
    'i': index,
    'w': [for (final w in words) w.toJson()],
  };
}

/// From the member reciting: they are done with ayah [index]. [grade] is
/// null for a timed turn, which nothing listened to.
class TurnDoneMessage extends GroupSubacMessage {
  final int index;
  final SubacRecallGrade? grade;

  const TurnDoneMessage(this.index, this.grade);

  @override
  Map<String, Object?> toJson() => {
    't': 'turnDone',
    'i': index,
    'g': grade?.name,
  };
}

/// One word of the ayah being recited, by its position on the page: whether
/// it shows yet, and the colour it wears (null for none).
@immutable
class GroupWordMark {
  final int position;
  final bool shown;
  final HifzWordStatus? status;

  const GroupWordMark(this.position, {required this.shown, this.status});

  List<Object?> toJson() => [position, if (shown) 1 else 0, status?.name];

  static GroupWordMark fromJson(List<Object?> json) => GroupWordMark(
    json[0]! as int,
    shown: json[1] == 1,
    status: json[2] == null
        ? null
        : HifzWordStatus.values.byName(json[2]! as String),
  );

  @override
  bool operator ==(Object other) =>
      other is GroupWordMark &&
      other.position == position &&
      other.shown == shown &&
      other.status == status;

  @override
  int get hashCode => Object.hash(position, shown, status);
}
