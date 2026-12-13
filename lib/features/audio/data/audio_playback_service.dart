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

/// See [AudioPlaybackService._run].
typedef _Run = ({
  Duration clipStart,
  Duration clipEnd,
  Duration ayahStart,
  Duration ayahEnd,
});

/// Drives one [AudioPlayerEngine] off of one [AudioQueue], turning "what's
/// the current local file" into continuous ayah-by-ayah playback.
///
/// A `ChangeNotifier`, in the same shape as `DownloadManager`: it owns its
/// own state and the UI observes it, rather than being wrapped in a separate
/// presentation-layer provider. [state] tracks Stopped/Preparing/Playing/
/// Paused; [currentSurah]/[currentAyah] are published as soon as playback
/// begins preparing ([beginPreparing]) so the reader can turn to the ayah
/// while its audio is still downloading, and again when the ayah itself
/// starts, matching step 6 of the playback flow this class implements.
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

  /// Moved on by every load and by everything that calls one off ([stop],
  /// [beginPreparing]). A load notes it when it starts and reads it again
  /// once the engine has the file: a different number means the listener
  /// stopped, or chose something else, while the file was loading, and this
  /// load must not start sounding. Without it a Stop pressed in the hop
  /// between two ayahs was followed by the next ayah playing anyway.
  int _loadGeneration = 0;

  /// The [_loadGeneration] of the load now waiting on the engine, or null.
  int? _loadInFlight;

  /// A [pause] that arrived while a clip was still loading: the clip is left
  /// paused once loaded instead of being started.
  bool _pauseWhenLoaded = false;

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

  /// Whether what is loaded is a *clip* of a longer file — tafsir, where one
  /// downloaded file holds a whole hizb and each ayah is a span inside it.
  /// False for ordinary per-ayah recitation, whose file boundaries already are
  /// the ayah's.
  ///
  /// The engine is what enforces the span (see [AudioPlayerEngine.setClip]), so
  /// while this is set the position and duration it reports are already the
  /// ayah's own and need no adjusting here; this only records that a finished
  /// clip means "this ayah's tafsir ended", not "this file ran out".
  bool _isSegment = false;

  /// Who is speaking the tafsir currently loaded, published for the player's
  /// name label — the recitation reciter it would otherwise show is not the
  /// voice being heard. Null whenever [_isSegment] is false.
  String? _segmentReciterName;

  /// What [_loadedPath] holds, so a segment in a file that is already loaded
  /// seeks instead of reloading it.
  String? _loadedPath;

  /// Fired when a segment reaches its end on its own, for the caller to decide
  /// what follows (the next ayah's tafsir, usually). Cleared — without firing —
  /// by [stop], which is what makes Stop cancel automatic continuation.
  void Function()? _onSegmentEnded;

  /// Set while a gapless reciter's surah file is playing as one run (see
  /// [AudioQueue.continuousEndFor]): the loaded clip spans several ayahs, so
  /// the player never stops between them, and [_onPosition] moves the queue
  /// on as each ayah's end goes by instead of waiting for a completion.
  ///
  /// All four are in the surah file's own time: where the loaded clip starts
  /// and ends, and where the ayah being heard starts and ends. [position] and
  /// [duration] are still published as that ayah's own, the same as for a
  /// clip of exactly one ayah.
  _Run? _run;

  AudioPlaybackService({required this.queue, required this.engine}) {
    _completeSubscription = engine.onComplete.listen(
      (_) => unawaited(_onClipFinished()),
    );
    _positionSubscription = engine.positionStream.listen(_onPosition);
  }

  void _onPosition(Duration position) {
    var run = _run;
    if (run == null) {
      _position = position;
      notifyListeners();
      return;
    }
    final inFile = run.clipStart + position;
    // Paused or preparing, nothing is moving on: only a run that is sounding
    // passes from one ayah into the next.
    while (run != null &&
        _state == PlaybackState.playing &&
        inFile >= run.ayahEnd &&
        run.ayahEnd < run.clipEnd) {
      _advanceRun(run);
      run = _run;
    }
    // Null when the queue went somewhere the run does not, and a reload of
    // that position is already under way.
    if (run == null) return;
    final intoAyah = inFile - run.ayahStart;
    _position = intoAyah < Duration.zero ? Duration.zero : intoAyah;
    notifyListeners();
  }

  /// Moves [queue] past the ayah [run] is on, as reaching its end in a
  /// one-ayah clip would, and — when that lands on the next ayah of the same
  /// loaded file — publishes it without touching the player, which is what
  /// keeps the recitation gapless.
  ///
  /// Anywhere else (a repeat or a range chosen mid-run) the run is dropped
  /// and that position loaded the ordinary way, and this returns false. With
  /// [reload] false the caller takes it from there instead — the run's own
  /// completion does.
  bool _advanceRun(_Run run, {bool reload = true}) {
    final surah = queue.currentSurah;
    final ayah = queue.currentAyah;
    queue.playNextAyah();
    final onToNext =
        !queue.isOutOfBounds &&
        queue.currentSurah == surah &&
        queue.currentAyah == ayah + 1;
    final clip = onToNext ? queue.clipFor(surah, ayah + 1) : null;
    final start = clip?.start;
    final end = clip?.end;
    if (clip == null ||
        clip.path != _loadedPath ||
        start == null ||
        end == null ||
        end > run.clipEnd) {
      _run = null;
      if (reload) {
        // Disowned first: the run's clip is still sounding, and its
        // completion arriving before the reload lands must not move the
        // queue on a second time (see [_onClipFinished]'s first check).
        _loadedClip = null;
        unawaited(queue.isOutOfBounds ? stop() : _loadCurrentPosition());
      }
      return false;
    }
    _run = (
      clipStart: run.clipStart,
      clipEnd: run.clipEnd,
      ayahStart: start,
      ayahEnd: end,
    );
    _duration = end - start;
    _publishedSurah = surah;
    _publishedAyah = ayah + 1;
    return true;
  }

  PlaybackState get state => _state;

  /// One of [supportedPlaybackSpeeds]. Re-applied to the engine after every
  /// load, so it survives the hop from one ayah's file to the next.
  double get speed => _speed;

  /// The ayah currently playing, paused or being prepared, or null before
  /// the first one — see the class doc for when it is published.
  int? get currentSurah => _publishedSurah;
  int? get currentAyah => _publishedAyah;

  /// How far into the currently loaded clip playback has reached. Zero
  /// while stopped or while nothing has finished loading yet.
  ///
  /// While a tafsir segment is playing this is the offset within that ayah,
  /// not within the hizb file carrying it — the engine clips the file, so the
  /// position it reports is already the ayah's own.
  Duration get position => _position;

  /// The currently loaded clip's length, or [Duration.zero] if nothing is
  /// loaded or the engine could not determine it — the ayah's own length while
  /// a tafsir segment is playing, not the whole file's.
  Duration get duration => _duration;

  /// Whether a clipped segment of a longer file is what is currently loaded.
  bool get isPlayingSegment => _isSegment;

  /// Whether a [playOneAyah] clip owns the player (Subac / Macalin), rather
  /// than the ordinary run through the queue.
  bool get isPlayingSingleAyah => _onSingleAyahEnded != null;

  /// The tafsir reciter currently being heard, or null during ordinary
  /// recitation — see [_segmentReciterName].
  String? get tafsirReciterName => _segmentReciterName;

  /// True when the current position's audio has not been downloaded — set
  /// right after a [play], [next], or [previous] that found nothing to
  /// load, cleared by the next successful one.
  bool get isCurrentAudioMissing => _isCurrentAudioMissing;

  /// From paused, this resumes the engine exactly where it was left when
  /// [queue] still sits on the ayah that is paused and loaded — the plain
  /// pause/play the reader bar and the notification do. It restarts
  /// [queue]'s current position from the beginning only when that is no
  /// longer the loaded clip: a caller that moved [queue] while paused
  /// (`AudioDownloadController.playCurrentPage` jumping to the page now on
  /// screen) hears that new position, not whatever still sits in [engine].
  /// A paused [playOneAyah] clip (Subac) also restarts, as before — Subac
  /// calls [resume] itself when it means to continue.
  Future<void> play() async {
    switch (_state) {
      case PlaybackState.playing:
      case PlaybackState.preparing:
        return;
      case PlaybackState.paused when _isSegment:
        // A paused tafsir segment resumes where it stopped. Restarting from
        // [queue] would replace it with *recitation* of the queue's ayah — a
        // different reciter, and a different recording altogether.
        await resume();
      case PlaybackState.paused when _isPausedOnQueuePosition:
        await resume();
      case PlaybackState.paused:
      case PlaybackState.stopped:
        await _startAt(queue.currentSurah, queue.currentAyah);
    }
  }

  /// Whether the clip paused in [engine] is still [queue]'s own current
  /// ayah, so [play] can carry it on in place instead of reloading it.
  bool get _isPausedOnQueuePosition =>
      _loadedClip == _LoadedClip.ayah &&
      _onSingleAyahEnded == null &&
      !queue.isOutOfBounds &&
      _publishedSurah == queue.currentSurah &&
      _publishedAyah == queue.currentAyah;

  Future<void> pause() async {
    if (_state == PlaybackState.preparing && _loadInFlight == _loadGeneration) {
      // Pressed in the hop to the next ayah: nothing is sounding yet to
      // pause, and ignoring it would let that ayah start regardless.
      _pauseWhenLoaded = true;
      return;
    }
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
    await _unload();
    _setState(PlaybackState.stopped);
  }

  /// Everything [stop] does short of publishing the stopped state.
  Future<void> _unload() async {
    _cancelLoad();
    _onSingleAyahEnded = null;
    // Dropped before the engine call, not after: a completion event already in
    // flight must not be read as the segment reaching its end and start the
    // next ayah of a session the listener has just stopped.
    _clearSegment();
    await engine.stop();
    _loadedClip = null;
    _loadedPath = null;
    _position = Duration.zero;
    _duration = Duration.zero;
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

  /// Seeks the current clip.
  ///
  /// While a tafsir segment is playing, [position] is an offset within that
  /// ayah and the engine's own clip is what keeps a seek from spilling into the
  /// neighbouring ayah — this only clamps to the clip's ends so a Fast-forward
  /// near the end lands on its last moment.
  Future<void> seek(Duration position) {
    final run = _run;
    if (run != null) {
      // [position] is into the ayah being heard; the engine's is into the
      // run's clip, which began at an earlier ayah.
      return engine.seek(run.ayahStart - run.clipStart + position);
    }
    if (!_isSegment) return engine.seek(position);
    final target = position < Duration.zero ? Duration.zero : position;
    return engine.seek(
      _duration > Duration.zero && target > _duration ? _duration : target,
    );
  }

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
    // A leftover tafsir segment would otherwise clamp this clip's position and
    // cut it short — see [_loadCurrentPosition], which [playOneAyah] skips.
    _clearSegment();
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
    final clip = queue.clipFor(surah, ayah);
    if (clip == null) return Future<Duration?>.value();
    final (:path, :start, :end) = clip;
    // A gapless ayah's length is its timing; the file is the whole surah.
    if (start != null && end != null) return Future.value(end - start);
    return engine.probeDuration(path);
  }

  /// Switches to [newQueue] — built for a newly chosen reciter — stopping
  /// whatever is currently loaded first, since it belongs to the reciter
  /// being left behind and cannot simply keep sounding under the new one.
  /// Nothing plays afterwards on its own: the same as picking a reciter
  /// never plays anything by itself in [next]/[previous]/[play], choosing
  /// one here only makes it the one a following [play] will use.
  ///
  /// With [keepSessionOpen], a session that is live (playing, paused or
  /// preparing) goes straight to preparing at the ayah being heard, never
  /// through stopped, so the player stays up while the caller starts the new
  /// reciter there (see `AudioDownloadController.switchReciter`).
  Future<void> switchQueue(
    AudioQueue newQueue, {
    bool keepSessionOpen = false,
  }) async {
    final surah = _publishedSurah;
    final ayah = _publishedAyah;
    final carryOn =
        keepSessionOpen &&
        _state != PlaybackState.stopped &&
        surah != null &&
        ayah != null;
    await _unload();
    newQueue.rangeFirst = queue.rangeFirst;
    newQueue.rangeLast = queue.rangeLast;
    queue = newQueue;
    if (carryOn) {
      beginPreparing(surah: surah, ayah: ayah);
      return;
    }
    _setState(PlaybackState.stopped);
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

  /// Plays `[start, end]` of the already-downloaded file at [path] as
  /// [surah]/[ayah], then stops and calls [onEnded].
  ///
  /// The tafsir entry point. It drives the same [engine] as recitation rather
  /// than a player of its own, which is also what makes the two mutually
  /// exclusive for free: starting an ayah's tafsir replaces whatever was
  /// sounding, and the reader's existing transport, progress and playing-ayah
  /// highlight all keep working because they read this service either way.
  ///
  /// [queue] is deliberately *not* moved: the queue addresses one reciter's
  /// per-ayah recitation files, and a tafsir file belongs to neither. The ayah
  /// is published straight to [currentSurah]/[currentAyah] instead, which is
  /// what the UI actually renders.
  ///
  /// Reuses the loaded file when [path] is already what is loaded — the common
  /// case, since one file covers a whole hizb — so continuing to the next ayah
  /// inside it is a seek, with no reload and no gap.
  ///
  /// [onEnded] fires when the segment plays out on its own. It does not fire
  /// for a [stop], a [switchQueue], or another [playSegment]/[play] replacing
  /// it — so cancelling automatic continuation is exactly what stopping does.
  ///
  /// A null [end] plays to the end of the file — a tafsir recorded one file
  /// per ayah, whose length nothing has measured in advance.
  Future<void> playSegment({
    required String path,
    required int surah,
    required int ayah,
    required Duration start,
    required Duration? end,
    required void Function() onEnded,
    String? reciterName,
  }) async {
    assert(end == null || start < end);
    _onSingleAyahEnded = null;
    _run = null;
    _onSegmentEnded = onEnded;
    _isSegment = true;
    _segmentReciterName = reciterName;
    _isCurrentAudioMissing = false;
    _publishedSurah = surah;
    _publishedAyah = ayah;
    _setState(PlaybackState.preparing);
    final generation = _beginLoad();

    if (_loadedPath != path) {
      await engine.load(path);
      _loadedPath = path;
    }
    // The engine holds the span from here: it plays `[start, end]` and reports
    // that as the whole of what is loaded, so it ends the ayah itself — to the
    // sample, with nothing above it watching the clock.
    _duration =
        await engine.setClip(start: start, end: end) ??
        (end == null ? Duration.zero : end - start);
    _position = Duration.zero;
    await engine.setSpeed(_speed);
    if (!await _startLoaded(generation, _LoadedClip.ayah)) return;
    notifyListeners();
  }

  int _beginLoad() {
    _pauseWhenLoaded = false;
    return _loadInFlight = ++_loadGeneration;
  }

  /// Calls off whatever load is waiting on the engine — see [_loadGeneration].
  void _cancelLoad() {
    _loadGeneration++;
    _loadInFlight = null;
    _pauseWhenLoaded = false;
  }

  /// Starts the clip the load numbered [generation] has just handed the
  /// engine, and returns whether it still owned the player. It does not when
  /// a [stop] or a newer load came in meanwhile — nothing is started then —
  /// and a [pause] that came in meanwhile leaves the clip loaded but paused.
  Future<bool> _startLoaded(int generation, _LoadedClip clip) async {
    if (generation != _loadGeneration) {
      if (_state == PlaybackState.stopped) {
        // The engine was stopped under this load: nothing it left is loaded.
        _loadedPath = null;
        _duration = Duration.zero;
      }
      return false;
    }
    _loadInFlight = null;
    _loadedClip = clip;
    if (_pauseWhenLoaded) {
      _pauseWhenLoaded = false;
      _setState(PlaybackState.paused);
      return true;
    }
    await engine.play();
    _setState(PlaybackState.playing);
    return true;
  }

  /// Marks playback as [PlaybackState.preparing] while a caller gets ready what
  /// it is about to play — a tafsir file downloading, which can take a minute.
  ///
  /// Preparing is what the reader already treats as a live session: its
  /// controls come up and stay up rather than timing out. Without this the
  /// state would read stopped for the whole download, and the controls would
  /// only appear once the audio itself started. The caller follows with
  /// [playSegment], or ends the wait with [stop].
  ///
  /// [surah]/[ayah] is the ayah being prepared, published straight away: the
  /// reader turns its page to follow whatever ayah is reported while playback
  /// is preparing or playing, and without it that would still be the *last*
  /// ayah played — often on another page — for the whole download.
  ///
  /// A clip still loaded from before is silenced and disowned: it belongs to
  /// the ayah being left, and its completion arriving mid-download would
  /// otherwise advance the queue and start playing past [surah]/[ayah] — or,
  /// with no range, carry on from the old position — overriding the ayah the
  /// reader just chose.
  void beginPreparing({required int surah, required int ayah}) {
    _cancelLoad();
    if (_loadedClip != null) {
      _loadedClip = null;
      _onSingleAyahEnded = null;
      _clearSegment();
      // Paused, not stopped: the caller stops before it plays, and a stop in
      // flight here could cut off a load it issues right after.
      unawaited(engine.pause());
    }
    _isCurrentAudioMissing = false;
    _publishedSurah = surah;
    _publishedAyah = ayah;
    _setState(PlaybackState.preparing);
    // Notified even when the state was already preparing (Next pressed during a
    // download), so the new ayah is published either way.
    notifyListeners();
  }

  /// Winds the current segment down once its end is reached and hands control
  /// back to whoever started it.
  ///
  /// Pauses rather than stops the engine: the file stays loaded, so a
  /// continuation into the next ayah of the same file is a seek away. State
  /// goes to stopped all the same — nothing is sounding — and is what a
  /// continuation immediately replaces with preparing/playing.
  Future<void> _onSegmentFinished() async {
    final ended = _onSegmentEnded;
    _clearSegment();
    await engine.pause();
    _position = Duration.zero;
    _loadedClip = null;
    _setState(PlaybackState.stopped);
    ended?.call();
  }

  void _clearSegment() {
    // Everywhere a segment's bounds are dropped, so is a run's: both belong to
    // the clip being replaced.
    _run = null;
    _isSegment = false;
    _segmentReciterName = null;
    _onSegmentEnded = null;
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
    // Recitation and tafsir share one engine: whatever segment bounds were in
    // force belong to the clip being replaced, not to this one.
    _clearSegment();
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
    final clip = queue.clipFor(
      queue.currentSurah,
      queue.currentAyah,
      withLeadIn: queue.shouldPlayBismillah,
    );
    if (clip == null) {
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
    final (:path, :start, :end) = clip;
    if (start != null && end != null) {
      // A Subac single ayah stops at its own end; anything else runs on
      // through the surah file for as long as the queue would follow it.
      final runEnd = _onSingleAyahEnded == null
          ? queue.continuousEndFor(queue.currentSurah, queue.currentAyah)
          : null;
      await _loadSpan(path, start, end, runEnd: runEnd);
    } else {
      await _load(path, _LoadedClip.ayah);
    }
    notifyListeners();
  }

  /// [_load] for a gapless reciter's ayah: `[start, end]` of the surah file
  /// at [path]. The file is only loaded when it is not already — moving on to
  /// the next ayah of the same surah is a new clip on the loaded file.
  ///
  /// With a [runEnd] past [end], the clip goes on to [runEnd] instead and
  /// plays as a run (see [_run]): the following ayahs are heard with no stop
  /// between them, and the queue moves on as each one's end goes by. Without
  /// one, the engine's clip is what ends the ayah, reported as an ordinary
  /// completion, so the queue advances exactly as it does between ayah files.
  Future<void> _loadSpan(
    String path,
    Duration start,
    Duration end, {
    Duration? runEnd,
  }) async {
    _run = null;
    final generation = _beginLoad();
    if (_loadedPath != path) {
      await engine.load(path);
      _loadedPath = path;
    }
    _position = Duration.zero;
    if (runEnd != null && runEnd > end) {
      await engine.setClip(start: start, end: runEnd);
      _duration = end - start;
      _run = (
        clipStart: start,
        clipEnd: runEnd,
        ayahStart: start,
        ayahEnd: end,
      );
    } else {
      _duration = await engine.setClip(start: start, end: end) ?? end - start;
    }
    await engine.setSpeed(_speed);
    await _startLoaded(generation, _LoadedClip.ayah);
  }

  Future<void> _load(String path, _LoadedClip clip) async {
    _run = null;
    final generation = _beginLoad();
    _loadedPath = path;
    _position = Duration.zero;
    _duration = await engine.load(path) ?? Duration.zero;
    // Re-applied on every load — see [speed]'s doc comment.
    await engine.setSpeed(_speed);
    await _startLoaded(generation, clip);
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

    // A clip reaching its end is reported as the loaded source completing —
    // which for tafsir means this ayah ended, not that the file ran out.
    if (_isSegment) {
      await _onSegmentFinished();
      return;
    }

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

    // A run ends at its last ayah's end. Should the last position tick have
    // come before an ayah boundary or two, catch the queue up to that last
    // ayah first, so the advance below moves past the run, not into it.
    var run = _run;
    var queueMoved = false;
    while (run != null && run.ayahEnd < run.clipEnd) {
      if (!_advanceRun(run, reload: false)) {
        // It already moved the queue, just not along the run.
        queueMoved = true;
        break;
      }
      run = _run;
    }
    _run = null;

    if (!queueMoved) queue.playNextAyah();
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
