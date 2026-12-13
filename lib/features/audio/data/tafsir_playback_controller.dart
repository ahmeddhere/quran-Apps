import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../settings/domain/download_amount.dart';
import '../domain/audio_download_progress.dart';
import '../domain/ayah_position.dart';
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

  /// The sheikhs the session plays, in turn, each with the number of times he
  /// explains an ayah before the next one does. One entry is the ordinary
  /// single-sheikh session; never empty. Switched by [setLineup] and
  /// [selectReciter].
  List<TafsirLineupEntry> _lineup;
  List<TafsirLineupEntry> get lineup => List.unmodifiable(_lineup);

  /// Which sheikh of [_lineup] is sounding (or, when idle, 0 — the first), and
  /// which of his passes at the ayah this is (1-based).
  int _voiceIx = 0;
  int _voicePass = 1;

  /// The sheikh sounding now — the first of the lineup while nothing plays.
  int get reciterId => _lineup[_voiceIx].reciter.id;
  String get reciterName => _lineup[_voiceIx].reciter.name;

  /// Which pass of the sounding sheikh this is, and how many he makes.
  int get voicePass => _voicePass;
  int get voiceRepeats => _lineup[_voiceIx].repeats;

  /// Every Tafsiir Sheikh available to choose from. Tafsiir only, never the
  /// Qur'an reciters; with one Sheikh seeded the list simply has one entry.
  /// Every sheikh on offer, timed or per-ayah, in id order — except Sh. Dr.
  /// Ali Mohamed Salah, who comes second, right after Sheekh Abdiqani.
  Future<List<TafsirReciter>> reciters() async =>
      [...await _timings.reciters(), ..._perAyah.keys]
        ..sort((a, b) => _listRank(a.id).compareTo(_listRank(b.id)));

  /// Sorting key for [reciters]: the id, but Dr. Salah's sorts as 1.5.
  static double _listRank(int id) =>
      id == TafsirReciterTable.aliMohamedSalahId ? 1.5 : id.toDouble();

  /// Switches to [reciter]. When an ayah's tafsir is playing, that same ayah
  /// restarts in the new Sheikh's voice; if he has no timing for it the
  /// session ends, as for any ayah without a timing.
  Future<void> selectReciter(TafsirReciter reciter) =>
      setLineup([TafsirLineupEntry(reciter)]);

  /// Plays with [lineup]: each sheikh in turn explains an ayah as many times
  /// as his entry says, then the next sheikh does, and only after the last one
  /// does the session move on to the next ayah. One entry is the plain
  /// single-sheikh session. A sheikh listed twice counts once; repeats are
  /// held to 1–[TafsirLineupEntry.maxRepeats].
  ///
  /// When an ayah is playing, it restarts from the first sheikh of the new
  /// lineup; if none has it the session ends, as for any ayah without a timing.
  Future<void> setLineup(List<TafsirLineupEntry> lineup) async {
    final seen = <int>{};
    final next = [
      for (final entry in lineup)
        if (seen.add(entry.reciter.id)) entry.withRepeats(entry.repeats),
    ];
    if (next.isEmpty || listEquals(next, _lineup)) return;
    // The ayah the session is on, even while its file is still downloading
    // (when [_current] is not yet set) — null when no session is running.
    final at = _isActive ? _intent : null;
    // Retire the old session at once: its download is dropped and any
    // continuation still in flight abandons itself instead of playing.
    _session++;
    _cancelPrefetch();
    _lineup = next;
    _voiceIx = 0;
    _voicePass = 1;
    _downloadProgress = null;
    _onReciterChosen?.call(next.first.reciter);
    _onLineupChosen?.call(next);
    notifyListeners();
    if (at == null) return;
    try {
      await playAyah(at.$1, at.$2);
    } on TafsirUnavailableException catch (error) {
      debugPrint('TafsirPlaybackController: $error');
    }
  }

  /// [perAyahReciters] are sheikhs recorded one file per ayah (see
  /// `PerAyahTafsirReciter`), each with the store his files download into.
  ///
  /// [store] holds the timed sheikhs' files, except those of a sheikh [timedStores]
  /// gives one of his own, by his id.
  ///
  /// [downloadAmount] is the reader's Download amount setting, read each time
  /// a per-ayah sheikh starts somewhere new: the page, surah or juz around it
  /// is fetched behind the ayah playing (see [_prefetchAround]). Without it
  /// each ayah downloads only as it is reached.
  TafsirPlaybackController({
    required AudioPlaybackService playback,
    required TafsirTimingDatabaseDataSource timings,
    required TafsirAudioStore store,
    Map<int, TafsirAudioStore> timedStores = const {},
    Map<TafsirReciter, TafsirAudioStore> perAyahReciters = const {},
    DownloadAmount Function()? downloadAmount,
    void Function(TafsirReciter reciter)? onReciterChosen,
    void Function(List<TafsirLineupEntry> lineup)? onLineupChosen,
    int reciterId = TafsirReciterTable.abdiqaniCayniId,
    String reciterName = TafsirReciterTable.abdiqaniCayniName,
  }) : _lineup = [
         TafsirLineupEntry(TafsirReciter(id: reciterId, name: reciterName)),
       ],
       _playback = playback,
       _timings = timings,
       _store = store,
       _timedStores = timedStores,
       _perAyah = perAyahReciters,
       _downloadAmount = downloadAmount,
       _onReciterChosen = onReciterChosen,
       _onLineupChosen = onLineupChosen;

  /// Told of the lead Sheikh each switch of lineup brings, so the choice can
  /// be kept for the next launch.
  final void Function(TafsirReciter reciter)? _onReciterChosen;

  /// Told of the whole lineup — every sheikh and his repeats — on each switch.
  final void Function(List<TafsirLineupEntry> lineup)? _onLineupChosen;

  final Map<int, TafsirAudioStore> _timedStores;
  final Map<TafsirReciter, TafsirAudioStore> _perAyah;
  final DownloadAmount Function()? _downloadAmount;

  /// The per-ayah sheikhs and the store each one's files download into — what
  /// the Audio Manager counts and deletes.
  Map<TafsirReciter, TafsirAudioStore> get perAyahReciters => _perAyah;

  /// The range [_prefetchAround] is fetching, or last fetched; null when none.
  DownloadRange? _prefetchRange;

  /// Bumped to call off the fetch of [_prefetchRange].
  int _prefetchRun = 0;

  void _cancelPrefetch() {
    _prefetchRun++;
    _prefetchRange = null;
    _timedAheadPage = null;
  }

  /// How many pages past the one sounding are fetched in the background.
  static const int _lookaheadPages = 3;

  /// The page whose look-ahead (see [_prefetchTimedAhead]) has been started.
  int? _timedAheadPage;

  /// For a timed sheikh, whose files each hold a whole hizb: fetches the files
  /// the next [_lookaheadPages] pages are in, in the background, once per page,
  /// so reaching the next hizb finds it on disk instead of waiting on a 50 MB
  /// download. The file playing is already here, and one already on disk — or
  /// already being fetched — costs nothing (see [TafsirAudioStore.ensureDownloaded]).
  /// A failure is left for playback to retry when it gets there.
  void _prefetchTimedAhead(TafsirTiming now) {
    final timedIds = [
      for (final entry in _lineup)
        if (_perAyahStoreOf(entry.reciter.id) == null) entry.reciter.id,
    ];
    if (timedIds.isEmpty) return;
    final quran = _playback.queue.quranMetadata;
    final page = quran.pageForAyah(now.surahNumber, now.ayahNumber);
    if (_timedAheadPage == page) return;
    _timedAheadPage = page;
    var last = page + _lookaheadPages;
    final totalPages = quran.getPages().length;
    if (last > totalPages) last = totalPages;
    if (last <= page) return; // the final page: nothing ahead
    // Not bumped: that would drop a file the previous page's look-ahead is
    // still fetching. Only [_cancelPrefetch] ends this.
    final run = _prefetchRun;
    final ahead = DownloadRange.pages(page + 1, last, quran);
    final probes = <(int, int)>[
      for (var n = page + 1; n <= last; n++)
        (quran.getPage(n).startSurahId, quran.getPage(n).startAyahNumber),
      (ahead.endSurah, ahead.endAyah),
    ];
    unawaited(() async {
      try {
        for (final reciter in timedIds) {
          await _fetchAheadFiles(probes, now.fileName, reciter, run);
        }
      } on Object catch (error) {
        debugPrint('TafsirPlaybackController: look-ahead: $error');
      }
    }());
  }

  Future<void> _fetchAheadFiles(
    List<(int, int)> probes,
    String playingFile,
    int reciter,
    int run,
  ) async {
    final files = <String>{};
    for (final (s, a) in probes) {
      final timing = await _timings.timingFor(
        reciterId: reciter,
        surahNumber: s,
        ayahNumber: a,
      );
      if (run != _prefetchRun) return;
      if (timing != null && timing.fileName != playingFile) {
        files.add(timing.fileName);
      }
    }
    for (final file in files) {
      try {
        await _storeOf(reciter).ensureDownloaded(
          file,
          isCancelled: () => run != _prefetchRun,
          keepAliveLabel: 'Downloading Tafsiir',
        );
      } catch (error) {
        if (run != _prefetchRun) return;
        debugPrint('TafsirPlaybackController: look-ahead of $file: $error');
      }
    }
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
    // Every per-ayah sheikh of the lineup, so each is on disk by the time his
    // turn on an ayah comes.
    final stores = <TafsirAudioStore>[];
    for (final entry in _lineup) {
      final perAyah = _perAyahStoreOf(entry.reciter.id);
      if (perAyah != null) stores.add(perAyah);
    }
    if (amount == null || stores.isEmpty) return;
    final quran = _playback.queue.quranMetadata;
    final current = _prefetchRange;
    if (current != null &&
        _contains(current, surah, ayah) &&
        !_lookaheadShort(current, surah, ayah)) {
      return;
    }

    final base = DownloadRange.forAmount(
      amount,
      surah: surah,
      ayah: ayah,
      quranMetadata: quran,
    );
    final range = _withLookahead(base, surah, ayah);
    final run = ++_prefetchRun;
    _prefetchRange = range;
    final ayahs = _ayahsIn(range);
    final at = ayahs.indexOf((surah, ayah));
    final ordered = [...ayahs.skip(at + 1), ...ayahs.take(at)];
    unawaited(() async {
      for (final (s, a) in ordered) {
        if (run != _prefetchRun) return;
        for (final store in stores) {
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
      }
    }());
  }

  /// Whether [current], though it holds [surah]:[ayah], ends fewer than
  /// [_lookaheadPages] pages past it — and so should be fetched again, wider.
  /// False when that cannot be told: the extra look-ahead is optional.
  bool _lookaheadShort(DownloadRange current, int surah, int ayah) {
    try {
      final quran = _playback.queue.quranMetadata;
      final page = quran.pageForAyah(surah, ayah);
      final endPage = quran.pageForAyah(current.endSurah, current.endAyah);
      return endPage - page < _lookaheadPages &&
          endPage < quran.getPages().length;
    } on Object {
      return false;
    }
  }

  /// [base] stretched to reach at least [_lookaheadPages] pages past the one
  /// [surah]:[ayah] is on (or to the end of the Mushaf); [base] itself if it
  /// already does, or if the pages cannot be worked out.
  DownloadRange _withLookahead(DownloadRange base, int surah, int ayah) {
    try {
      final quran = _playback.queue.quranMetadata;
      final page = quran.pageForAyah(surah, ayah);
      final totalPages = quran.getPages().length;
      final aheadPage = page + _lookaheadPages > totalPages
          ? totalPages
          : page + _lookaheadPages;
      final ahead = DownloadRange.pages(page, aheadPage, quran);
      if (_compare(
            (ahead.endSurah, ahead.endAyah),
            (base.endSurah, base.endAyah),
          ) <=
          0) {
        return base;
      }
      return DownloadRange(
        startSurah: base.startSurah,
        startAyah: base.startAyah,
        endSurah: ahead.endSurah,
        endAyah: ahead.endAyah,
      );
    } on Object {
      return base;
    }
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

  /// [reciterId]'s store, when he is a per-ayah sheikh; null for a timed one.
  TafsirAudioStore? _perAyahStoreOf(int reciterId) {
    for (final MapEntry(key: reciter, value: store) in _perAyah.entries) {
      if (reciter.id == reciterId) return store;
    }
    return null;
  }

  /// Where [reciterId]'s files are kept.
  TafsirAudioStore _storeOf(int reciterId) =>
      _perAyahStoreOf(reciterId) ?? _timedStores[reciterId] ?? _store;

  /// [surah]:[ayah] for the sheikh at [voice] of the lineup — a timing for a
  /// timed one; for a per-ayah one, the ayah's own file, played whole (only
  /// [TafsirTiming.fileName] and the ayah are read for it), or null past the
  /// end of the surah.
  Future<TafsirTiming?> _timingFor(int voice, int surah, int ayah) async {
    // The lineup may have been replaced while an earlier lookup awaited.
    if (voice >= _lineup.length) return null;
    final id = _lineup[voice].reciter.id;
    if (_perAyahStoreOf(id) == null) {
      return _timings.timingFor(
        reciterId: id,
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

  /// The ayah before [surah]:[ayah] for the sheikh at [voice], or null at 1:1.
  Future<TafsirTiming?> _timingBefore(int voice, int surah, int ayah) async {
    if (voice >= _lineup.length) return null;
    final id = _lineup[voice].reciter.id;
    if (_perAyahStoreOf(id) == null) {
      return _timings.timingBefore(
        reciterId: id,
        surahNumber: surah,
        ayahNumber: ayah,
      );
    }
    if (ayah > 1) return _timingFor(voice, surah, ayah - 1);
    if (surah > 1) {
      return _timingFor(voice, surah - 1, _ayahCount(surah - 1));
    }
    return null;
  }

  /// The first sheikh of the lineup, from [from] on, who has [surah]:[ayah] —
  /// and his timing for it. A sheikh without the ayah is skipped for it, never
  /// guessed at; null when none of them has it.
  Future<(int, TafsirTiming)?> _voiceFor(
    int surah,
    int ayah, {
    int from = 0,
  }) async {
    for (var voice = from; voice < _lineup.length; voice++) {
      final timing = await _timingFor(voice, surah, ayah);
      if (timing != null) return (voice, timing);
    }
    return null;
  }

  /// The latest ayah before [surah]:[ayah] that any sheikh of the lineup has,
  /// or null when none has an earlier one.
  Future<(int, int)?> _ayahBefore(int surah, int ayah) async {
    (int, int)? best;
    for (var voice = 0; voice < _lineup.length; voice++) {
      final timing = await _timingBefore(voice, surah, ayah);
      if (timing == null) continue;
      final at = (timing.surahNumber, timing.ayahNumber);
      if (best == null || _compare(at, best) > 0) best = at;
    }
    return best;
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

  /// The surah:ayah the session is on or about to play — set as soon as it is
  /// asked for, before any lookup or download, so a Sheikh switch mid-load
  /// still knows where to restart.
  (int, int)? _intent;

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

  /// How many passes the sounding sheikh's [_voicePass] is counted against —
  /// kept so a Repeat change made mid-pass is noticed when the pass ends.
  int _passesTarget = 1;

  /// Plays [surah]:[ayah]'s tafsir, downloading its file first if needed.
  ///
  /// Throws [TafsirUnavailableException] when this reciter has no timing for
  /// that ayah, or when the file cannot be fetched — the caller shows the
  /// message. Anything already sounding is stopped first, so a tap on Tafsiir
  /// always replaces the previous session rather than layering onto it.
  Future<void> playAyah(int surah, int ayah) async {
    final session = ++_session;
    _intent = (surah, ayah);
    // The queue's position is not moved for tafsir, so its range is not
    // dropped for a jump outside it unless done here.
    _playback.queue.dropRangeUnlessContains(AyahPosition(surah, ayah));
    _isActive = true;
    notifyListeners();
    await _playback.stop();
    if (session != _session) return;

    // Always from the lead sheikh: a fresh ayah starts the lineup over.
    final hit = await _voiceFor(surah, ayah);
    // Stopped, or replaced by another tap, during the lookup.
    if (session != _session) return;
    if (hit == null) {
      _isActive = false;
      _current = null;
      notifyListeners();
      throw TafsirUnavailableException(
        'Tafsiir for $surah:$ayah is not available yet.',
      );
    }
    await _play(hit.$2, session, voice: hit.$1);
  }

  /// True when a Tafsiir tap on [surah]:[ayah] would have to download: a
  /// lineup Sheikh who has that ayah does not have its file on disk yet.
  /// False when no Sheikh has the ayah — [playAyah] reports that itself.
  /// Nothing here downloads; the UI asks it so the reader can pick the Sheikh
  /// before any data is spent.
  Future<bool> needsDownloadAt(int surah, int ayah) async {
    for (var voice = 0; voice < _lineup.length; voice++) {
      final timing = await _timingFor(voice, surah, ayah);
      if (timing == null || voice >= _lineup.length) continue;
      final store = _storeOf(_lineup[voice].reciter.id);
      if (!await store.isDownloaded(timing.fileName)) return true;
    }
    return false;
  }

  /// Stops playback and cancels any automatic continuation, including one
  /// whose download is still in flight.
  Future<void> stop() async {
    _session++;
    _cancelPrefetch();
    _isActive = false;
    _intent = null;
    _current = null;
    _voiceIx = 0;
    _voicePass = 1;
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
        : await _ayahBefore(current.surahNumber, current.ayahNumber);
    if (session != _session) return;
    // The previous ayah — or this one again at the start — from the lead
    // sheikh: going back always begins that ayah's lineup afresh.
    final target = before ?? (current.surahNumber, current.ayahNumber);
    final hit = await _voiceFor(target.$1, target.$2);
    if (session != _session) return;
    if (hit == null) return;
    try {
      await _play(hit.$2, session, voice: hit.$1);
    } on TafsirUnavailableException catch (error) {
      debugPrint('TafsirPlaybackController: $error');
    }
  }

  /// The mini player's Repeat setting — the same one recitation reads, kept on
  /// the queue, so the button shows one value and it means the same thing for
  /// either. 1 is no repeat; [AudioQueue.infiniteRepeat] repeats forever.
  int get _repeatCount => _playback.queue.ayahRepeatCount;

  /// How many times the sheikh at [voice] explains an ayah: the Repeat setting
  /// (once under Repeat forever, where the lineup itself goes round), times
  /// his own lineup count.
  int _voiceTarget(int voice) {
    final repeat = _repeatCount;
    final each = repeat == AudioQueue.infiniteRepeat || repeat < 1 ? 1 : repeat;
    return each * _lineup[voice].repeats;
  }

  /// What follows an ayah whose segment has just played out: the same sheikh
  /// again while he has passes left, then the next sheikh of the lineup, and
  /// after the last of them the next ayah.
  ///
  /// A Repeat change made during the ayah applies the way it does for
  /// recitation (`AudioQueue.setAyahRepeatCount`): the pass that was playing
  /// counts as the first of the new count.
  Future<void> _afterSegment(
    TafsirTiming played,
    int session,
    int voice,
  ) async {
    if (session != _session) return;

    // 1. The sheikh who just finished makes his own further passes first: the
    // Repeat setting is how many times each sheikh explains the ayah. Repeat
    // forever plays each once, and the lineup goes round on the ayah forever.
    final repeat = _repeatCount;
    final repeatForever = repeat == AudioQueue.infiniteRepeat;
    final target = _voiceTarget(voice);
    if (target != _passesTarget) {
      _passesTarget = target;
      _voicePass = 1;
    }
    if (_voicePass < target) {
      try {
        await _play(played, session, voice: voice, voicePass: _voicePass + 1);
      } on TafsirUnavailableException catch (error) {
        debugPrint('TafsirPlaybackController: $error');
      }
      return;
    }

    // 2. Then the next sheikh of the lineup who has this ayah takes it.
    final nextVoice = await _voiceFor(
      played.surahNumber,
      played.ayahNumber,
      from: voice + 1,
    );
    if (session != _session) return;
    if (nextVoice != null) {
      try {
        await _play(nextVoice.$2, session, voice: nextVoice.$1);
      } on TafsirUnavailableException catch (error) {
        debugPrint('TafsirPlaybackController: $error');
      }
      return;
    }

    // 3. Every sheikh has had his turn: on to the next ayah — or, under Repeat
    // forever, round the lineup on this one again.
    if (repeatForever) {
      final again = await _voiceFor(played.surahNumber, played.ayahNumber);
      if (session != _session) return;
      if (again != null) {
        try {
          await _play(again.$2, session, voice: again.$1);
        } on TafsirUnavailableException catch (error) {
          debugPrint('TafsirPlaybackController: $error');
        }
        return;
      }
    }
    await _playNextAfter(played, session);
  }

  /// Loads [timing]'s file and plays its span, arranging for what follows it —
  /// see [_afterSegment].
  ///
  /// [voice] is the lineup sheikh whose recording [timing] is, and [voicePass]
  /// which of his passes at the ayah this is; pass 1 starts his count over.
  Future<void> _play(
    TafsirTiming timing,
    int session, {
    required int voice,
    int voicePass = 1,
  }) async {
    // A session that has been stopped or replaced must not touch the player: it
    // would leave it "preparing" for audio that is never coming.
    if (session != _session) return;
    if (voicePass == 1) _passesTarget = _voiceTarget(voice);
    _voiceIx = voice;
    _voicePass = voicePass;
    final voiceReciter = _lineup[voice].reciter;
    final isPerAyah = _perAyahStoreOf(voiceReciter.id) != null;
    _intent = (timing.surahNumber, timing.ayahNumber);
    // Live from here, not only once the audio starts: the reader keeps the
    // controller up through a download, and between ayahs there is no brief
    // "stopped" for the controls to react to.
    _playback.beginPreparing(
      surah: timing.surahNumber,
      ayah: timing.ayahNumber,
    );
    final String path;
    try {
      path = await _storeOf(voiceReciter.id).ensureDownloaded(
        timing.fileName,
        onProgress: _reportProgress,
        // Stop, or another ayah started, drops the file mid-download.
        isCancelled: () => session != _session,
        keepAliveLabel: 'Downloading Tafsiir',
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
    // Background fetches: whatever goes wrong in them must not touch playback.
    try {
      _prefetchAround(timing.surahNumber, timing.ayahNumber);
      _prefetchTimedAhead(timing);
    } on Object catch (error) {
      debugPrint('TafsirPlaybackController: look-ahead skipped: $error');
    }
    await _playback.playSegment(
      path: path,
      surah: timing.surahNumber,
      ayah: timing.ayahNumber,
      start: Duration(milliseconds: timing.startMs),
      // A per-ayah sheikh's file is the ayah: played to its own end.
      end: isPerAyah ? null : Duration(milliseconds: timing.endMs),
      onEnded: () => unawaited(_afterSegment(timing, session, voice)),
      reciterName: voiceReciter.name,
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
      final again = await _voiceFor(first.surah, first.ayah);
      if (session != _session) return;
      if (again != null) {
        try {
          await _play(again.$2, session, voice: again.$1);
        } on TafsirUnavailableException catch (error) {
          debugPrint('TafsirPlaybackController: $error');
        }
        return;
      }
    }
    // The next ayah is whatever any sheikh of the lineup has, and it starts
    // with the first of them that does.
    final next = atRangeEnd
        ? null
        : await _voiceFor(played.surahNumber, played.ayahNumber + 1) ??
              await _voiceFor(played.surahNumber + 1, 1);
    if (session != _session) return;

    if (next == null) {
      // The end of what this reciter has recorded. After a segment ends on its
      // own playback has already stopped itself; only a Next press has to.
      if (stopAtEnd) await _playback.stop();
      _isActive = false;
      _current = null;
      _voiceIx = 0;
      _voicePass = 1;
      notifyListeners();
      debugPrint(
        'TafsirPlaybackController: no timing after '
        '${played.surahNumber}:${played.ayahNumber} — stopping',
      );
      return;
    }

    try {
      await _play(next.$2, session, voice: next.$1);
    } on TafsirUnavailableException catch (error) {
      // A continuation has no caller to throw to; the session ends where the
      // audio ran out, with the reason in the log rather than as a crash.
      debugPrint('TafsirPlaybackController: $error');
      // A dropped connection often comes straight back: try the next ayah once
      // more before giving up, unless Stop was pressed meanwhile.
      final failure = error.downloadFailure;
      final transient =
          failure == TafsirDownloadFailure.noInternet ||
          failure == TafsirDownloadFailure.tooSlow ||
          failure == TafsirDownloadFailure.serverUnavailable ||
          failure == TafsirDownloadFailure.interrupted;
      if (!transient) return;
      await Future<void>.delayed(const Duration(seconds: 3));
      if (session != _session) return;
      _isActive = true;
      try {
        await _play(next.$2, session, voice: next.$1);
      } on TafsirUnavailableException catch (retryError) {
        debugPrint('TafsirPlaybackController: retry failed: $retryError');
      }
    }
  }
}
