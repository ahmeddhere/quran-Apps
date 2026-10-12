import 'package:flutter/foundation.dart';

import 'ayah_position.dart';
import 'playback_state.dart';
import 'reciter.dart';

/// A snapshot of everything the UI needs to render playback — the shape
/// `PlaybackStateRepository` publishes so the UI depends on this, never on
/// `AudioPlaybackService`, `AudioQueue`, or `AudioPlayerEngine` directly.
@immutable
class PlaybackStatus {
  /// The ayah actually sounding right now, or null before anything has
  /// played — while a leading Bismillah is playing, this is still the ayah
  /// it precedes, not null and not the Bismillah itself, since Bismillah
  /// carries no Surah/Ayah of its own.
  final AyahPosition? currentAyah;

  final PlaybackState state;

  /// The reciter the current session is configured for. Only null in
  /// [initial], the placeholder used before a `PlaybackStateRepository`
  /// exists — once one wraps a real session, its queue always has a
  /// reciter, so every status it publishes carries one too.
  final Reciter? reciter;

  /// The tafsir reciter currently being heard, or null during ordinary
  /// recitation.
  ///
  /// Separate from [reciter] rather than replacing it: that one is the
  /// recitation reciter the session is configured for, which a tafsir segment
  /// does not change — it is the voice being heard right now that differs, and
  /// the player shows this in its place while one is playing.
  final String? tafsirReciterName;

  final Duration position;
  final Duration duration;

  /// One of `supportedPlaybackSpeeds`.
  final double speed;

  /// True when the current position's audio has not been downloaded — the
  /// mini player's cue to show "not downloaded" instead of looking stalled.
  final bool isCurrentAudioMissing;

  /// Whether the reader screen should turn to follow [currentAyah] as
  /// playback moves forward on its own.
  ///
  /// True for a session started from the reciter bar — continuous,
  /// page-by-page listening, where following the recitation *is* the point.
  /// False for a session started by pressing Play on one ayah from its own
  /// action toolbar: that reader asked to hear a single verse, and if it
  /// happens to be a page's last, letting the queue's next ayah drag the
  /// page along after it would turn a preview into an unrequested page
  /// turn. See [PlaybackStateRepository.playAyah] and
  /// [PlaybackStateRepository.enableFollowPage].
  final bool followPage;

  /// How many times in a row each ayah repeats before playback moves to the
  /// next — see `AudioQueue.ayahRepeatCount`. 1 means no repeat;
  /// `AudioQueue.infiniteRepeat` means the current ayah plays on forever.
  /// What the ayah action toolbar's Repeat picker shows as the current
  /// selection.
  final int ayahRepeatCount;

  const PlaybackStatus({
    required this.currentAyah,
    required this.state,
    required this.reciter,
    this.tafsirReciterName,
    required this.position,
    required this.duration,
    required this.speed,
    required this.isCurrentAudioMissing,
    required this.followPage,
    required this.ayahRepeatCount,
  });

  /// What there is to show before any playback has ever started.
  static const PlaybackStatus initial = PlaybackStatus(
    currentAyah: null,
    state: PlaybackState.stopped,
    reciter: null,
    position: Duration.zero,
    duration: Duration.zero,
    speed: 1.0,
    isCurrentAudioMissing: false,
    followPage: true,
    ayahRepeatCount: 1,
  );

  @override
  bool operator ==(Object other) =>
      other is PlaybackStatus &&
      other.currentAyah == currentAyah &&
      other.state == state &&
      other.reciter == reciter &&
      other.tafsirReciterName == tafsirReciterName &&
      other.position == position &&
      other.duration == duration &&
      other.speed == speed &&
      other.isCurrentAudioMissing == isCurrentAudioMissing &&
      other.followPage == followPage &&
      other.ayahRepeatCount == ayahRepeatCount;

  @override
  int get hashCode => Object.hash(
    currentAyah,
    state,
    reciter,
    tafsirReciterName,
    position,
    duration,
    speed,
    isCurrentAudioMissing,
    followPage,
    ayahRepeatCount,
  );

  @override
  String toString() =>
      'PlaybackStatus(ayah: $currentAyah, state: $state, reciter: '
      '${tafsirReciterName ?? reciter?.name}, position: $position, '
      'duration: $duration, '
      'speed: ${speed}x, missing: $isCurrentAudioMissing)';
}
