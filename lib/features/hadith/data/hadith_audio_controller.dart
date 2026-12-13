import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/audio/audio_format_policy.dart';
import '../../audio/data/playback_state_repository.dart';
import '../../audio/data/tafsir_audio_store.dart';
import '../../audio/data/tafsir_playback_controller.dart';
import '../../audio/domain/audio_player_engine.dart';
import '../../audio/domain/playback_speed.dart';
import '../../audio/domain/playback_state.dart';
import '../../settings/domain/preference_keys.dart';
import '../domain/hadith.dart';
import '../domain/hadith_book.dart';
import 'hadith_audio_config.dart';
import 'hadith_tafsir_config.dart';
import 'hadith_tafsir_timings.dart';

/// Where a hadith's recording stands.
enum HadithAudioPhase {
  /// Nothing is loaded, or what was loaded has finished or given way to
  /// recitation. [HadithAudioController.track] may still name the last hadith
  /// played, so Play picks it back up.
  idle,

  /// The file is being fetched from the server.
  loading,

  playing,
  paused,

  /// The file could not be fetched or played — see
  /// [HadithAudioController.failure].
  failed,
}

/// One hadith's recording: which book, which hadith.
@immutable
class HadithAudioTrack {
  final HadithBook book;
  final Hadith hadith;

  /// Whether this is the hadith's explanation, heard from the recorded
  /// lessons (see [HadithTafsirTimings]), rather than its own recording.
  final bool explanation;

  const HadithAudioTrack(this.book, this.hadith, {this.explanation = false});

  /// The hadith's own number, as the reader shows it.
  int get number => hadith.hadithNumber!;

  /// The number its file is stored under — [number] for most books, another
  /// edition's count for some (see [HadithAudioConfig.sources]). Never null
  /// for a track that was started (see [HadithAudioController.canPlay]).
  int get fileNumber => HadithAudioConfig.fileNumberOf(book.slug, hadith)!;

  bool isFor(Hadith other) => other.id == hadith.id;

  @override
  bool operator ==(Object other) =>
      other is HadithAudioTrack &&
      other.hadith.id == hadith.id &&
      other.explanation == explanation;

  @override
  int get hashCode => Object.hash(hadith.id, explanation);
}

/// A run of the reader's hadiths to play through, as the Mushaf player's
/// ayah range: [hadiths] is the reader's list, [first] and [last] index into
/// it. The set plays [setRepeat] times
/// ([HadithAudioController.infiniteRepeat] for ever); with [onlyRange] off,
/// playback then carries on past [last] to the end of the list.
@immutable
class HadithAudioRange {
  final HadithBook book;
  final List<Hadith> hadiths;
  final int first;
  final int last;
  final int setRepeat;
  final bool onlyRange;

  /// Whether the hadiths' explanations play — see
  /// [HadithAudioTrack.explanation].
  final bool explanation;

  const HadithAudioRange({
    required this.book,
    required this.hadiths,
    required this.first,
    required this.last,
    this.setRepeat = 1,
    this.onlyRange = true,
    this.explanation = false,
  });
}

