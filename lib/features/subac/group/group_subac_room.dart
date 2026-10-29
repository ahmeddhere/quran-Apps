import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:livekit_client/livekit_client.dart';

import 'group_subac_message.dart';
import 'group_subac_state.dart';
import 'group_subac_transport.dart';

/// This phone's voice in a group Subac.
abstract class GroupSubacMic {
  bool get isMicrophoneEnabled;

  /// Opens or closes this phone's voice to the others.
  Future<void> setMicrophone({required bool on});
}

/// A group Subac over a LiveKit room: everyone's voice, plus the
/// [GroupSubacMessage]s on the room's reliable data channel.
///
/// A participant's LiveKit identity is their member id and its name their
/// display name, both set by the server in the token it mints.
class GroupSubacRoom implements GroupSubacTransport, GroupSubacMic {
  /// Data-channel topic the messages travel on, so nothing else sent in the
  /// room is mistaken for one.
  static const String topic = 'subac';

  final Room _room;
  late final EventsListener<RoomEvent> _events;
  final _messages = StreamController<GroupSubacEnvelope>.broadcast();
  final _connected = StreamController<List<GroupMember>>.broadcast();

  GroupSubacRoom._(this._room) {
    _events = _room.createListener()
      ..on<ParticipantConnectedEvent>((_) => _connected.add(connected))
      ..on<ParticipantDisconnectedEvent>((_) => _connected.add(connected))
      ..on<DataReceivedEvent>(_onData);
  }

  /// Joins the room at [url] with [token], the microphone muted until
  /// [setMicrophone] — the session decides when this phone speaks.
  static Future<GroupSubacRoom> connect({
    required String url,
    required String token,
  }) async {
    final room = Room();
    try {
      await room.connect(url, token);
    } catch (_) {
      await room.dispose();
      rethrow;
    }
    return GroupSubacRoom._(room);
  }

  @override
  String get selfId => _room.localParticipant!.identity;

  @override
  List<GroupMember> get connected {
    final local = _room.localParticipant;
    final people = <Participant>[?local, ..._room.remoteParticipants.values];
    // Join order; LiveKit's join time is in whole seconds, so ties go by id
    // to keep every phone's list the same.
    people.sort((a, b) {
      final byTime = a.joinedAt.compareTo(b.joinedAt);
      return byTime != 0 ? byTime : a.identity.compareTo(b.identity);
    });
    return [
      for (final p in people)
        GroupMember(p.identity, p.name.isEmpty ? p.identity : p.name),
    ];
  }

  @override
  Stream<List<GroupMember>> get connectedChanges => _connected.stream;

  @override
  Stream<GroupSubacEnvelope> get messages => _messages.stream;

  void _onData(DataReceivedEvent event) {
    final from = event.participant?.identity;
    if (from == null || event.topic != topic) return;
    final message = GroupSubacMessage.decode(event.data);
    if (message != null) _messages.add((from: from, message: message));
  }

  @override
  Future<void> send(GroupSubacMessage message) async {
    final local = _room.localParticipant;
    if (local == null) return;
    await local.publishData(message.encode(), reliable: true, topic: topic);
  }

  @override
  bool get isMicrophoneEnabled =>
      _room.localParticipant?.isMicrophoneEnabled() ?? false;

  @override
  Future<void> setMicrophone({required bool on}) async {
    try {
      await _room.localParticipant?.setMicrophoneEnabled(on);
    } catch (e) {
      debugPrint('Group Subac: microphone change failed ($e)');
    }
  }

  @override
  Future<void> close() async {
    await _events.dispose();
    await _room.disconnect();
    await _room.dispose();
    await _messages.close();
    await _connected.close();
  }
}
