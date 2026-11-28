import 'package:flutter/foundation.dart';

import '../../../core/platform/download_keep_alive.dart';
import '../../quran/domain/surah.dart';
import 'per_ayah_tafsir_reciters.dart';
import 'tafsir_audio_store.dart';

/// Downloads and deletes a per-ayah tafsir sheikh's audio a whole Surah at a
/// time: the Surah's ayah files go together, so to the reader a Surah is one
/// download, one progress ring and one delete, the way a hizb is for Sheekh
/// Ali (`TafsirDownloadManager`).
///
/// Held for the life of the app, one per sheikh (see [forStore]), so a
/// download carries on while the reader is back to reading and the screen
/// finds it still running when reopened. One Surah at a time, one file at a
/// time: two in parallel would only split the same connection.
class PerAyahTafsirDownloadManager extends ChangeNotifier {
  final TafsirAudioStore _store;
  final List<Surah> _surahs;

  PerAyahTafsirDownloadManager({
    required TafsirAudioStore store,
    required List<Surah> surahs,
  }) : _store = store,
       _surahs = surahs;

  static final Expando<PerAyahTafsirDownloadManager> _instances = Expando();

  /// The manager of [store]'s sheikh, made the first time it is asked for.
  static PerAyahTafsirDownloadManager forStore(
    TafsirAudioStore store,
    List<Surah> surahs,
  ) => _instances[store] ??= PerAyahTafsirDownloadManager(
    store: store,
    surahs: surahs,
  );

  /// How many of each Surah's ayahs are on the phone, by Surah number.
  final Map<int, int> _downloaded = {};
  bool _loaded = false;

  /// False until [refresh] has read what is on the phone.
  bool get isLoaded => _loaded;

  List<Surah> get surahs => _surahs;

  int downloadedAyahs(Surah surah) => _downloaded[surah.number] ?? 0;

  bool isComplete(Surah surah) => downloadedAyahs(surah) >= surah.ayahCount;

  /// Ayahs on the phone, all Surahs together.
  int get totalDownloadedAyahs =>
      _downloaded.values.fold(0, (sum, count) => sum + count);

  /// The Surahs not whole on the phone yet.
  List<Surah> get remainingSurahs => [
    for (final surah in _surahs)
      if (!isComplete(surah)) surah,
  ];

  /// The Surah downloading right now, if any.
  int? _currentSurah;
  int? get currentSurah => _currentSurah;

  /// Ayahs of [_currentSurah] fetched so far, and how much of the one
  /// arriving has come, 0 → 1.
  int _ayahsDone = 0;
  double _fileFraction = 0;

  bool _downloadingAll = false;
  bool get isDownloadingAll => _downloadingAll;

  /// How many Surahs this [downloadAll] run set out to fetch, and has fetched.
  int _runTotal = 0;
  int _runDone = 0;

  bool _cancelRequested = false;

  bool get isBusy => _currentSurah != null || _downloadingAll;

  /// Progress of the Surah downloading now, or null when nothing is.
  double? get currentProgress {
    final number = _currentSurah;
    if (number == null) return null;
    final count = _surahs[number - 1].ayahCount;
    return ((_ayahsDone + _fileFraction) / count).clamp(0.0, 1.0);
  }

  /// Progress of the whole [downloadAll] run, or null outside one.
  double? get allProgress {
    if (!_downloadingAll || _runTotal == 0) return null;
    return ((_runDone + (currentProgress ?? 0)) / _runTotal).clamp(0.0, 1.0);
  }

  /// Why the last download stopped, if it failed. Cleared by the next one.
  TafsirDownloadFailure? _lastFailure;
  TafsirDownloadFailure? get lastFailure => _lastFailure;

  /// Reads which ayah files are on the phone — also what notices the ones
  /// playback fetched on its own since the last look.
  Future<void> refresh() async {
    final counts = <int, int>{};
    for (final name in await _store.downloadedFileNames()) {
      final number = name.length >= 3
          ? int.tryParse(name.substring(0, 3))
          : null;
      if (number == null || number < 1 || number > _surahs.length) continue;
      counts[number] = (counts[number] ?? 0) + 1;
    }
    _downloaded
      ..clear()
      ..addAll(counts);
    _loaded = true;
    notifyListeners();
  }

  /// Total bytes of every downloaded ayah.
  Future<int> downloadedBytes() async {
    var total = 0;
    for (final surah in _surahs) {
      if (downloadedAyahs(surah) == 0) continue;
      for (var ayah = 1; ayah <= surah.ayahCount; ayah++) {
        total += await _store.sizeOf(_fileName(surah, ayah));
      }
    }
    return total;
  }