/// Plays the recording of one hadith at a time, fetched from the project's
/// server (see [HadithAudioConfig]).
///
/// App-wide, like `AudioPlaybackService`: created once at startup and never
/// owned by a screen, so leaving the reader — or the app — does not end what
/// is playing. `QuranAudioHandler` publishes it to the system media
/// notification while it [isActive] and routes the notification's buttons,
/// headset buttons, and interruptions (a call, headphones pulled out) here.
///
/// Its own [AudioPlayerEngine], not recitation's: the Qur'an reader's player,
/// highlight and page-follow all read that engine's state, and a hadith must
/// never show up there as an ayah. The two still never sound together —
/// starting a hadith pauses recitation and tafsir, and recitation starting
/// (from the reader, the notification, anywhere) makes the hadith give way.
///
/// Each file is fetched whole into a cache folder before it plays, through the
/// same [TafsirAudioStore] tafsir uses: a missing recording comes back as a
/// plain 404 ([TafsirDownloadFailure.notOnServer]) instead of an opaque player
/// error, seeking is exact, and playing it again needs no network.
///
/// With `explanation` a hadith's explanation plays instead: the stretch of a
/// recorded lesson [HadithTafsirTimings] gives, as a clip of that lesson's
/// file. Everything else — the bar, the notification, next and previous —
/// is the same.
class HadithAudioController extends ChangeNotifier {
  HadithAudioController({
    required AudioPlayerEngine engine,
    required Directory cacheDirectory,
    PlaybackStateRepository? recitation,
    TafsirPlaybackController? tafsir,
    http.Client? client,
    HadithAudioConfig? config,
    HadithTafsirTimings? explanations,
    HadithTafsirConfig? explanationConfig,
    SharedPreferences? prefs,
  }) : _engine = engine,
       _cacheDirectory = cacheDirectory,
       _recitation = recitation,
       _tafsir = tafsir,
       _client = client ?? http.Client(),
       _config = config ?? HadithAudioConfig.dev,
       _explanations = explanations,
       _explanationConfig = explanationConfig ?? HadithTafsirConfig.dev,
       _prefs = prefs {
    // The speed and Repeat last chosen, so a new session plays as the last
    // one was left — as recitation keeps its own across hadith and ayah.
    final savedSpeed = prefs?.getDouble(PreferenceKeys.hadithAudioSpeed);
    if (savedSpeed != null && speeds.contains(savedSpeed)) _speed = savedSpeed;
    final savedRepeat = prefs?.getInt(PreferenceKeys.hadithAudioRepeat);
    if (savedRepeat != null &&
        (savedRepeat == infiniteRepeat || savedRepeat >= 1)) {
      _eachRepeat = savedRepeat;
    }
    _completeSubscription = _engine.onComplete.listen((_) => _onCompleted());
    _positionSubscription = _engine.positionStream.listen((position) {
      if (_loadedTrack == null) return;
      _position = position;
      notifyListeners();
    });
    _recitation?.addListener(_onRecitationChanged);
    // Timings landing after startup bring up the reader's button.
    _explanations?.addListener(notifyListeners);
  }

  final AudioPlayerEngine _engine;
  final Directory _cacheDirectory;
  final PlaybackStateRepository? _recitation;
  final TafsirPlaybackController? _tafsir;
  final http.Client _client;
  final HadithAudioConfig _config;
  final HadithTafsirTimings? _explanations;
  final HadithTafsirConfig _explanationConfig;
  final SharedPreferences? _prefs;

  /// The reader's list the playing hadith belongs to, in reading order — what
  /// playback carries on through once a hadith has played its [eachRepeat]
  /// times, as recitation carries on to the next ayah, until Stop. Null for
  /// a hadith played on its own.
  List<Hadith>? _playlist;
  HadithBook? _playlistBook;

  late final StreamSubscription<void> _completeSubscription;
  late final StreamSubscription<Duration> _positionSubscription;

  /// One store per book, keyed by its server folder, each over that folder
  /// and a cache folder of the same name.
  final Map<String, TafsirAudioStore> _stores = {};

  /// The playback speeds the bar cycles through, in order.
  static const List<double> speeds = supportedPlaybackSpeeds;

  /// A repeat count meaning "for ever" — recitation's own value, so the
  /// shared Repeat button and range sheet read it the same.
  static const int infiniteRepeat = PlaybackStateRepository.infiniteAyahRepeat;

  int _eachRepeat = 1;

  /// How many times each hadith plays before moving on — the Repeat button.
  int get eachRepeat => _eachRepeat;

  /// Plays of the loaded hadith finished so far, against [eachRepeat].
  int _playsOfTrack = 0;

  HadithAudioRange? _range;

  /// The range being played through, or null.
  HadithAudioRange? get range => _range;

  /// Times the whole range has played, against its `setRepeat`.
  int _playsOfRange = 0;

