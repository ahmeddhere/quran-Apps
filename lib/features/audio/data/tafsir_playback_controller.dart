import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../settings/domain/download_amount.dart';
import '../domain/audio_download_progress.dart';
import '../domain/download_range.dart';
import '../domain/playback_state.dart';
import '../domain/tafsir_reciter.dart';
import '../domain/tafsir_timing.dart';
import 'audio_playback_service.dart';
import 'audio_queue.dart';
import 'per_ayah_tafsir_reciters.dart';
import 'tafsir_audio_store.dart';
import 'tafsir_timing_database_data_source.dart';
import 'tafsir_timing_table.dart';

/// Raised when an ayah's tafsir cannot be played.
///
/// [message] is English, for logs; what the reader sees is built from
/// [downloadFailure] in the interface language (`tafsirUnavailableMessage`).
class TafsirUnavailableException implements Exception {
  final String message;
  final Object? cause;

  /// Why the audio file could not be fetched — or null when the file was
  /// never tried because this reciter has no timing for the ayah.
  final TafsirDownloadFailure? downloadFailure;

  const TafsirUnavailableException(
    this.message, [
    this.cause,
    this.downloadFailure,
  ]);

  @override
  String toString() => 'TafsirUnavailableException: $message';
}

/// Plays the tafsir of one ayah, then of the ayah after it, and so on.
///
/// Sits above [AudioPlaybackService] the way `AudioDownloadController` does for
/// recitation: it resolves what to play and makes sure the file is on disk,
/// then hands the playback service a path and a span. There is no second player
/// or audio session here — the same engine sounds tafsir and recitation, so one
/// replaces the other.
///
/// While a session [isActive], the mini player sends its transport here —
/// [togglePlayPause], [next], [previous], [stop] — rather than to recitation,
/// and draws [downloadProgress] on its Play button exactly as it draws a
/// recitation download.
///
/// Every step is driven by the timing table. A missing timing is never guessed
/// at, interpolated, or rounded to a neighbouring ayah: it is the signal that
/// this reciter's tafsir stops here.
class TafsirPlaybackController extends ChangeNotifier {
  final AudioPlaybackService _playback;
  final TafsirTimingDatabaseDataSource _timings;
  final TafsirAudioStore _store;

  /// The reciter every bundled timing belongs to — the same id the import
  /// seeded, so the lookup here and the rows there can never disagree.
  int _reciterId;
  String _reciterName;

  /// The Sheikh the session plays — switched by [selectReciter].
  int get reciterId => _reciterId;
  String get reciterName => _reciterName;

  /// Every Tafsiir Sheikh available to choose from. Tafsiir only, never the
  /// Qur'an reciters; with one Sheikh seeded the list simply has one entry.
  /// Every sheikh on offer: the timed ones, then the per-ayah ones.
  Future<List<TafsirReciter>> reciters() async => [
    ...await _timings.reciters(),
    ..._perAyah.keys,
  ];

  /// Switches to [reciter]. When an ayah's tafsir is playing, that same ayah
  /// restarts in the new Sheikh's voice; if he has no timing for it the
  /// session ends, as for any ayah without a timing.
  Future<void> selectReciter(TafsirReciter reciter) async {
    if (reciter.id == _reciterId) return;
    final current = _current;
    _cancelPrefetch();
    _reciterId = reciter.id;
    _reciterName = reciter.name;
    _onReciterChosen?.call(reciter);
    notifyListeners();
    if (current == null) return;
    try {
      await playAyah(current.surahNumber, current.ayahNumber);
    } on TafsirUnavailableException catch (error) {
      debugPrint('TafsirPlaybackController: $error');
    }
  }

  /// [perAyahReciters] are sheikhs recorded one file per ayah (see
  /// `PerAyahTafsirReciter`), each with the store his files download into.
  ///
  /// [downloadAmount] is the reader's Download amount setting, read each time
  /// a per-ayah sheikh starts somewhere new: the page, surah or juz around it
  /// is fetched behind the ayah playing (see [_prefetchAround]). Without it
  /// each ayah downloads only as it is reached.
  TafsirPlaybackController({
    required AudioPlaybackService playback,
    required TafsirTimingDatabaseDataSource timings,
    required TafsirAudioStore store,
    Map<TafsirReciter, TafsirAudioStore> perAyahReciters = const {},
    DownloadAmount Function()? downloadAmount,
    void Function(TafsirReciter reciter)? onReciterChosen,
    int reciterId = TafsirReciterTable.aliMohamedSalahId,
    String reciterName = TafsirReciterTable.aliMohamedSalahName,
  }) : _reciterId = reciterId,
       _reciterName = reciterName,
       _playback = playback,
       _timings = timings,
       _store = store,
       _perAyah = perAyahReciters,
       _downloadAmount = downloadAmount,
       _onReciterChosen = onReciterChosen;

