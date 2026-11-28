import 'package:flutter/services.dart';

/// The Tasbih "goal reached" cue, played natively (see TasbihFeedback.kt) so
/// it works even when the phone's touch-feedback / touch-sound settings are
/// off. Falls back to Flutter's own cues where the channel is missing.
class TasbihFeedback {
  static const _channel = MethodChannel('app.quran_app/tasbih_feedback');

  static Future<void> vibrate() async {
    try {
      await _channel.invokeMethod<void>('vibrate');
    } on Object {
      await HapticFeedback.heavyImpact();
    }
  }

  static Future<void> beep() async {
    try {
      await _channel.invokeMethod<void>('beep');
    } on Object {
      await SystemSound.play(SystemSoundType.click);
    }
  }
}