  void setEachRepeat(int count) {
    if (count == _eachRepeat) return;
    _eachRepeat = count;
    notifyListeners();
    unawaited(_prefs?.setInt(PreferenceKeys.hadithAudioRepeat, count));
  }

  /// Plays [range] from its first recorded hadith, replacing any range set.
  Future<void> playRange(HadithAudioRange range) async {
    _range = range;
    _playsOfRange = 0;
    _playlist = range.hadiths;
    _playlistBook = range.book;
    final start = _playableIn(range, range.first - 1, range.last);
    if (start == null) {
      notifyListeners();
      return;
    }
    await _start(
      HadithAudioTrack(
        range.book,
        range.hadiths[start],
        explanation: range.explanation,
      ),
      range.hadiths.skip(start + 1),
    );
  }

  /// Drops the range: each hadith plays on its own again.
  void clearRange() {
    if (_range == null) return;
    _range = null;
    notifyListeners();
  }

  /// The first hadith of [range]'s list after index [after], up to [last],
  /// that has a recording — or null. Hadiths explained together with
  /// [played], the one just heard, are passed over.
  int? _playableIn(
    HadithAudioRange range,
    int after,
    int last, {
    HadithAudioTrack? played,
  }) {
    final hadiths = range.hadiths;
    for (var i = after + 1; i <= last && i < hadiths.length; i++) {
      if (i < 0) continue;
      final track = HadithAudioTrack(
        range.book,
        hadiths[i],
        explanation: range.explanation,
      );
      if (_hasAudio(track) && !_sameClips(track, played)) return i;
    }
    return null;
  }

  bool _hasAudio(HadithAudioTrack track) => track.explanation
      ? canExplain(track.book, track.hadith)
      : canPlay(track.book, track.hadith);

  List<HadithTafsirClip> _clipsOf(HadithAudioTrack track) =>
      _explanations?.clipsFor(track.book, track.hadith) ?? const [];

  /// Whether [a] and [b] are hadiths explained together, in the very same
  /// stretch of a lesson — going from one on to the other would only play it
  /// over again.
  bool _sameClips(HadithAudioTrack a, HadithAudioTrack? b) =>
      b != null &&
      a.explanation &&
      b.explanation &&
      a != b &&
      listEquals(_clipsOf(a), _clipsOf(b));

  /// Whether the range set governs [track] — it is one of the range's list.
  /// A hadith played from elsewhere just carries on through its own list.
  bool _rangeGoverns(HadithAudioTrack track) {
    final range = _range;
    return range != null &&
        range.book.id == track.book.id &&
        range.explanation == track.explanation &&
        range.hadiths.any((h) => h.id == track.hadith.id);
  }

  /// The index in [_playlist] of [track], or -1 (also with no playlist, or
  /// one of another book).
  int _indexInPlaylist(HadithAudioTrack? track) {
    final list = _playlist;
    if (list == null || track == null) return -1;
    if (_playlistBook?.id != track.book.id) return -1;
    return list.indexWhere((h) => h.id == track.hadith.id);
  }

  /// The recorded hadith [step] places on from [track] in its list — the
  /// next (1) or the previous (-1) — or null at either end.
  int? _neighbourInPlaylist(HadithAudioTrack? track, int step) {
    final list = _playlist;
    final book = _playlistBook;
    final index = _indexInPlaylist(track);
    if (track == null || list == null || book == null || index < 0) return null;
    for (var i = index + step; i >= 0 && i < list.length; i += step) {
      final other = HadithAudioTrack(
        book,
        list[i],
        explanation: track.explanation,
      );
      if (_hasAudio(other) && !_sameClips(other, track)) return i;
    }
    return null;
  }

  /// Whether there is a recorded hadith after / before the one held, for the
  /// player's and the notification's next and previous.
  bool get hasNext => _neighbourInPlaylist(_track, 1) != null;
  bool get hasPrevious => _neighbourInPlaylist(_track, -1) != null;

