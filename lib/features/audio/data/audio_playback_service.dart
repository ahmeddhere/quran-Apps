import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/audio_player_engine.dart';
import '../domain/playback_speed.dart';
import '../domain/playback_state.dart';
import 'audio_queue.dart';

/// What was most recently loaded into [AudioPlaybackService.engine] —
/// tracked so a completion event knows whether to advance [AudioQueue] (the
/// ayah just finished) or not (Bismillah just finished, and the ayah it
/// precedes hasn't played yet).
enum _LoadedClip { bismillah, ayah }

/// Drives one [AudioPlayerEngine] off of one [AudioQueue], turning "what's
/// the current local file" into continuous ayah-by-ayah playback.
///
/// A `ChangeNotifier`, in the same shape as `DownloadManager`: it owns its
/// own state and the UI observes it, rather than being wrapped in a separate
/// presentation-layer provider. [state] tracks Stopped/Preparing/Playing/
/// Paused; [currentSurah]/[currentAyah] are only published once the ayah
/// itself starts (not while a leading Bismillah is still playing), matching
/// step 6 of the playback flow this class implements.
///
/// The automatic hop from one ayah to the next — and from Bismillah into the
/// ayah it precedes — happens entirely off of [AudioPlayerEngine.onComplete]
/// events, with no UI action involved, so there is no gap for the user to
/// bridge between ayahs.
class AudioPlaybackService extends ChangeNotifier {
  /// The queue currently being driven. Not `final`: [switchQueue] — the
  /// reciter picker's own action — replaces it outright rather than
  /// mutating it in place, since a different reciter means a different
  /// audio directory entirely, not just a different position within the
  /// same one.
  AudioQueue queue;

  final AudioPlayerEngine engine;

  late final StreamSubscription<void> _completeSubscription;
  late final StreamSubscription<Duration> _positionSubscription;

  PlaybackState _state = PlaybackState.stopped;
  double _speed = 1.0;
  _LoadedClip? _loadedClip;

  /// Set for the lifetime of one [playOneAyah] call — non-null means "play a
  /// single ayah and stop, then call this", which is how Subac drives the
  /// service without the ordinary queue-advancing flow. Cleared the moment
  /// the clip ends (firing it), or by a [stop] (not firing it).
  void Function(Duration playedDuration)? _onSingleAyahEnded;

  bool _isCurrentAudioMissing = false;
  int? _publishedSurah;
  int? _publishedAyah;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  AudioPlaybackService({required this.queue, required this.engine}) {
    _completeSubscription = engine.onComplete.listen(
      (_) => unawaited(_onClipFinished()),
    );
    _positionSubscription = engine.positionStream.listen((position) {
      _position = position;
      notifyListeners();
    });
  }

  PlaybackState get state => _state;

  /// One of [supportedPlaybackSpeeds]. Re-applied to the engine after every
  /// load, so it survives the hop from one ayah's file to the next.
  double get speed => _speed;

  /// The ayah currently playing (or paused), or null before the first
  /// successful load — see the class doc for why this excludes Bismillah.
  int? get currentSurah => _publishedSurah;
  int? get currentAyah => _publishedAyah;

  /// How far into the currently loaded clip playback has reached. Zero
  /// while stopped or while nothing has finished loading yet.
  Duration get position => _position;

  /// The currently loaded clip's length, or [Duration.zero] if nothing is
  /// loaded or the engine could not determine it.
  Duration get duration => _duration;

  /// True when the current position's audio has not been downloaded — set
  /// right after a [play], [next], or [previous] that found nothing to
  /// load, cleared by the next successful one.
  bool get isCurrentAudioMissing => _isCurrentAudioMissing;

  /// From paused, this always restarts [queue]'s current position from the
  /// beginning rather than resuming the engine where it was left — both so a
  /// plain pause/play on the same ayah starts it over, and so a caller that
  /// moved [queue] while paused (`AudioDownloadController.playCurrentPage`
  /// jumping to the page now on screen) actually hears that new position
  /// instead of whatever clip is still sitting loaded in [engine].
  Future<void> play() async {
    switch (_state) {
      case PlaybackState.playing:
      case PlaybackState.preparing:
        return;
      case PlaybackState.paused:
      case PlaybackState.stopped:
        await _startAt(queue.currentSurah, queue.currentAyah);
    }
  }

