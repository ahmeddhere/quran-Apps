import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/platform/download_keep_alive.dart';
import '../../quran/domain/surah.dart';
import '../domain/audio_download_failed_exception.dart';
import '../domain/audio_downloader.dart';
import '../domain/reciter.dart';
import 'audio_manager_controller.dart';

/// One queued or running Audio Manager download: one Surah of a reciter, or
/// every Surah of him when [surah] is null.
@immutable
class ReciterDownloadJob {
  final Reciter reciter;
  final int? surah;

  /// A job for the reciter's quran.app timing database alone.
  final bool isDatabase;

  const ReciterDownloadJob(this.reciter, this.surah) : isDatabase = false;

  const ReciterDownloadJob.database(this.reciter)
    : surah = null,
      isDatabase = true;

  bool get isAll => surah == null && !isDatabase;

  /// What it is saved under, so a run the system killed resumes on launch.
  String get key =>
      isDatabase ? _databaseKeyOf(reciter.id) : _keyOf(reciter.id, surah);

  static String _keyOf(int reciterId, int? surah) =>
      '$reciterId:${surah ?? 'all'}';

  static String _databaseKeyOf(int reciterId) => '$reciterId:db';

  bool sameAs(int reciterId, int? surah) =>
      !isDatabase && reciter.id == reciterId && this.surah == surah;

  /// Whether this job also fetches [surah] of [reciterId].
  bool covers(int reciterId, int surah) =>
      !isDatabase && reciter.id == reciterId && (isAll || this.surah == surah);
}

/// The Audio Manager's recitation downloads — a Surah of a reciter, or all of
/// him — held for the life of the app rather than by `ReciterSurahsScreen`.
///
/// So a download carries on when the reader leaves the screen, and the
/// screen finds it (with its progress) when opened again; a second tap on
/// the same Surah, or on one an "all" run already covers, is a no-op instead
/// of a second run over the same files. Jobs run one after another — they
/// share one connection — under one foreground service for the whole queue,
/// so the queue goes on with the app backgrounded (see [DownloadKeepAlive]).
///
/// Each job resumes from the files already on disk, so cancelling and
/// downloading again is a pause and resume. A job that fails after the
/// strategy's own retries stays listed as failed until it is queued again.
/// The queue is saved, so a run the system killed picks up again on the next
/// launch ([resumePending]).
class ReciterDownloadManager extends ChangeNotifier {
  static const String pendingKey = 'reciter_downloads_pending';

  final AudioManagerController _audio;
  final SharedPreferences? _prefs;

  ReciterDownloadManager({
    required AudioManagerController audio,
    SharedPreferences? prefs,
  }) : _audio = audio,
       _prefs = prefs;

  final List<ReciterDownloadJob> _queue = [];
  ReciterDownloadJob? _current;
  double? _currentProgress;
  bool _cancelCurrent = false;

  /// The whole-surah file in flight: which surah, bytes in, and its size.
  ({int surah, int received, int? total})? _currentBytes;

  /// Jobs that failed, and why — kept so the screen can say so even if the
  /// reader was elsewhere when it happened. Cleared when queued again.
  final Map<String, Object> _failures = {};

  /// Bumped whenever a job ends, so a screen knows to re-read what is on
  /// disk.
  int _revision = 0;
  int get revision => _revision;

  ReciterDownloadJob? get current => _current;

  bool get isBusy => _current != null;

  /// Whether [reciterId]'s Surah [surah] (or his whole catalog, when null) is
  /// downloading right now.
  bool isDownloading(int reciterId, {int? surah}) =>
      _current?.sameAs(reciterId, surah) ?? false;

  /// Whether it is waiting its turn.
  bool isQueued(int reciterId, {int? surah}) =>
      _queue.any((job) => job.sameAs(reciterId, surah));

  /// Whether an "all" job for [reciterId] is running or waiting — which
  /// already fetches every one of his Surahs.
  bool hasAllJob(int reciterId) =>
      (_current != null &&
          _current!.isAll &&
          _current!.reciter.id == reciterId) ||
      _queue.any((job) => job.isAll && job.reciter.id == reciterId);