  /// Told of each Sheikh [selectReciter] switches to, so the choice can be
  /// kept for the next launch.
  final void Function(TafsirReciter reciter)? _onReciterChosen;

  final Map<TafsirReciter, TafsirAudioStore> _perAyah;
  final DownloadAmount Function()? _downloadAmount;

  /// The range [_prefetchAround] is fetching, or last fetched; null when none.
  DownloadRange? _prefetchRange;

  /// Bumped to call off the fetch of [_prefetchRange].
  int _prefetchRun = 0;

  void _cancelPrefetch() {
    _prefetchRun++;
    _prefetchRange = null;
  }

  /// Fetches the per-ayah sheikh's files for the Download amount range around
  /// [surah]:[ayah], unless that is the range already being fetched — the
  /// ayah itself is already on disk, since it is what just started playing.
  ///
  /// In playback order: the ayahs after it to the range's end, then those
  /// before it. One at a time, so the ayah playback reaches next is never
  /// queued behind a dozen others; a file that fails is left for playback to
  /// try again when it gets there.
  void _prefetchAround(int surah, int ayah) {
    final amount = _downloadAmount?.call();
    final store = _perAyahStore;
    if (amount == null || store == null) return;
    final current = _prefetchRange;
    if (current != null && _contains(current, surah, ayah)) return;

    final range = DownloadRange.forAmount(
      amount,
      surah: surah,
      ayah: ayah,
      quranMetadata: _playback.queue.quranMetadata,
    );
    final run = ++_prefetchRun;
    _prefetchRange = range;
    final ayahs = _ayahsIn(range);
    final at = ayahs.indexOf((surah, ayah));
    final ordered = [...ayahs.skip(at + 1), ...ayahs.take(at)];
    unawaited(() async {
      for (final (s, a) in ordered) {
        if (run != _prefetchRun) return;
        try {
          await store.ensureDownloaded(
            PerAyahTafsirReciter.fileNameFor(s, a),
            isCancelled: () => run != _prefetchRun,
          );
        } catch (error) {
          if (run != _prefetchRun) return;
          debugPrint('TafsirPlaybackController: prefetch of $s:$a: $error');
        }
      }
    }());
  }

  static bool _contains(DownloadRange range, int surah, int ayah) {
    final at = (surah, ayah);
    return _compare(at, (range.startSurah, range.startAyah)) >= 0 &&
        _compare(at, (range.endSurah, range.endAyah)) <= 0;
  }

  static int _compare((int, int) a, (int, int) b) =>
      a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2;

  /// Every ayah in [range], in order.
  List<(int, int)> _ayahsIn(DownloadRange range) => [
    for (var s = range.startSurah; s <= range.endSurah; s++)
      for (
        var a = s == range.startSurah ? range.startAyah : 1;
        a <= (s == range.endSurah ? range.endAyah : _ayahCount(s));
        a++
      )
        (s, a),
  ];

  /// The selected sheikh's store, when he is a per-ayah one.
  TafsirAudioStore? get _perAyahStore {
    for (final MapEntry(key: reciter, value: store) in _perAyah.entries) {
      if (reciter.id == _reciterId) return store;
    }
    return null;
  }

  /// [surah]:[ayah] for the selected sheikh — a timing for a timed one; for a
  /// per-ayah one, the ayah's own file, played whole (only [TafsirTiming.fileName]
  /// and the ayah are read for it), or null past the end of the surah.
  Future<TafsirTiming?> _timingFor(int surah, int ayah) async {
    if (_perAyahStore == null) {
      return _timings.timingFor(
        reciterId: reciterId,
        surahNumber: surah,
        ayahNumber: ayah,
      );
    }
    if (surah < 1 || ayah < 1 || ayah > _ayahCount(surah)) return null;
    return TafsirTiming(
      fileName: PerAyahTafsirReciter.fileNameFor(surah, ayah),
      surahNumber: surah,
      ayahNumber: ayah,
      startMs: 0,
      endMs: 0,
    );
  }

