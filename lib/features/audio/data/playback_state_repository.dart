import 'package:flutter/foundation.dart';

import '../domain/ayah_position.dart';
import '../domain/playback_state.dart';
import '../domain/playback_status.dart';
import 'audio_playback_service.dart';
import 'audio_queue.dart';

/// Publishes [AudioPlaybackService]'s state as a [PlaybackStatus] the UI can
/// depend on directly, without ever importing `AudioPlaybackService`,
/// `AudioQueue`, or `AudioPlayerEngine` itself — and, via [playAyah] and
/// [togglePlayPause], the two pieces of control the reader side needs back:
/// starting playback at a specific ayah, and flipping the current session
/// between playing and paused.
///
/// A `ValueNotifier`, so it drops straight into this app's existing
/// Provider-based architecture — `ValueListenableProvider` or
/// `ValueListenableBuilder` — the same as any other `ValueNotifier`/
/// `ChangeNotifier` service already in the app, with no second
/// state-management system introduced.
///
/// AudioPlaybackService → PlaybackStatus → UI: every change
/// [AudioPlaybackService] publishes (a new ayah, a state change, a position
/// tick, a speed change) is turned into a fresh [value] here, published the
/// moment it happens.
class PlaybackStateRepository extends ValueNotifier<PlaybackStatus> {
  final AudioPlaybackService _service;

  /// Backs [PlaybackStatus.followPage] — see its own doc comment. Starts
  /// true: nothing has played yet, and the first thing to touch it is
  /// whichever entry point actually starts a session.
  bool _followPage = true;

  PlaybackStateRepository(AudioPlaybackService service)
    : _service = service,
      super(_statusOf(service, true)) {
    _service.addListener(_handleServiceChanged);
  }

  void _handleServiceChanged() {
    value = _statusOf(_service, _followPage);
  }

  /// Jumps straight to [surah]/[ayah] and starts it playing — what the
  /// reader's ayah action toolbar's Play button calls.
  ///
  /// Stops whatever is currently loaded first: [AudioPlaybackService.play]
  /// only resumes from wherever the engine already sits, so a jump away from
  /// that position has to go through [AudioPlaybackService.stop] to land
  /// cleanly on the new one rather than resuming the old.
  ///
  /// Marks the session as one the reader screen should not chase across
  /// pages — see [PlaybackStatus.followPage] — since this is always a single
  /// ayah pressed from its own toolbar, never the reciter bar's continuous
  /// playback.
  Future<void> playAyah(int surah, int ayah) async {
    _followPage = false;
    await _service.stop();
    _service.queue.playAt(surah, ayah);
    await _service.play();
  }

  /// Where recitation's queue stands: the ayah playing, or the one whose
  /// Bismillah is playing ahead of it — which [PlaybackStatus.currentAyah]
  /// deliberately does not name yet. What the system media notification
  /// titles a recitation track by. Not moved by tafsir, which publishes its
  /// ayah on [PlaybackStatus.currentAyah] alone.
  AyahPosition get queuePosition =>
      AyahPosition(_service.queue.currentSurah, _service.queue.currentAyah);

  /// The reader-selected ayah range both recitation and tafsir stay inside, or
  /// null when none is set — see [AudioQueue.rangeFirst].
  AyahPosition? get rangeFirst => _service.queue.rangeFirst;
  AyahPosition? get rangeLast => _service.queue.rangeLast;
  int get rangeRepeat => _service.queue.rangeRepeatCount;
  void setRange(AyahPosition first, AyahPosition last, {int setRepeat = 1}) =>
      _service.queue.setRange(first, last, setRepeat: setRepeat);
  void clearRange() => _service.queue.clearRange();

  /// Marks the current (or about to start) session as one the reader screen
  /// should follow across pages — what [AudioDownloadController.playCurrentPage]
  /// calls before it does anything else, so the reciter bar's continuous,
  /// page-by-page playback always follows, even right after a single-ayah
  /// preview from the toolbar left [_followPage] false.
  void enableFollowPage() {
    _followPage = true;
  }

  /// Sets recitation speed to one of `supportedPlaybackSpeeds` — what Auto
  /// Scroll's own speed control (the edge double tap, and
  /// `_AutoScrollSpeedButton`) calls so the same stop that paces the page's
  /// travel also paces the voice reading it.
  Future<void> setSpeed(double newSpeed) => _service.setSpeed(newSpeed);

