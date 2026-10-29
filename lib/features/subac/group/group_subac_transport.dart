import 'group_subac_message.dart';
import 'group_subac_state.dart';

/// A message as it arrived, and who sent it.
typedef GroupSubacEnvelope = ({String from, GroupSubacMessage message});

/// How the phones of a group Subac reach each other — a LiveKit room in the
/// app, an in-memory hub in tests. It carries messages and says who is
/// connected; it knows nothing of turns.
abstract class GroupSubacTransport {
  /// This phone's member id.
  String get selfId;

  /// Everyone connected now, this phone included, in the order they joined.
  List<GroupMember> get connected;

  /// Fires with [connected] whenever someone joins or leaves.
  Stream<List<GroupMember>> get connectedChanges;

  /// Messages from the other phones — never this phone's own.
  Stream<GroupSubacEnvelope> get messages;

  /// Sends [message] to every other phone, reliably and in order.
  Future<void> send(GroupSubacMessage message);

  /// Leaves the session.
  Future<void> close();
}
