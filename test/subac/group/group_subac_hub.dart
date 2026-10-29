import 'dart:async';

import 'package:quran_app/features/subac/group/group_subac_message.dart';
import 'package:quran_app/features/subac/group/group_subac_state.dart';
import 'package:quran_app/features/subac/group/group_subac_transport.dart';

/// An in-memory room standing in for LiveKit: every phone's messages go
/// through encode → decode on their way, so the wire format is exercised
/// too, and arrive asynchronously, as they would over the network.
class GroupSubacHub {
  final _phones = <HubPhone>[];

  List<GroupMember> get connected => [for (final p in _phones) p.member];

  HubPhone connect(String id, String name) {
    final phone = HubPhone._(this, GroupMember(id, name));
    _phones.add(phone);
    _announce();
    return phone;
  }

  /// [id]'s connection drops, without them closing anything.
  void drop(String id) {
    _phones.removeWhere((p) => p.member.id == id);
    _announce();
  }

  void _remove(HubPhone phone) {
    if (_phones.remove(phone)) _announce();
  }

  void _announce() {
    final now = connected;
    for (final p in _phones) {
      p._connected.add(now);
    }
  }

  void _deliver(HubPhone from, GroupSubacMessage message) {
    final bytes = message.encode();
    for (final p in [..._phones]) {
      if (identical(p, from)) continue;
      p._messages.add((
        from: from.member.id,
        message: GroupSubacMessage.decode(bytes)!,
      ));
    }
  }
}

class HubPhone implements GroupSubacTransport {
  final GroupSubacHub _hub;
  final GroupMember member;
  final _messages = StreamController<GroupSubacEnvelope>.broadcast();
  final _connected = StreamController<List<GroupMember>>.broadcast();

  HubPhone._(this._hub, this.member);

  @override
  String get selfId => member.id;

  @override
  List<GroupMember> get connected => _hub.connected;

  @override
  Stream<List<GroupMember>> get connectedChanges => _connected.stream;

  @override
  Stream<GroupSubacEnvelope> get messages => _messages.stream;

  @override
  Future<void> send(GroupSubacMessage message) async {
    // A dropped phone's messages go nowhere.
    if (_hub._phones.contains(this)) _hub._deliver(this, message);
  }

  @override
  Future<void> close() async => _hub._remove(this);
}
