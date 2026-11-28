import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';

/// Phone calls as audio interruptions — see
/// `android/.../CallStateMonitor.kt`, which needs no permission.
///
/// Audio focus alone misses a *ringing* call on Samsung phones (their phone
/// app takes the focus only once the call is answered), so recitation played
/// on over the ringtone. This reports a call from its first ring (or from
/// dialling out) as an interruption beginning, and its end as the
/// interruption ending — the same events audio focus gives, so one handler
/// serves both.
abstract final class PhoneCallState {
  static const _channel = MethodChannel('app.quran_app/call_state');
  static final _events = StreamController<bool>.broadcast();
  static bool _handlerSet = false;
  static bool _inCall = false;

  static void _apply(String? state) {
    final inCall = state != null && state != 'idle';
    if (inCall == _inCall) return;
    _inCall = inCall;
    _events.add(inCall);
  }

  /// True as a call starts ringing or is dialled, false once it ends.
  static Stream<bool> get changes {
    if (!_handlerSet) {
      _handlerSet = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onCallState') _apply(call.arguments as String?);
      });
      // A call already under way when listening began.
      unawaited(
        _channel.invokeMethod<String>('current').then(_apply).catchError((
          Object _,
        ) {
          // No native side (a test, a desktop build): nothing to hear.
        }),
      );
    }
    return _events.stream;
  }

  /// [session]'s audio-focus interruptions together with phone calls.
  static Stream<AudioInterruptionEvent> interruptions(AudioSession session) {
    final calls = changes.map(
      (inCall) => AudioInterruptionEvent(inCall, AudioInterruptionType.pause),
    );
    late final StreamController<AudioInterruptionEvent> merged;
    final subscriptions = <StreamSubscription<AudioInterruptionEvent>>[];
    merged = StreamController<AudioInterruptionEvent>.broadcast(
      onListen: () {
        subscriptions
          ..add(session.interruptionEventStream.listen(merged.add))
          ..add(calls.listen(merged.add));
      },
      onCancel: () async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
        subscriptions.clear();
      },
    );
    return merged.stream;
  }
}