  /// Skips to the next recorded hadith of the list, as recitation's Next
  /// skips to the next ayah — the reader follows it. A no-op at the end.
  Future<void> next() => _skip(1);

  /// Skips back to the previous recorded hadith of the list.
  Future<void> previous() => _skip(-1);

  Future<void> _skip(int step) async {
    final target = _neighbourInPlaylist(_track, step);
    if (target == null) return;
    final list = _playlist!;
    await _start(
      HadithAudioTrack(
        _playlistBook!,
        list[target],
        explanation: _track!.explanation,
      ),
      list.skip(target + 1),
    );
  }

  /// What plays once the loaded hadith has played its [eachRepeat] times:
  /// the next one in the range, the range again, or — with `onlyRange` off —
  /// the rest of the list. Null when playback is over.
  int? _nextInRange() {
    final range = _range;
    final current = _loadedTrack;
    if (range == null || current == null) return null;
    if (range.book.id != current.book.id) return null;
    if (range.explanation != current.explanation) return null;
    final list = range.hadiths;
    final index = list.indexWhere((h) => h.id == current.hadith.id);
    if (index < 0) return null;
    if (index >= range.first && index <= range.last) {
      final next = _playableIn(range, index, range.last, played: current);
      if (next != null) return next;
      _playsOfRange++;
      if (range.setRepeat == infiniteRepeat ||
          _playsOfRange < range.setRepeat) {
        return _playableIn(range, range.first - 1, range.last);
      }
    } else if (index < range.first) {
      return null;
    }
    if (range.onlyRange) return null;
    return _playableIn(range, index, list.length - 1, played: current);
  }

  /// How far the bar's and the notification's rewind steps back — the same
  /// 10 s as recitation's (`PlaybackStateRepository.seekStep`).
  static const Duration rewindStep = Duration(seconds: 10);

  /// How far the bar's and the notification's fast-forward steps on.
  static const Duration forwardStep = Duration(seconds: 10);

  HadithAudioPhase _phase = HadithAudioPhase.idle;
  HadithAudioTrack? _track;
  HadithAudioTrack? _loadedTrack;
  bool _atEnd = false;

  /// Which of the explanation's clips is loaded; 0 for a recording.
  int _clip = 0;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _speed = 1;
  double? _downloadFraction;
  TafsirDownloadFailure? _failure;
  bool _playbackFailed = false;

  /// Bumped by every start and [stop], so a fetch still in flight when the
  /// reader moved on lands after the fact and abandons itself.
  int _session = 0;

  HadithAudioPhase get phase => _phase;

  /// The hadith playing, paused, loading or failed — or, while [phase] is
  /// idle, the last one played (null before any).
  HadithAudioTrack? get track => _track;

  Duration get position => _position;
  Duration get duration => _duration;
  double get speed => _speed;

  /// How much of the file has arrived while [phase] is loading, or null when
  /// the server announced no length (or nothing is loading).
  double? get downloadFraction => _downloadFraction;

  /// Why the last fetch failed, while [phase] is failed; null when it was
  /// the file itself that would not play (see [playbackFailed]).
  TafsirDownloadFailure? get failure => _failure;

  /// True while [phase] is failed because the fetched file would not play.
  bool get playbackFailed => _playbackFailed;

  /// Whether a hadith session holds the player — what decides that the
  /// system media notification shows the hadith rather than recitation.
  bool get isActive =>
      _phase == HadithAudioPhase.loading ||
      _phase == HadithAudioPhase.playing ||
      _phase == HadithAudioPhase.paused;

  /// Whether [hadith] of [book] can have a recording: its book is one the
  /// server holds (see [HadithAudioConfig.sources]), it has a number of its
  /// own, and its file can be found from it.
  static bool canPlay(HadithBook book, Hadith hadith) =>
      hadith.hadithNumber != null &&
      HadithAudioConfig.fileNumberOf(book.slug, hadith) != null;

  /// Whether any explanation can be played at all — false until the timings
  /// have reached this phone, and where the lessons' format does not play.
  bool get hasExplanations =>
      AudioFormatPolicy.playsOpus && !(_explanations?.isEmpty ?? true);

