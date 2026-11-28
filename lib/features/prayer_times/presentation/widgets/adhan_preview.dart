import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../domain/prayer_alerts.dart';

/// Plays a voice's bundled Aadhan in settings, so the reader hears it before
/// choosing. Reads the same Android raw resource the notification plays —
/// one copy of each file in the APK, not two.
class AdhanPreview {
  /// Called when playback ends on its own, so the play button can reset.
  final VoidCallback? onFinished;

  AdhanPreview({this.onFinished});

  AudioPlayer? _player;
  AdhanVoice? _playing;

  /// The voice now sounding, or null.
  AdhanVoice? get playing => _playing;

  /// How far the sample has played, 0–1; empty until a sample starts.
  Stream<double> get progress {
    final player = _player;
    if (player == null) return const Stream.empty();
    return player.positionStream.map((p) {
      final total = player.duration;
      if (total == null || total == Duration.zero) return 0.0;
      return (p.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    });
  }

  /// Starts [voice] (stopping any other), or stops it if it is already
  /// playing. False when the voice's file can't be played — not bundled yet.
  Future<bool> toggle(AdhanVoice voice) async {
    if (_playing == voice) {
      await stop();
      return true;
    }
    await stop();
    if (!Platform.isAndroid) return false;
    try {
      final pkg = (await PackageInfo.fromPlatform()).packageName;
      final player = _player ??= AudioPlayer();
      await player.setAudioSource(
        AudioSource.uri(
          Uri.parse('android.resource://$pkg/raw/${voice.rawName}'),
        ),
      );
      _playing = voice;
      unawaited(
        player.playerStateStream
            .firstWhere((s) => s.processingState == ProcessingState.completed)
            .then((_) {
              if (_playing != voice) return;
              _playing = null;
              onFinished?.call();
            }, onError: (_) {}),
      );
      unawaited(player.play());
      return true;
    } catch (_) {
      _playing = null;
      return false;
    }
  }

  Future<void> stop() async {
    _playing = null;
    await _player?.stop();
  }

  void dispose() {
    _playing = null;
    _player?.dispose();
    _player = null;
  }
}