  /// The ayah before [surah]:[ayah] for the selected sheikh, or null at 1:1.
  Future<TafsirTiming?> _timingBefore(int surah, int ayah) async {
    if (_perAyahStore == null) {
      return _timings.timingBefore(
        reciterId: reciterId,
        surahNumber: surah,
        ayahNumber: ayah,
      );
    }
    if (ayah > 1) return _timingFor(surah, ayah - 1);
    if (surah > 1) return _timingFor(surah - 1, _ayahCount(surah - 1));
    return null;
  }

  /// [surah]'s ayah count, or 0 for a number that is not a surah.
  int _ayahCount(int surah) {
    for (final s in _playback.queue.quranMetadata.getSurahs()) {
      if (s.number == surah) return s.ayahCount;
    }
    return 0;
  }

  /// Bumped by [stop] and by every fresh [playAyah], so a continuation whose
  /// download was still in flight when the listener stopped — or started
  /// something else — lands after the fact and abandons itself instead of
  /// beginning to play over the top.
  int _session = 0;

  /// True while a tafsir session is the thing driving the player — from the
  /// Tafsiir tap, through any download, until [stop] or the recording runs
  /// out.
  bool _isActive = false;
  bool get isActive => _isActive;

  /// The ayah whose tafsir is playing, published for anything that wants to
  /// label the session; the ayah the *player* shows comes from
  /// [AudioPlaybackService] itself, as it does for recitation.
  TafsirTiming? _current;
  TafsirTiming? get currentTiming => _current;

  /// How much of the file being fetched for the current ayah has arrived, or
  /// null when nothing is downloading.
  ///
  /// The same [AudioDownloadProgress] a recitation download publishes, so the
  /// mini player's Play button draws the same ring for either. `completed` and
  /// `total` are a percentage here rather than a file count, which the ring
  /// never sees: it only reads [AudioDownloadProgress.fraction].
  AudioDownloadProgress? _downloadProgress;
  AudioDownloadProgress? get downloadProgress => _downloadProgress;

  /// How many times the current ayah's tafsir has played through, counting the
  /// pass in progress — measured against the player's Repeat setting (see
  /// [_repeatCount]) when a pass ends.
  int _passesPlayed = 0;

  /// The Repeat setting [_passesPlayed] is being counted against, so a change
  /// made mid-ayah is noticed when the pass ends.
  int _passesTarget = 1;

  /// Plays [surah]:[ayah]'s tafsir, downloading its file first if needed.
  ///
  /// Throws [TafsirUnavailableException] when this reciter has no timing for
  /// that ayah, or when the file cannot be fetched — the caller shows the
  /// message. Anything already sounding is stopped first, so a tap on Tafsiir
  /// always replaces the previous session rather than layering onto it.
  Future<void> playAyah(int surah, int ayah) async {
    final session = ++_session;
    _isActive = true;
    notifyListeners();
    await _playback.stop();
    if (session != _session) return;

    final timing = await _timingFor(surah, ayah);
    // Stopped, or replaced by another tap, during the lookup.
    if (session != _session) return;
    if (timing == null) {
      _isActive = false;
      _current = null;
      notifyListeners();
      throw TafsirUnavailableException(
        'Tafsiir for $surah:$ayah is not available yet.',
      );
    }
    await _play(timing, session);
  }

  /// Stops playback and cancels any automatic continuation, including one
  /// whose download is still in flight.
  Future<void> stop() async {
    _session++;
    _cancelPrefetch();
    _isActive = false;
    _current = null;
    _downloadProgress = null;
    await _playback.stop();
    notifyListeners();
  }

  /// Pauses the ayah playing now, or resumes it from where it paused — never
  /// restarting it, and never handing over to recitation, which is where the
  /// mini player's ordinary Play goes.
  Future<void> togglePlayPause() async {
    switch (_playback.state) {
      case PlaybackState.playing:
        await _playback.pause();
      case PlaybackState.paused:
        await _playback.resume();
      case PlaybackState.stopped:
        final current = _current;
        if (current != null) {
          await playAyah(current.surahNumber, current.ayahNumber);
        }
      case PlaybackState.preparing:
        return;
    }
  }