  /// Progress of the job running now, 0 → 1, if it is this one.
  double? progressOf(int reciterId, {int? surah}) =>
      isDownloading(reciterId, surah: surah) ? (_currentProgress ?? 0) : null;

  /// Bytes of the surah file [reciterId]'s current job is fetching — for
  /// "Downloaded X MB / Y MB of surah N". Null when none is in flight.
  ({int surah, int received, int? total})? bytesOf(int reciterId) =>
      _current?.reciter.id == reciterId ? _currentBytes : null;

  bool isDownloadingDatabase(int reciterId) =>
      (_current?.isDatabase ?? false) && _current!.reciter.id == reciterId;

  bool isDatabaseQueued(int reciterId) =>
      _queue.any((job) => job.isDatabase && job.reciter.id == reciterId);

  double? databaseProgressOf(int reciterId) =>
      isDownloadingDatabase(reciterId) ? (_currentProgress ?? 0) : null;

  Object? databaseFailureOf(int reciterId) =>
      _failures[ReciterDownloadJob._databaseKeyOf(reciterId)];

  /// Queues [reciter]'s quran.app timing database (see
  /// `AudioManagerController.downloadTimingDatabase`).
  void downloadDatabase(Reciter reciter) {
    if (isDownloadingDatabase(reciter.id) || isDatabaseQueued(reciter.id)) {
      return;
    }
    _enqueue(ReciterDownloadJob.database(reciter));
  }

  /// Why this job last failed, or null if it did not.
  Object? failureOf(int reciterId, {int? surah}) =>
      _failures[ReciterDownloadJob._keyOf(reciterId, surah)];

  /// Queues [surah] of [reciter]. A no-op if it, or an "all" job of his, is
  /// already running or waiting.
  void downloadSurah(Reciter reciter, Surah surah) {
    if (_current?.covers(reciter.id, surah.number) ?? false) return;
    if (_queue.any((job) => job.covers(reciter.id, surah.number))) return;
    _enqueue(ReciterDownloadJob(reciter, surah.number));
  }

  /// Queues every Surah of [reciter], replacing his single-Surah jobs still
  /// waiting (the one running, if any, finishes first).
  void downloadAll(Reciter reciter) {
    if (hasAllJob(reciter.id)) return;
    _queue.removeWhere((job) => job.reciter.id == reciter.id);
    _enqueue(ReciterDownloadJob(reciter, null));
  }

  /// Stops [reciterId]'s Surah [surah] (or all of him): drops it from the
  /// queue, or stops it mid-run keeping what already arrived — downloading
  /// it again carries on from there.
  void cancel(int reciterId, {int? surah}) {
    if (_current?.sameAs(reciterId, surah) ?? false) {
      _cancelCurrent = true;
      final downloader = _audio.downloader;
      if (downloader is AbortableAudioDownloader) downloader.abortInFlight();
      notifyListeners();
      return;
    }
    final before = _queue.length;
    _queue.removeWhere((job) => job.sameAs(reciterId, surah));
    if (_queue.length != before) {
      unawaited(_save());
      notifyListeners();
    }
  }

  /// Restarts the downloads the queue held when the app last stopped — the
  /// system killing it mid-run, or the reader swiping it away. Files already
  /// on disk are skipped, so this continues where they left off.
  void resumePending() {
    final saved = _prefs?.getStringList(pendingKey) ?? const <String>[];
    if (saved.isEmpty) return;
    final reciters = {for (final r in _audio.allReciters) r.id: r};
    final surahs = {for (final s in _audio.surahs) s.number: s};
    for (final key in saved) {
      final parts = key.split(':');
      if (parts.length != 2) continue;
      final reciter = reciters[int.tryParse(parts[0])];
      if (reciter == null) continue;
      if (parts[1] == 'all') {
        downloadAll(reciter);
      } else if (parts[1] == 'db') {
        downloadDatabase(reciter);
      } else {
        final surah = surahs[int.tryParse(parts[1])];
        if (surah != null) downloadSurah(reciter, surah);
      }
    }
  }