  /// The sentinel [setAyahRepeatCount] accepts for "repeat forever" —
  /// re-exported here so the ayah toolbar's Repeat picker never has to
  /// import `AudioQueue` itself, matching every other playback control this
  /// class already exposes.
  static const int infiniteAyahRepeat = AudioQueue.infiniteRepeat;

  /// Sets how many times each ayah repeats before playback moves on to the
  /// next — what the ayah action toolbar's Repeat picker calls, either a
  /// plain pass count or [infiniteAyahRepeat]. Applies immediately to
  /// whichever ayah is currently playing (or about to), not just ayahs
  /// reached afterward — see `AudioQueue.setAyahRepeatCount`.
  void setAyahRepeatCount(int count) {
    _service.queue.setAyahRepeatCount(count);
    value = _statusOf(_service, _followPage);
  }

  /// Flips between playing and paused — what the reader bar's single
  /// play/pause button calls. Stopped and preparing both resolve to "start
  /// playing", the same as a fresh play tap would.
  Future<void> togglePlayPause() async {
    if (_service.state == PlaybackState.playing) {
      await _service.pause();
    } else {
      await _service.play();
    }
  }

  /// Pauses if something is currently playing; a no-op otherwise. Unlike
  /// [togglePlayPause], this never starts playback — what the reader calls on
  /// a phone-call interruption, where a stopped or already-paused session must
  /// stay exactly as it was.
  Future<void> pause() => _service.pause();

  /// Carries a paused session on from the exact position it paused at — what
  /// the app-wide now-playing bar's Play calls. Unlike [togglePlayPause],
  /// which restarts the paused ayah from its beginning. A no-op unless paused.
  Future<void> resume() => _service.resume();

  /// Stops playback outright — what the mini player's Stop button calls.
  /// Unlike [pause], the session cannot be resumed in place afterward; the
  /// next play starts the current position over from the top.
  Future<void> stop() => _service.stop();

  /// Moves to the next ayah in the queue and starts it — what the mini
  /// player's Next button calls. Stops if the queue has nothing further.
  Future<void> next() => _service.next();

  /// Moves to the previous ayah in the queue and starts it — what the mini
  /// player's Previous button calls. Stops if the queue has nothing before
  /// the current position.
  Future<void> previous() => _service.previous();

  /// How far a Rewind/Fast-forward tap moves the current clip's position —
  /// what [rewind] and [fastForward] step by.
  static const Duration seekStep = Duration(seconds: 10);

  /// Steps the current clip back by [seekStep], clamped to its start — what
  /// the mini player's Rewind button calls.
  Future<void> rewind() => _seekBy(-seekStep);

  /// Steps the current clip forward by [seekStep], clamped to its end —
  /// what the mini player's Fast-forward button calls.
  Future<void> fastForward() => _seekBy(seekStep);

  /// Moves the current clip to [position], clamped to its ends — what the
  /// system media notification's seek bar calls. Within the ayah for a
  /// tafsir segment, exactly as [rewind]/[fastForward] are.
  Future<void> seek(Duration position) => _seekBy(position - _service.position);

  Future<void> _seekBy(Duration delta) {
    final target = _service.position + delta;
    final duration = _service.duration;
    final clamped = target < Duration.zero
        ? Duration.zero
        : (duration > Duration.zero && target > duration ? duration : target);
    return _service.seek(clamped);
  }

  static PlaybackStatus _statusOf(
    AudioPlaybackService service,
    bool followPage,
  ) {
    final surah = service.currentSurah;
    final ayah = service.currentAyah;
    return PlaybackStatus(
      currentAyah: surah != null && ayah != null
          ? AyahPosition(surah, ayah)
          : null,
      state: service.state,
      reciter: service.queue.reciter,
      tafsirReciterName: service.tafsirReciterName,
      position: service.position,
      duration: service.duration,
      speed: service.speed,
      isCurrentAudioMissing: service.isCurrentAudioMissing,
      followPage: followPage,
      ayahRepeatCount: service.queue.ayahRepeatCount,
    );
  }

  @override
  void dispose() {
    _service.removeListener(_handleServiceChanged);
    super.dispose();
  }
}