  /// Whether [hadith] of [book] is explained in a recorded lesson.
  bool canExplain(HadithBook book, Hadith hadith) =>
      hasExplanations && _explanations!.clipsFor(book, hadith).isNotEmpty;

  /// How many hadiths after the one played are fetched ahead — so reading on
  /// and tapping Play needs no wait.
  static const int prefetchCount = 9;

  /// Bumped by every [prefetch], so a run still walking an older list stops
  /// before its next file.
  int _prefetchRun = 0;

  /// The fetch-ahead [play] started last, for a test to wait on.
  @visibleForTesting
  Future<void>? pendingPrefetch;

  /// Fetches the recordings of [upcoming] (the hadiths after the one on
  /// screen) into the cache in the background, one at a time, at most
  /// [prefetchCount] of them. Failures are ignored — a hadith not recorded
  /// yet is simply skipped, and Play reports any real problem itself.
  ///
  /// A newer call replaces this one, but a file already on its way is let
  /// finish rather than cancelled: Play may have joined that very download.
  Future<void> prefetch(HadithBook book, Iterable<Hadith> upcoming) async {
    final run = ++_prefetchRun;
    final source = HadithAudioConfig.sourceFor(book.slug);
    if (source == null) return;
    final store = _storeFor(source);
    for (final hadith in upcoming.take(prefetchCount)) {
      if (run != _prefetchRun) return;
      if (!canPlay(book, hadith)) continue;
      final number = source.fileNumberFor(hadith)!;
      try {
        await store.ensureDownloaded(source.fileNameFor(number));
      } on Object catch (error) {
        debugPrint('HadithAudioController: prefetch $number skipped ($error)');
      }
    }
  }

  /// Plays [hadith] of [book] — resuming it if it is the one paused (or left
  /// when recitation took over), restarting it if it had finished, and
  /// otherwise replacing whatever hadith was loaded.
  ///
  /// [playlist] is the reader's whole list [hadith] belongs to: once it has
  /// played, playback carries on to the next recorded hadith of it — and the
  /// next — until Stop, as recitation carries on from ayah to ayah. Its
  /// hadiths after this one are [prefetch]ed once this one's own file is on
  /// disk, so it never waits behind them. [upcoming] names those instead
  /// where there is no list to carry on through (a hadith played alone).
  ///
  /// With [explanation], its explanation plays rather than its recording.
  Future<void> play(
    HadithBook book,
    Hadith hadith, {
    List<Hadith>? playlist,
    Iterable<Hadith> upcoming = const [],
    bool explanation = false,
  }) async {
    final track = HadithAudioTrack(book, hadith, explanation: explanation);
    if (!_hasAudio(track)) return;
    if (playlist != null) {
      _playlist = playlist;
      _playlistBook = book;
      final index = playlist.indexWhere((h) => h.id == hadith.id);
      if (index >= 0) upcoming = playlist.skip(index + 1);
    } else if (_playlistBook?.id != book.id ||
        !(_playlist?.any((h) => h.id == hadith.id) ?? false)) {
      _playlist = null;
      _playlistBook = null;
    }
    if (track == _loadedTrack && _phase != HadithAudioPhase.failed) {
      switch (_phase) {
        case HadithAudioPhase.playing:
        case HadithAudioPhase.loading:
          return;
        case HadithAudioPhase.paused:
        case HadithAudioPhase.idle:
        case HadithAudioPhase.failed:
          await _resume();
          return;
      }
    }
    await _start(track, upcoming);
  }

  /// The bar's and the notification's one button: pauses what plays, and
  /// otherwise plays [track] — resumed, restarted, or (after a failure)
  /// fetched again.
  Future<void> togglePlayPause() async {
    final track = _track;
    if (_phase == HadithAudioPhase.playing) return pause();
    if (track == null || _phase == HadithAudioPhase.loading) return;
    return play(track.book, track.hadith, explanation: track.explanation);
  }