  /// Skips to the next ayah's tafsir — the step the session takes on its own
  /// when an ayah ends, taken early.
  Future<void> next() async {
    final current = _current;
    if (current == null) return;
    await _playNextAfter(current, _session, stopAtEnd: true);
  }

  /// Goes back to the previous ayah's tafsir, crossing into the end of the
  /// previous surah from a surah's first ayah. At the very first ayah this
  /// reciter covers, it restarts that one instead.
  Future<void> previous() async {
    final current = _current;
    if (current == null) return;
    final session = _session;
    final first = _playback.queue.rangeFirst;
    final atRangeStart =
        first != null &&
        first.surah == current.surahNumber &&
        first.ayah == current.ayahNumber;
    final before = atRangeStart
        ? null
        : await _timingBefore(current.surahNumber, current.ayahNumber);
    if (session != _session) return;
    try {
      await _play(before ?? current, session);
    } on TafsirUnavailableException catch (error) {
      debugPrint('TafsirPlaybackController: $error');
    }
  }

  /// The mini player's Repeat setting — the same one recitation reads, kept on
  /// the queue, so the button shows one value and it means the same thing for
  /// either. 1 is no repeat; [AudioQueue.infiniteRepeat] repeats forever.
  int get _repeatCount => _playback.queue.ayahRepeatCount;

  /// What follows an ayah whose segment has just played out: the same ayah
  /// again while the Repeat setting has passes left, otherwise the next ayah.
  ///
  /// A Repeat change made during the ayah applies the way it does for
  /// recitation (`AudioQueue.setAyahRepeatCount`): the pass that was playing
  /// counts as the first of the new count.
  Future<void> _afterSegment(TafsirTiming played, int session) async {
    if (session != _session) return;
    final target = _repeatCount;
    if (target != _passesTarget) {
      _passesTarget = target;
      _passesPlayed = 1;
    }
    final repeatForever = target == AudioQueue.infiniteRepeat;
    if (repeatForever || _passesPlayed < target) {
      _passesPlayed++;
      try {
        await _play(played, session, isRepeat: true);
      } on TafsirUnavailableException catch (error) {
        debugPrint('TafsirPlaybackController: $error');
      }
      return;
    }
    await _playNextAfter(played, session);
  }

  /// Loads [timing]'s file and plays its span, arranging for what follows it —
  /// see [_afterSegment].
  ///
  /// [isRepeat] marks another pass of the same ayah under Repeat, which keeps
  /// counting passes; anything else is a new ayah and starts the count over.
  Future<void> _play(
    TafsirTiming timing,
    int session, {
    bool isRepeat = false,
  }) async {
    if (!isRepeat) {
      _passesPlayed = 1;
      _passesTarget = _repeatCount;
    }
    // A session that has been stopped or replaced must not touch the player: it
    // would leave it "preparing" for audio that is never coming.
    if (session != _session) return;
    // Live from here, not only once the audio starts: the reader keeps the
    // controller up through a download, and between ayahs there is no brief
    // "stopped" for the controls to react to.
    _playback.beginPreparing(
      surah: timing.surahNumber,
      ayah: timing.ayahNumber,
    );
    final String path;
    try {
      path = await (_perAyahStore ?? _store).ensureDownloaded(
        timing.fileName,
        onProgress: _reportProgress,
        // Stop, or another ayah started, drops the file mid-download.
        isCancelled: () => session != _session,
      );
    } catch (error) {
      // Stopped, or superseded, mid-download — the download was dropped on
      // purpose, and the session that replaced this one owns the player now.
      if (session != _session) return;
      await _playback.stop();
      _isActive = false;
      _current = null;
      _downloadProgress = null;
      notifyListeners();
      throw TafsirUnavailableException(
        _downloadFailureMessage(error),
        error,
        _downloadFailureReason(error),
      );
    }
    _downloadProgress = null;
    // Stopped, or superseded, while the file was downloading.
    if (session != _session) {
      notifyListeners();
      return;
    }

    _current = timing;
    notifyListeners();
    _prefetchAround(timing.surahNumber, timing.ayahNumber);
    await _playback.playSegment(
      path: path,
      surah: timing.surahNumber,
      ayah: timing.ayahNumber,
      start: Duration(milliseconds: timing.startMs),
      // A per-ayah sheikh's file is the ayah: played to its own end.
      end: _perAyahStore == null ? Duration(milliseconds: timing.endMs) : null,
      onEnded: () => unawaited(_afterSegment(timing, session)),
      reciterName: reciterName,
    );
  }

