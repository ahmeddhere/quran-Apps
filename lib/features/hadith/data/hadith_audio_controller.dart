import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../audio/data/playback_state_repository.dart';
import '../../audio/data/tafsir_audio_store.dart';
import '../../audio/data/tafsir_playback_controller.dart';
import '../../audio/domain/audio_player_engine.dart';
import '../../audio/domain/playback_speed.dart';
import '../../audio/domain/playback_state.dart';
import '../domain/hadith.dart';
import '../domain/hadith_book.dart';
import 'hadith_audio_config.dart';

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

  const HadithAudioTrack(this.book, this.hadith);

  /// The number its file is named by; never null for a track that was
  /// started (see [HadithAudioController.canPlay]).
  int get number => hadith.hadithNumber!;

  bool isFor(Hadith other) => other.id == hadith.id;

  @override
  bool operator ==(Object other) =>
      other is HadithAudioTrack && other.hadith.id == hadith.id;

  @override
  int get hashCode => hadith.id.hashCode;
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

  const HadithAudioRange({
    required this.book,
    required this.hadiths,
    required this.first,
    required this.last,
    this.setRepeat = 1,
    this.onlyRange = true,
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
class HadithAudioController extends ChangeNotifier {
  HadithAudioController({
    required AudioPlayerEngine engine,
    required Directory cacheDirectory,
    PlaybackStateRepository? recitation,
    TafsirPlaybackController? tafsir,
    http.Client? client,
    HadithAudioConfig? config,
  }) : _engine = engine,
       _cacheDirectory = cacheDirectory,
       _recitation = recitation,
       _tafsir = tafsir,
       _client = client ?? http.Client(),
       _config = config ?? HadithAudioConfig.dev {
    _completeSubscription = _engine.onComplete.listen((_) => _onCompleted());
    _positionSubscription = _engine.positionStream.listen((position) {
      if (_loadedTrack == null) return;
      _position = position;
      notifyListeners();
    });
    _recitation?.addListener(_onRecitationChanged);
  }

  final AudioPlayerEngine _engine;
  final Directory _cacheDirectory;
  final PlaybackStateRepository? _recitation;
  final TafsirPlaybackController? _tafsir;
  final http.Client _client;
  final HadithAudioConfig _config;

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
  }

  /// Plays [range] from its first recorded hadith, replacing any range set.
  Future<void> playRange(HadithAudioRange range) async {
    _range = range;
    _playsOfRange = 0;
    final start = _playableIn(range.hadiths, range.first - 1, range.last);
    if (start == null) {
      notifyListeners();
      return;
    }
    await _start(
      HadithAudioTrack(range.book, range.hadiths[start]),
      range.hadiths.skip(start + 1),
    );
  }

  /// Drops the range: each hadith plays on its own again.
  void clearRange() {
    if (_range == null) return;
    _range = null;
    notifyListeners();
  }

  /// The first hadith after index [after], up to [last], that has a
  /// recording — or null.
  static int? _playableIn(List<Hadith> hadiths, int after, int last) {
    for (var i = after + 1; i <= last && i < hadiths.length; i++) {
      if (i >= 0 && hadiths[i].hadithNumber != null) return i;
    }
    return null;
  }

  /// What plays once the loaded hadith has played its [eachRepeat] times:
  /// the next one in the range, the range again, or — with `onlyRange` off —
  /// the rest of the list. Null when playback is over.
  int? _nextInRange() {
    final range = _range;
    final current = _loadedTrack;
    if (range == null || current == null) return null;
    if (range.book.id != current.book.id) return null;
    final list = range.hadiths;
    final index = list.indexWhere((h) => h.id == current.hadith.id);
    if (index < 0) return null;
    if (index >= range.first && index <= range.last) {
      final next = _playableIn(list, index, range.last);
      if (next != null) return next;
      _playsOfRange++;
      if (range.setRepeat == infiniteRepeat ||
          _playsOfRange < range.setRepeat) {
        return _playableIn(list, range.first - 1, range.last);
      }
    } else if (index < range.first) {
      return null;
    }
    if (range.onlyRange) return null;
    return _playableIn(list, index, list.length - 1);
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
  /// server holds (see [HadithAudioConfig.sources]) and it has a number to
  /// find its file by.
  static bool canPlay(HadithBook book, Hadith hadith) =>
      HadithAudioConfig.sourceFor(book.slug) != null &&
      hadith.hadithNumber != null;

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
      final number = hadith.hadithNumber;
      if (number == null) continue;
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
  /// [upcoming] — the hadiths that follow it in the reader — are [prefetch]ed
  /// once this one's own file is on disk, so it never waits behind them.
  Future<void> play(
    HadithBook book,
    Hadith hadith, {
    Iterable<Hadith> upcoming = const [],
  }) async {
    if (!canPlay(book, hadith)) return;
    final track = HadithAudioTrack(book, hadith);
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
    return play(track.book, track.hadith);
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

  /// Moves to the next of [speeds], applied at once and kept for the next
  /// hadith.
  /// Sets the playback speed, applied at once and kept for the next hadith.
  Future<void> setSpeed(double speed) async {
    if (speed == _speed) return;
    _speed = speed;
    notifyListeners();
    if (_loadedTrack != null) await _engine.setSpeed(_speed);
  }

  Future<void> cycleSpeed() async {
    final index = speeds.indexOf(_speed);
    _speed = speeds[(index + 1) % speeds.length];
    notifyListeners();
    if (_loadedTrack != null) await _engine.setSpeed(_speed);
  }

  Future<void> _start(HadithAudioTrack track, Iterable<Hadith> upcoming) async {
    final session = ++_session;
    if (_loadedTrack != null) await _engine.stop();
    _loadedTrack = null;
    _track = track;
    _atEnd = false;
    _playsOfTrack = 0;
    _position = Duration.zero;
    _duration = Duration.zero;
    _failure = null;
    _playbackFailed = false;
    _downloadFraction = null;
    _setPhase(HadithAudioPhase.loading, force: true);
    await _silenceRecitation();

    final source = HadithAudioConfig.sourceFor(track.book.slug)!;
    final store = _storeFor(source);
    final fileName = source.fileNameFor(track.number);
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
      );
    } on TafsirDownloadCancelled {
      return;
    } on Object catch (error) {
      if (session != _session) return;
      debugPrint(
        'HadithAudioController: ${_config.urlFor(track.book.slug, track.number)} failed ($error)',
      );
      _failure = error is TafsirDownloadException
          ? error.reason
          : TafsirDownloadFailure.unknown;
      _downloadFraction = null;
      _setPhase(HadithAudioPhase.failed, force: true);
      return;
    }
    if (session != _session) return;
    _downloadFraction = null;
    unawaited(pendingPrefetch = prefetch(track.book, upcoming));

    try {
      final duration = await _engine.load(path);
      if (session != _session) return;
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
      _position = Duration.zero;
      await _engine.seek(Duration.zero);
    }
    await _engine.play();
    _setPhase(HadithAudioPhase.playing);
  }

  void _onCompleted() {
    final loaded = _loadedTrack;
    if (loaded == null || _phase != HadithAudioPhase.playing) return;
    _playsOfTrack++;
    // Repeat: the same hadith again, from the top.
    if (_eachRepeat == infiniteRepeat || _playsOfTrack < _eachRepeat) {
      _position = Duration.zero;
      notifyListeners();
      unawaited(_engine.seek(Duration.zero).then((_) => _engine.play()));
      return;
    }
    if (_nextInRange() case final next?) {
      final list = _range!.hadiths;
      unawaited(
        _start(HadithAudioTrack(loaded.book, list[next]), list.skip(next + 1)),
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
    await _completeSubscription.cancel();
    await _positionSubscription.cancel();
    await _engine.dispose();
    dispose();
  }
}