  /// Pauses if playing; a no-op otherwise — what an interruption calls, so a
  /// paused or stopped hadith stays as it was. Nothing resumes on its own.
  Future<void> pause() async {
    if (_phase != HadithAudioPhase.playing) return;
    await _engine.pause();
    _setPhase(HadithAudioPhase.paused);
  }

  /// Ends the session and cancels a fetch in flight. [track] is kept, so the
  /// bar can still offer to play it again.
  Future<void> stop() async {
    _session++;
    _downloadFraction = null;
    if (_loadedTrack != null) await _engine.stop();
    _loadedTrack = null;
    _atEnd = false;
    _position = Duration.zero;
    _setPhase(HadithAudioPhase.idle, force: true);
  }

  /// Moves within the loaded recording, clamped to its ends.
  Future<void> seek(Duration target) async {
    if (_loadedTrack == null) return;
    final clamped = target < Duration.zero
        ? Duration.zero
        : (_duration > Duration.zero && target > _duration
              ? _duration
              : target);
    _atEnd = false;
    _position = clamped;
    notifyListeners();
    await _engine.seek(clamped);
  }

  Future<void> rewind() => seek(_position - rewindStep);

  Future<void> fastForward() => seek(_position + forwardStep);

  /// Sets the playback speed, applied at once and kept for the next hadith
  /// — and the next session.
  Future<void> setSpeed(double speed) async {
    if (speed == _speed) return;
    _speed = speed;
    notifyListeners();
    unawaited(_prefs?.setDouble(PreferenceKeys.hadithAudioSpeed, speed));
    if (_loadedTrack != null) await _engine.setSpeed(_speed);
  }

  /// Moves to the next of [speeds] — the speed pill's tap.
  Future<void> cycleSpeed() {
    final index = speeds.indexOf(_speed);
    return setSpeed(speeds[(index + 1) % speeds.length]);
  }