  /// What to tell the reader when a download fails: the cause, and what to do
  /// about it — never a bare "could not download", which leaves them guessing
  /// whether to check their connection, wait, or free space.
  static TafsirDownloadFailure _downloadFailureReason(Object error) =>
      error is TafsirDownloadException
      ? error.reason
      : TafsirDownloadFailure.unknown;

  static String _downloadFailureMessage(Object error) {
    return switch (_downloadFailureReason(error)) {
      TafsirDownloadFailure.noInternet =>
        'No internet connection. Connect and tap Tafsiir again.',
      TafsirDownloadFailure.tooSlow =>
        'The internet connection is too slow. Try again on a better one.',
      TafsirDownloadFailure.serverUnavailable =>
        'The Tafsiir server is not responding. Try again later.',
      TafsirDownloadFailure.notOnServer =>
        'This Tafsiir audio is not on the server yet.',
      TafsirDownloadFailure.interrupted =>
        'The download was interrupted. Tap Tafsiir to try again.',
      TafsirDownloadFailure.noSpace =>
        'Not enough storage on your phone. Each Tafsiir part needs about 60 MB.',
      TafsirDownloadFailure.unknown =>
        'Could not download the Tafsiir audio. Try again.',
    };
  }

  /// Publishes download progress, but only when the whole-percent value moves:
  /// a 50 MB body arrives in hundreds of chunks, and repainting the player for
  /// each would cost far more than the ring could ever show.
  void _reportProgress(int received, int? total) {
    if (total == null || total <= 0) return;
    final percent = received * 100 ~/ total;
    if (_downloadProgress?.completed == percent) return;
    _downloadProgress = AudioDownloadProgress(
      reciterId: reciterId,
      completed: percent,
      total: 100,
    );
    notifyListeners();
  }

  /// Continues into the ayah after [played] once its segment has finished.
  ///
  /// The next ayah's file may be the one already loaded — the usual case, since
  /// each file covers a whole hizb, and [AudioPlaybackService.playSegment] then
  /// re-clips it rather than reloading — or a different file, which is
  /// downloaded like any other. Crossing out of a surah is not special-cased
  /// against an ayah count: the *absence* of a timing for the next ayah is what
  /// says the surah ended, and the first ayah of the next surah is tried
  /// instead.
  ///
  /// [stopAtEnd] is for the Next button, which reaches here while audio is
  /// still loaded: with nothing after [played], playback is stopped rather than
  /// left sounding an ayah the session has moved past.
  Future<void> _playNextAfter(
    TafsirTiming played,
    int session, {
    bool stopAtEnd = false,
  }) async {
    if (session != _session) return;

    // The selected range's last ayah ends the session like a missing timing.
    final last = _playback.queue.rangeLast;
    final atRangeEnd =
        last != null &&
        last.surah == played.surahNumber &&
        last.ayah == played.ayahNumber;
    if (atRangeEnd && _playback.queue.takeRangeRepeat()) {
      final first = _playback.queue.rangeFirst!;
      final again = await _timingFor(first.surah, first.ayah);
      if (session != _session) return;
      if (again != null) {
        try {
          await _play(again, session);
        } on TafsirUnavailableException catch (error) {
          debugPrint('TafsirPlaybackController: $error');
        }
        return;
      }
    }
    final next = atRangeEnd
        ? null
        : await _timingFor(played.surahNumber, played.ayahNumber + 1) ??
              await _timingFor(played.surahNumber + 1, 1);
    if (session != _session) return;

    if (next == null) {
      // The end of what this reciter has recorded. After a segment ends on its
      // own playback has already stopped itself; only a Next press has to.
      if (stopAtEnd) await _playback.stop();
      _isActive = false;
      _current = null;
      notifyListeners();
      debugPrint(
        'TafsirPlaybackController: no timing after '
        '${played.surahNumber}:${played.ayahNumber} — stopping',
      );
      return;
    }

    try {
      await _play(next, session);
    } on TafsirUnavailableException catch (error) {
      // A continuation has no caller to throw to; the session ends where the
      // audio ran out, with the reason in the log rather than as a crash.
      debugPrint('TafsirPlaybackController: $error');
    }
  }
}