  void _enqueue(ReciterDownloadJob job) {
    _queue.add(job);
    _failures.remove(job.key);
    unawaited(_save());
    notifyListeners();
    if (_current == null) unawaited(_runQueue());
  }

  /// Works through the queue under one keep-alive: stopping the service
  /// between jobs could leave the next one without it, since Android will
  /// not start it again from the background.
  Future<void> _runQueue() async {
    if (_current != null || _queue.isEmpty) return;
    ReciterDownloadJob? lastDone;
    ReciterDownloadJob? lastFailed;
    await DownloadKeepAlive.instance.track(
      'Downloading ${_queue.first.reciter.name}',
      (report) async {
        void onChange() => report(_currentProgress);
        addListener(onChange);
        try {
          while (_queue.isNotEmpty) {
            final job = _queue.removeAt(0);
            final ok = await _runJob(job);
            if (ok) lastDone = job;
            if (_failures.containsKey(job.key)) lastFailed = job;
          }
        } finally {
          removeListener(onChange);
        }
      },
    );
    final failed = lastFailed;
    final done = lastDone;
    if (failed != null) {
      DownloadKeepAlive.instance.notifyFinished(
        failed.reciter.name,
        'Download stopped — open the app to retry',
      );
    } else if (done != null) {
      DownloadKeepAlive.instance.notifyFinished(
        done.reciter.name,
        'Download complete',
      );
    }
  }

  /// One job. True when every file it needs is on disk.
  Future<bool> _runJob(ReciterDownloadJob job) async {
    _current = job;
    _currentProgress = 0;
    _cancelCurrent = false;
    notifyListeners();
    var ok = false;
    try {
      // Within a file too, where the downloader can say: a gapless surah is
      // one file, so whole files alone would read 0 until it was all in.
      void onFraction(double fraction) {
        _currentProgress = fraction;
        notifyListeners();
      }

      if (job.isDatabase) {
        await _audio.downloadTimingDatabase(
          job.reciter,
          onBytes: (received, total) {
            if (total == null || total <= 0) return;
            onFraction((received / total).clamp(0.0, 1.0));
          },
        );
        return ok = true;
      }

      // As quran_android does: a gapless reciter's timing database comes
      // with its first surah. Not fatal — the synced timings still play.
      if (_audio.hasTimingDatabase(job.reciter) &&
          !_audio.isTimingDatabaseDownloaded(job.reciter)) {
        try {
          await _audio.downloadTimingDatabase(job.reciter);
        } catch (error) {
          debugPrint('ReciterDownloadManager: no timing database ($error)');
        }
      }

      // Not notified on its own: the fraction callback right beside it is.
      void onSurahBytes(int surah, int received, int? total) {
        _currentBytes = (surah: surah, received: received, total: total);
      }

      final surah = job.surah;
      final strategy = surah == null
          ? _audio.strategyForAllSurahs(
              job.reciter,
              onFraction: onFraction,
              onSurahBytes: onSurahBytes,
              isCancelled: () => _cancelCurrent,
            )
          : _audio.strategyForSurah(
              job.reciter,
              _audio.surahs.firstWhere((s) => s.number == surah),
              onFraction: onFraction,
              onSurahBytes: onSurahBytes,
              isCancelled: () => _cancelCurrent,
            );
      ok = await strategy.downloadFiles();
      if (!ok && !_cancelCurrent) throw const AudioDownloadFailedException();
    } catch (error) {
      debugPrint('ReciterDownloadManager: ${job.key} failed ($error)');
      _failures[job.key] = error;
    } finally {
      _current = null;
      _currentProgress = null;
      _currentBytes = null;
      _cancelCurrent = false;
      _revision++;
      unawaited(_save());
      notifyListeners();
    }
    return ok;
  }

  Future<void> _save() async {
    final prefs = _prefs;
    if (prefs == null) return;
    final keys = [?_current?.key, for (final job in _queue) job.key];
    if (keys.isEmpty) {
      await prefs.remove(pendingKey);
    } else {
      await prefs.setStringList(pendingKey, keys);
    }
  }
}