  Future<void> pause() async {
    if (_state != PlaybackState.playing) return;
    await engine.pause();
    _setState(PlaybackState.paused);
  }

  /// Resumes a paused clip exactly where it stopped — unlike [play], which
  /// from paused deliberately restarts the current ayah from the top. Subac's
  /// pause/resume needs the clip (or its silent timer phase, handled by the
  /// caller) to continue rather than restart.
  Future<void> resume() async {
    if (_state != PlaybackState.paused) return;
    await engine.play();
    _setState(PlaybackState.playing);
  }

  Future<void> stop() async {
    _onSingleAyahEnded = null;
    await engine.stop();
    _loadedClip = null;
    _position = Duration.zero;
    _duration = Duration.zero;
    _setState(PlaybackState.stopped);
  }

  Future<void> next() async {
    queue.playNextAyah();
    if (queue.isOutOfBounds) {
      await stop();
      return;
    }
    await _startAt(queue.currentSurah, queue.currentAyah);
  }

  Future<void> previous() async {
    queue.playPreviousAyah();
    if (queue.isOutOfBounds) {
      await stop();
      return;
    }
    await _startAt(queue.currentSurah, queue.currentAyah);
  }

  Future<void> seek(Duration position) => engine.seek(position);

  /// Plays exactly [surah]/[ayah] once and then stops — no queue advance, no
  /// leading Bismillah. [onEnded] fires when the clip finishes on its own,
  /// with the length it turned out to be; it does not fire for a [stop], a
  /// [switchQueue], or a replacing [playOneAyah]/[play].
  ///
  /// Moves [queue]'s position to [surah]/[ayah] (like tapping that ayah
  /// would), so the ordinary playing-ayah highlight and the reader's
  /// page-follow track it for free. Nothing plays if that ayah's audio isn't
  /// downloaded — [isCurrentAudioMissing] is set and [onEnded] never fires,
  /// leaving the caller to notice and move on.
  Future<void> playOneAyah(
    int surah,
    int ayah, {
    required void Function(Duration playedDuration) onEnded,
  }) async {
    _onSingleAyahEnded = onEnded;
    queue.playAt(surah, ayah);
    _setState(PlaybackState.preparing);
    await _loadAyah();
    if (_isCurrentAudioMissing) _onSingleAyahEnded = null;
  }

  /// The length of [surah]/[ayah]'s downloaded audio without playing it or
  /// disturbing the current clip — null if it is not on disk. What Subac
  /// times its silent "your turn" phase from. See
  /// [AudioPlayerEngine.probeDuration].
  Future<Duration?> probeDuration(int surah, int ayah) {
    final path = queue.audioPathFor(surah, ayah);
    if (path == null) return Future<Duration?>.value();
    return engine.probeDuration(path);
  }

  /// Switches to [newQueue] — built for a newly chosen reciter — stopping
  /// whatever is currently loaded first, since it belongs to the reciter
  /// being left behind and cannot simply keep sounding under the new one.
  /// Nothing plays afterwards on its own: the same as picking a reciter
  /// never plays anything by itself in [next]/[previous]/[play], choosing
  /// one here only makes it the one a following [play] will use.
  Future<void> switchQueue(AudioQueue newQueue) async {
    await stop();
    queue = newQueue;
    notifyListeners();
  }

  /// Sets playback speed to one of [supportedPlaybackSpeeds] — any other
  /// value is a programming error, not user input to validate here, since
  /// only this app's own speed picker calls it.
  Future<void> setSpeed(double newSpeed) async {
    assert(supportedPlaybackSpeeds.contains(newSpeed));
    _speed = newSpeed;
    if (_state == PlaybackState.playing || _state == PlaybackState.paused) {
      await engine.setSpeed(newSpeed);
    }
    notifyListeners();
  }

  /// Starts (or restarts) playback at [surah]/[ayah] — [play] from stopped,
  /// [next], and [previous] all resolve to this after moving [queue].
  Future<void> _startAt(int surah, int ayah) async {
    assert(surah == queue.currentSurah && ayah == queue.currentAyah);
    await _loadCurrentPosition();
  }

