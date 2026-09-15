/// The single-file player primitive [AudioPlaybackService] drives.
///
/// The only thing the playback service knows about how a file actually
/// makes sound — a real implementation wraps `just_audio`; tests hand it a
/// fake that records calls and fires [onComplete] on command, no audio
/// hardware or platform channel involved.
abstract class AudioPlayerEngine {
  /// Loads the local file at [path] and returns its duration once known, or
  /// null if the duration could not be determined. Always a path already on
  /// disk — never a URL — so there is nothing here that could stream instead
  /// of playing what has already been downloaded.
  Future<Duration?> load(String path);

  /// The duration of the local file at [path] *without* starting playback or
  /// disturbing whatever is currently [load]ed for playback — Subac times
  /// its silent "your turn" phase off the length of the ayah the user is
  /// about to read, which it never actually plays. Null if the file is
  /// missing or its duration cannot be read.
  Future<Duration?> probeDuration(String path);

  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> seek(Duration position);

  /// Applies immediately to whatever is loaded right now; a later [load]
  /// does not reset it back to 1.0x on its own — [AudioPlaybackService] is
  /// what re-applies the chosen speed after every load, which is what makes
  /// a speed choice survive the hop from one ayah's file to the next.
  Future<void> setSpeed(double speed);

  /// Fires once every time the file most recently [load]ed finishes playing
  /// on its own — never for a [stop] or a [load] that replaces it first.
  Stream<void> get onComplete;

  /// The playback position of whatever is currently loaded, published as it
  /// advances — [AudioPlaybackService] republishes each tick as part of
  /// `PlaybackStatus`, which is what lets a position indicator move without
  /// polling.
  Stream<Duration> get positionStream;

  Future<void> dispose();
}