  /// Downloads every Surah not whole on the phone yet, one after another.
  ///
  /// Stops at the first failure and rethrows it as a
  /// [TafsirDownloadException], leaving what arrived in place: running it
  /// again picks up at the ayah that failed. [cancel] stops it quietly.
  Future<void> downloadAll() async {
    if (isBusy) return;
    final queue = remainingSurahs;
    if (queue.isEmpty) return;

    _downloadingAll = true;
    _runTotal = queue.length;
    _runDone = 0;
    _cancelRequested = false;
    _lastFailure = null;
    notifyListeners();
    try {
      await _keepAlive(() => allProgress, () async {
        for (final surah in queue) {
          if (_cancelRequested) break;
          await _fetch(surah);
          _runDone++;
          notifyListeners();
        }
      });
      if (!_cancelRequested) {
        DownloadKeepAlive.instance.notifyFinished(
          'Tafsiir',
          'Download complete',
        );
      }
    } on TafsirDownloadCancelled {
      // Asked for — nothing to report.
    } on TafsirDownloadException {
      DownloadKeepAlive.instance.notifyFinished(
        'Tafsiir',
        'Download stopped — open the app to retry',
      );
      rethrow;
    } finally {
      _downloadingAll = false;
      _runTotal = 0;
      _runDone = 0;
      _endFetch();
    }
  }

  /// Downloads the ayahs of [surah] that are not on the phone yet.
  Future<void> downloadSurah(Surah surah) async {
    if (isBusy || isComplete(surah)) return;
    _cancelRequested = false;
    _lastFailure = null;
    try {
      await _keepAlive(() => currentProgress, () => _fetch(surah));
    } on TafsirDownloadCancelled {
      // Asked for — nothing to report.
    } finally {
      _endFetch();
    }
  }

  /// Runs [body] as a foreground service (see [DownloadKeepAlive]) so the
  /// download goes on with the app backgrounded or closed, mirroring
  /// [progress] into its notification.
  Future<void> _keepAlive(
    double? Function() progress,
    Future<void> Function() body,
  ) => DownloadKeepAlive.instance.track('Downloading Tafsiir', (report) {
    void onChange() => report(progress());
    addListener(onChange);
    return body().whenComplete(() => removeListener(onChange));
  });

  /// Stops the download in progress, part-way through its current file.
  void cancel() {
    if (!isBusy) return;
    _cancelRequested = true;
    notifyListeners();
  }

  /// Deletes every downloaded ayah of [surah]. A no-op while a download runs,
  /// so it can never pull a file out from under it.
  Future<void> deleteSurah(Surah surah) async {
    if (isBusy) return;
    await _deleteFiles(surah);
    _downloaded.remove(surah.number);
    notifyListeners();
  }

  /// Deletes everything downloaded. A no-op while a download runs.
  Future<void> deleteAll() async {
    if (isBusy) return;
    for (final surah in _surahs) {
      if (downloadedAyahs(surah) > 0) await _deleteFiles(surah);
    }
    _downloaded.clear();
    notifyListeners();
  }

  Future<void> _deleteFiles(Surah surah) async {
    for (var ayah = 1; ayah <= surah.ayahCount; ayah++) {
      await _store.delete(_fileName(surah, ayah));
    }
  }

  static String _fileName(Surah surah, int ayah) =>
      PerAyahTafsirReciter.fileNameFor(surah.number, ayah);

  Future<void> _fetch(Surah surah) async {
    _currentSurah = surah.number;
    _ayahsDone = 0;
    _fileFraction = 0;
    notifyListeners();
    try {
      for (var ayah = 1; ayah <= surah.ayahCount; ayah++) {
        if (_cancelRequested) throw const TafsirDownloadCancelled();
        final name = _fileName(surah, ayah);
        if (!await _store.isDownloaded(name)) {
          try {
            await _store.ensureDownloaded(
              name,
              onProgress: _reportProgress,
              isCancelled: () => _cancelRequested,
            );
          } on TafsirDownloadException catch (error) {
            _lastFailure = error.reason;
            rethrow;
          }
        }
        _ayahsDone = ayah;
        _fileFraction = 0;
        notifyListeners();
      }
    } finally {
      // Whatever arrived stays: count it from disk, not from how far the loop
      // got, so a Surah stopped half-way shows what it really holds.
      var count = 0;
      for (var ayah = 1; ayah <= surah.ayahCount; ayah++) {
        if (await _store.isDownloaded(_fileName(surah, ayah))) count++;
      }
      if (count == 0) {
        _downloaded.remove(surah.number);
      } else {
        _downloaded[surah.number] = count;
      }
    }
  }

  void _endFetch() {
    _currentSurah = null;
    _ayahsDone = 0;
    _fileFraction = 0;
    _cancelRequested = false;
    notifyListeners();
  }

  /// Publishes progress only when it moves by a whole percent of the file.
  void _reportProgress(int received, int? total) {
    if (total == null || total <= 0) return;
    final fraction = received / total;
    if ((fraction - _fileFraction) * 100 < 1 && fraction < 1) return;
    _fileFraction = fraction;
    notifyListeners();
  }
}
