import 'dart:async';

import 'package:quran_app/features/audio/domain/audio_player_engine.dart';

/// In-memory [AudioPlayerEngine] — no audio hardware or platform channel.
///
/// Records every call so a test can assert what [AudioPlaybackService] told
/// it to do, and exposes [fireCompleted]/[firePosition] so a test can
/// simulate the currently loaded file finishing or advancing on its own.
class FakeAudioPlayerEngine implements AudioPlayerEngine {
  final List<String> loadedPaths = [];
  final List<double> speedCalls = [];
  final List<Duration> seekCalls = [];
  int playCalls = 0;
  int pauseCalls = 0;
  int stopCalls = 0;
  bool disposed = false;

  /// Returned by [load] for every file, in order; the last entry repeats
  /// once exhausted. Defaults to null (an unknown duration) for every file.
  List<Duration?> durationsToReturn = [null];

  /// Paths [probeDuration] was asked about, in order.
  final List<String> probedPaths = [];

  /// What [probeDuration] returns per path — anything not listed probes as
  /// null (a length that could not be read).
  Map<String, Duration?> probeDurations = {};

  final StreamController<void> _completeController =
      StreamController<void>.broadcast();
  final StreamController<Duration> _positionController =
      StreamController<Duration>.broadcast();

  @override
  Future<Duration?> load(String path) async {
    loadedPaths.add(path);
    final index = loadedPaths.length - 1;
    return index < durationsToReturn.length
        ? durationsToReturn[index]
        : durationsToReturn.last;
  }

  @override
  Future<Duration?> probeDuration(String path) async {
    probedPaths.add(path);
    return probeDurations[path];
  }

  /// Clips set on the currently loaded file, in order — `(null, null)` for a
  /// clip that was cleared.
  final List<(Duration?, Duration?)> clipCalls = [];

  @override
  Future<Duration?> setClip({Duration? start, Duration? end}) async {
    clipCalls.add((start, end));
    if (start == null || end == null) return durationsToReturn.last;
    return end - start;
  }

  @override
  Future<void> play() async {
    playCalls++;
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }

  @override
  Future<void> seek(Duration position) async {
    seekCalls.add(position);
  }

  @override
  Future<void> setSpeed(double speed) async {
    speedCalls.add(speed);
  }

  @override
  Stream<void> get onComplete => _completeController.stream;

  @override
  Stream<Duration> get positionStream => _positionController.stream;

  @override
  Future<void> dispose() async {
    disposed = true;
    await _completeController.close();
    await _positionController.close();
  }

  /// Simulates the file most recently [load]ed finishing on its own.
  void fireCompleted() => _completeController.add(null);

  /// Simulates a position tick from whatever is currently loaded.
  void firePosition(Duration position) => _positionController.add(position);
}