  /// Loads whatever [queue]'s current position actually needs next: its
  /// Bismillah first if [AudioQueue.shouldPlayBismillah] and it has been
  /// downloaded, otherwise the ayah itself — implementing playback-flow
  /// steps 1-6 for the current position.
  Future<void> _loadCurrentPosition() async {
    _setState(PlaybackState.preparing);

    if (queue.shouldPlayBismillah) {
      final bismillahPath = queue.getBismillahAudioPath();
      if (bismillahPath != null) {
        await _load(bismillahPath, _LoadedClip.bismillah);
        return;
      }
      // Not downloaded: skip it rather than block or stream it, and fall
      // through to the ayah itself.
    }

    await _loadAyah();
  }

  /// Loads the ayah itself, unconditionally — what [_onClipFinished] calls
  /// once Bismillah has just finished, instead of going back through
  /// [_loadCurrentPosition]: [queue]'s position hasn't moved since Bismillah
  /// started, so [AudioQueue.shouldPlayBismillah] would still say yes and
  /// loop Bismillah forever rather than ever reaching the ayah it precedes.
  Future<void> _loadAyah() async {
    final ayahPath = queue.getAudioPath();
    if (ayahPath == null) {
      _isCurrentAudioMissing = true;
      _loadedClip = null;
      _setState(PlaybackState.stopped);
      return;
    }

    _isCurrentAudioMissing = false;
    // Published before [_load] rather than after: [_load] is what flips the
    // state to [PlaybackState.playing], and everything that paints the
    // playing-ayah highlight keys off (state == playing) + currentAyah
    // together — so the very first status that reads "playing" has to already
    // carry this ayah, not still the previous one for a notify or two. The
    // file is known to exist by here (the null check above), so this ayah is
    // about to start sounding.
    _publishedSurah = queue.currentSurah;
    _publishedAyah = queue.currentAyah;
    await _load(ayahPath, _LoadedClip.ayah);
    notifyListeners();
  }

  Future<void> _load(String path, _LoadedClip clip) async {
    _position = Duration.zero;
    _duration = await engine.load(path) ?? Duration.zero;
    // Re-applied on every load — see [speed]'s doc comment.
    await engine.setSpeed(_speed);
    await engine.play();
    _loadedClip = clip;
    _setState(PlaybackState.playing);
  }

  /// Reacts to the engine finishing whatever it just [_load]ed on its own —
  /// never called for a [stop] or an in-progress [_load] replacing it.
  Future<void> _onClipFinished() async {
    // A completion event for a clip that has already been wound down — a
    // Subac single-ayah clip whose `onEnded` has fired, or anything after a
    // `stop()` — must not fall through to `queue.playNextAyah()` below and
    // set the ordinary queue playing again. The engine already de-dupes
    // `just_audio`'s repeated `completed` events; this is the backstop for a
    // late one arriving after the state machine has already moved on.
    if (_loadedClip == null) return;

    if (_loadedClip == _LoadedClip.bismillah) {
      // The ayah it precedes, same position, no queue advance — see
      // [_loadAyah]'s doc comment for why this skips [_loadCurrentPosition].
      _setState(PlaybackState.preparing);
      await _loadAyah();
      return;
    }

    final singleEnded = _onSingleAyahEnded;
    if (singleEnded != null) {
      // A [playOneAyah] clip just finished: stop here rather than advancing
      // the queue, and hand back how long it turned out to be so Subac can
      // scale its next phase off a real, measured length.
      _onSingleAyahEnded = null;
      final playedDuration = _duration;
      _loadedClip = null;
      _position = Duration.zero;
      _setState(PlaybackState.stopped);
      singleEnded(playedDuration);
      return;
    }

    queue.playNextAyah();
    if (queue.isOutOfBounds) {
      await stop();
      return;
    }
    await _loadCurrentPosition();
  }

  void _setState(PlaybackState newState) {
    if (_state == newState) return;
    _state = newState;
    notifyListeners();
  }

  /// Releases the engine and stops listening to it. [dispose] can't be this
  /// — `ChangeNotifier.dispose` is synchronous — so callers await this
  /// before the service itself is discarded.
  Future<void> close() async {
    await _completeSubscription.cancel();
    await _positionSubscription.cancel();
    await engine.dispose();
    dispose();
  }
}