  /// Fetches and plays [track]. [continuing] marks playback carrying on by
  /// itself from the hadith before: one the server has no recording of is
  /// then passed over for the next, as a reader listening on would want,
  /// rather than stopping the run there.
  ///
  /// [clip] is which of an explanation's clips to play; past the first, the
  /// hadith is the same one still, so its count of plays is kept.
  Future<void> _start(
    HadithAudioTrack track,
    Iterable<Hadith> upcoming, {
    bool continuing = false,
    int clip = 0,
    bool keepPlays = false,
  }) async {
    final session = ++_session;
    if (_loadedTrack != null) await _engine.stop();
    _loadedTrack = null;
    _track = track;
    _atEnd = false;
    if (!keepPlays) _playsOfTrack = 0;
    _clip = clip;
    _position = Duration.zero;
    _duration = Duration.zero;
    _failure = null;
    _playbackFailed = false;
    _downloadFraction = null;
    _setPhase(HadithAudioPhase.loading, force: true);
    await _silenceRecitation();

    final HadithTafsirClip? part;
    final TafsirAudioStore store;
    final String fileName;
    if (track.explanation) {
      part = _clipsOf(track)[clip];
      store = _explanationStore;
      fileName = HadithTafsirConfig.fileNameFor(part.lesson);
    } else {
      final source = HadithAudioConfig.sourceFor(track.book.slug)!;
      part = null;
      store = _storeFor(source);
      fileName = source.fileNameFor(track.fileNumber);
    }
    final String path;
    try {
      path = await store.ensureDownloaded(
        fileName,
        onProgress: (received, total) {
          if (session != _session || total == null || total <= 0) return;
          final fraction = received / total;
          // Repaint per whole percent, not per network chunk.
          if (((_downloadFraction ?? -1) * 100).floor() ==
              (fraction * 100).floor()) {
            return;
          }
          _downloadFraction = fraction;
          notifyListeners();
        },
        isCancelled: () => session != _session,
        keepAliveLabel: 'Downloading hadith audio',
      );
    } on TafsirDownloadCancelled {
      return;
    } on Object catch (error) {
      if (session != _session) return;
      debugPrint(
        'HadithAudioController: $fileName of ${track.book.slug} failed ($error)',
      );
      _failure = error is TafsirDownloadException
          ? error.reason
          : TafsirDownloadFailure.unknown;
      _downloadFraction = null;
      if (continuing &&
          _failure == TafsirDownloadFailure.notOnServer &&
          !_rangeGoverns(track)) {
        if (_neighbourInPlaylist(track, 1) case final next?) {
          final list = _playlist!;
          unawaited(
            _start(
              HadithAudioTrack(
                track.book,
                list[next],
                explanation: track.explanation,
              ),
              list.skip(next + 1),
              continuing: true,
            ),
          );
          return;
        }
      }
      _setPhase(HadithAudioPhase.failed, force: true);
      return;
    }
    if (session != _session) return;
    _downloadFraction = null;
    if (track.explanation) {
      unawaited(_trimLessons(File(path)));
    } else {
      unawaited(pendingPrefetch = prefetch(track.book, upcoming));
    }

    try {
      var duration = await _engine.load(path);
      if (session != _session) return;
      if (part != null) {
        // A clip timed to the lesson's last moment can run a hair past the
        // file's own end.
        final end = duration != null && part.end > duration
            ? duration
            : part.end;
        duration = await _engine.setClip(start: part.start, end: end);
        if (session != _session) return;
        duration ??= end - part.start;
      }
      _loadedTrack = track;
      _duration = duration ?? Duration.zero;
      await _engine.setSpeed(_speed);
      // Recitation may have been started from elsewhere during the fetch.
      await _silenceRecitation();
      await _engine.play();
    } on Object catch (error) {
      if (session != _session) return;
      debugPrint('HadithAudioController: could not play $path ($error)');
      // Most likely a damaged cached copy: drop it so a retry fetches it anew.
      await store.delete(fileName);
      _loadedTrack = null;
      _playbackFailed = true;
      _setPhase(HadithAudioPhase.failed, force: true);
      return;
    }
    _setPhase(HadithAudioPhase.playing, force: true);
  }

  /// Continues the loaded recording — from where it paused, or from the top
  /// if it had played to the end.
  Future<void> _resume() async {
    await _silenceRecitation();
    if (_atEnd) {
      _atEnd = false;
      _playsOfTrack = 0;
      _playsOfRange = 0;
      if (_clip > 0) return _start(_loadedTrack!, const []);
      _position = Duration.zero;
      await _engine.seek(Duration.zero);
    }
    await _engine.play();
    _setPhase(HadithAudioPhase.playing);
  }

  void _onCompleted() {
    final loaded = _loadedTrack;
    if (loaded == null || _phase != HadithAudioPhase.playing) return;
    if (loaded.explanation && _clip + 1 < _clipsOf(loaded).length) {
      unawaited(_start(loaded, const [], clip: _clip + 1, keepPlays: true));
      return;
    }
    _playsOfTrack++;
    // Repeat: the same hadith again, from the top.
    if (_eachRepeat == infiniteRepeat || _playsOfTrack < _eachRepeat) {
      if (_clip > 0) {
        unawaited(_start(loaded, const [], keepPlays: true));
        return;
      }
      _position = Duration.zero;
      notifyListeners();
      unawaited(_engine.seek(Duration.zero).then((_) => _engine.play()));
      return;
    }
    if (_rangeGoverns(loaded)) {
      if (_nextInRange() case final next?) {
        final list = _range!.hadiths;
        unawaited(
          _start(
            HadithAudioTrack(
              loaded.book,
              list[next],
              explanation: loaded.explanation,
            ),
            list.skip(next + 1),
            continuing: true,
          ),
        );
        return;
      }
    } else if (_neighbourInPlaylist(loaded, 1) case final next?) {
      // No range: on to the next hadith, as recitation goes on to the next
      // ayah — until Stop, or the end of the list.
      final list = _playlist!;
      unawaited(
        _start(
          HadithAudioTrack(
            loaded.book,
            list[next],
            explanation: loaded.explanation,
          ),
          list.skip(next + 1),
          continuing: true,
        ),
      );
      return;
    }
    _atEnd = true;
    _position = _duration;
    // Idle rather than paused: the hadith is over, and the notification
    // should let go of it rather than sit there paused.
    _setPhase(HadithAudioPhase.idle);
  }

