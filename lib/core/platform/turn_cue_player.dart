import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

/// The short "du-du" that says it is the reader's turn to recite (Subac AI
/// and Macalin AI): two quick beeps.
///
/// The tone is made here rather than shipped as a file, and played by a
/// player of its own that takes no audio focus — the reciter's audio has
/// just ended and the mic is not open yet, and neither must be disturbed
/// (nor the reader tricked into seeing a phone call). Never throws: a device
/// that cannot play it simply goes without the cue.
class TurnCuePlayer {
  static const int _sampleRate = 22050;
  static const double _frequency = 880;
  static const Duration _beep = Duration(milliseconds: 110);
  static const Duration _gap = Duration(milliseconds: 90);

  AudioPlayer? _player;
  Future<void>? _loaded;

  /// Plays the cue from the start.
  Future<void> play() async {
    try {
      final player = _player ??= AudioPlayer(
        handleInterruptions: false,
        handleAudioSessionActivation: false,
      );
      await (_loaded ??= _load(player));
      await player.seek(Duration.zero);
      unawaited(
        player.play().catchError(
          (Object e) => debugPrint('TurnCuePlayer: playback failed: $e'),
        ),
      );
    } catch (e) {
      debugPrint('TurnCuePlayer: could not play the cue: $e');
    }
  }

  Future<void> _load(AudioPlayer player) async {
    final file = File('${Directory.systemTemp.path}/turn_cue.wav');
    await file.writeAsBytes(wavBytes());
    await player.setFilePath(file.path);
  }

  void dispose() {
    final player = _player;
    _player = null;
    _loaded = null;
    if (player != null) {
      unawaited(player.dispose().catchError((Object _) {}));
    }
  }

  /// Two [_beep]s a [_gap] apart, as a 16-bit mono WAV file.
  @visibleForTesting
  static Uint8List wavBytes() {
    int samples(Duration d) => _sampleRate * d.inMilliseconds ~/ 1000;
    final beep = samples(_beep);
    final gap = samples(_gap);
    final total = beep * 2 + gap;
    final data = ByteData(44 + total * 2);
    void text(int at, String s) {
      for (var i = 0; i < s.length; i++) {
        data.setUint8(at + i, s.codeUnitAt(i));
      }
    }

    text(0, 'RIFF');
    data.setUint32(4, 36 + total * 2, Endian.little);
    text(8, 'WAVEfmt ');
    data.setUint32(16, 16, Endian.little); // PCM header size
    data.setUint16(20, 1, Endian.little); // PCM
    data.setUint16(22, 1, Endian.little); // mono
    data.setUint32(24, _sampleRate, Endian.little);
    data.setUint32(28, _sampleRate * 2, Endian.little);
    data.setUint16(32, 2, Endian.little);
    data.setUint16(34, 16, Endian.little);
    text(36, 'data');
    data.setUint32(40, total * 2, Endian.little);

    for (var i = 0; i < total; i++) {
      final inSecond = i >= beep + gap;
      final inBeep = i < beep || inSecond;
      var v = 0.0;
      if (inBeep) {
        final k = inSecond ? i - beep - gap : i;
        // A short fade at both ends so the beeps do not click.
        final fade = math.min(1.0, math.min(k, beep - 1 - k) / 220);
        v = math.sin(2 * math.pi * _frequency * k / _sampleRate) * 0.6 * fade;
      }
      data.setInt16(44 + i * 2, (v * 32767).round(), Endian.little);
    }
    return data.buffer.asUint8List();
  }
}
