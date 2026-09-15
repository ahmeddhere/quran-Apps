import 'dart:async';

import 'package:just_audio/just_audio.dart' as just_audio;

import '../domain/audio_player_engine.dart';

/// [AudioPlayerEngine] backed by `just_audio`.
///
/// Foreground playback only: nothing here declares a background audio
/// session, a notification, or lock-screen/Bluetooth controls, so playback
/// stops when the app is backgrounded or killed, the same platform
/// limitation [GappedDownloadStrategy] documents for downloads. Wiring up
/// `audio_service` for background controls is a separate, larger change —
/// new native config on both platforms — not something this engine does on
/// its own.
class JustAudioPlayerEngine implements AudioPlayerEngine {
  final just_audio.AudioPlayer _player;

  /// A second, silent player used only by [probeDuration] to read a file's
  /// length without touching [_player]'s loaded clip. Created on first use —
  /// a session that never runs Subac never spins one up — and released in
  /// [dispose].
  just_audio.AudioPlayer? _prober;

  JustAudioPlayerEngine({just_audio.AudioPlayer? player})
    : _player = player ?? just_audio.AudioPlayer();

  @override
  Future<Duration?> load(String path) => _player.setFilePath(path);

  @override
  Future<Duration?> probeDuration(String path) async {
    final prober = _prober ??= just_audio.AudioPlayer();
    try {
      return await prober.setFilePath(path);
    } on Object {
      // A missing or unreadable file is not an error worth surfacing — the
      // caller falls back to an estimated length. Never played, so nothing
      // is audibly wrong either way.
      return null;
    }
  }

  /// Starts playback without waiting for it to finish.
  ///
  /// `just_audio`'s own `AudioPlayer.play()` is deceptive: its own doc
  /// comment says the Future it returns "completes when the playback
  /// completes or is paused or stopped" — not when playback actually
  /// *starts*. Every caller here — `AudioPlaybackService._load`, `play`,
  /// `pause` — awaits [play] expecting it to resolve once the clip has
  /// started sounding (exactly what `FakeAudioPlayerEngine.play()` already
  /// does for tests), so awaiting `_player.play()` directly would leave
  /// `PlaybackState` stuck on `preparing` — never `playing` — for the clip's
  /// entire length, even though the device is audibly playing it the whole
  /// time: nothing here would publish a new ayah or flip the reader's icon
  /// away from "preparing" until the clip being played had *already
  /// finished*. Firing it instead of awaiting it is what makes this resolve
  /// as soon as playback is actually under way.
  @override
  Future<void> play() {
    unawaited(
      _player.play().catchError((Object error, StackTrace stackTrace) {
        // By the time this Future would settle, nothing here is still
        // listening for a rejection — this exists only to keep a genuine
        // playback failure from becoming an unhandled async error.
      }),
    );
    return Future<void>.value();
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Stream<void> get onComplete => _player.playerStateStream
      .map(
        (state) =>
            state.processingState == just_audio.ProcessingState.completed,
      )
      // just_audio reports `ProcessingState.completed` on more than one
      // consecutive player state when a clip ends (e.g. `playing: true` then
      // `playing: false`, both carrying `completed`). Collapsing that to the
      // single transition *into* `completed` keeps a caller from being run
      // twice for one clip: advancing an `AudioQueue` a second time would
      // skip an ayah, and — after a Subac single-ayah clip, whose `onEnded`
      // has already fired and been cleared — the second run would fall
      // through to the ordinary queue and start reciting the verse it is
      // about to be the reader's turn to say.
      .distinct()
      .where((completed) => completed)
      .map((_) {});

  @override
  Stream<Duration> get positionStream => _player.positionStream;

  @override
  Future<void> dispose() async {
    await _prober?.dispose();
    await _player.dispose();
  }
}