  /// Pauses recitation or tafsir before a hadith sounds. One still preparing
  /// (an ayah or tafsir file downloading) is stopped instead, or it would
  /// start the moment its file arrived and talk over the hadith.
  Future<void> _silenceRecitation() async {
    final recitation = _recitation;
    if (recitation == null) return;
    final state = recitation.value.state;
    if (state == PlaybackState.preparing) {
      final tafsir = _tafsir;
      if (tafsir != null && tafsir.isActive) {
        await tafsir.stop();
      } else {
        await recitation.stop();
      }
    } else if (state == PlaybackState.playing) {
      await recitation.pause();
    }
  }

  /// Recitation started while a hadith held the player: the hadith gives way,
  /// keeping its place so Play picks it up again.
  void _onRecitationChanged() {
    final state = _recitation!.value.state;
    if (state != PlaybackState.playing && state != PlaybackState.preparing) {
      return;
    }
    switch (_phase) {
      case HadithAudioPhase.playing:
        unawaited(_engine.pause());
        _setPhase(HadithAudioPhase.idle);
      case HadithAudioPhase.paused:
        _setPhase(HadithAudioPhase.idle);
      case HadithAudioPhase.loading:
        unawaited(stop());
      case HadithAudioPhase.idle:
      case HadithAudioPhase.failed:
        return;
    }
  }

  TafsirAudioStore _storeFor(
    HadithAudioSource source,
  ) => _stores[source.folder] ??= TafsirAudioStore(
    directory: Directory(p.join(_cacheDirectory.path, source.folder)),
    client: _client,
    urlsFor: (fileName) => [_config.urlForFile(source.folder, fileName)],
    // One short file, asked for by a reader waiting on it: fail fast and let
    // them tap Retry rather than back off for minutes.
    maxAttempts: 2,
    retryBackoff: const Duration(seconds: 1),
  );

  late final TafsirAudioStore _explanationStore = TafsirAudioStore(
    directory: Directory(p.join(_cacheDirectory.path, 'explanations')),
    client: _client,
    urlsFor: (fileName) => [_explanationConfig.urlFor(fileName)],
    maxAttempts: 4,
  );

  /// How many lessons are kept on the phone, at about 18 MB each.
  static const int keptLessons = 12;

  /// Marks the lesson [current] as just used and deletes the ones used
  /// longest ago, past [keptLessons].
  Future<void> _trimLessons(File current) async {
    try {
      await current.setLastModified(DateTime.now());
      final lessons = <(DateTime, File)>[
        await for (final entry in _explanationStore.directory.list())
          if (entry is File && entry.path.endsWith('.opus'))
            (await entry.lastModified(), entry),
      ]..sort((a, b) => b.$1.compareTo(a.$1));
      for (final (_, file) in lessons.skip(keptLessons)) {
        await file.delete();
      }
    } on FileSystemException catch (error) {
      debugPrint('HadithAudioController: lessons not trimmed ($error)');
    }
  }

  void _setPhase(HadithAudioPhase phase, {bool force = false}) {
    if (_phase == phase && !force) return;
    _phase = phase;
    notifyListeners();
  }

  /// Releases the engine. Never called in the app, where this lives as long
  /// as the process; for tests.
  @visibleForTesting
  Future<void> close() async {
    _session++;
    _prefetchRun++;
    _recitation?.removeListener(_onRecitationChanged);
    _explanations?.removeListener(notifyListeners);
    await _completeSubscription.cancel();
    await _positionSubscription.cancel();
    await _engine.dispose();
    dispose();
  }
}
