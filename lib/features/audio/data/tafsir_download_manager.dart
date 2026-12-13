import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/platform/download_keep_alive.dart';
import '../domain/ayah_position.dart';
import '../domain/free_space_provider.dart';
import '../domain/insufficient_storage_exception.dart';
import 'tafsir_audio_store.dart';
import 'tafsir_timing_database_data_source.dart';
import 'tafsir_timing_table.dart';

/// One downloadable tafsir file: the tafsir of one hizb, or one lesson.
@immutable
class TafsirPart {
  final String fileName;

  /// The hizb or lesson this file is, read from its name
  /// (`Tafsiirka_Xisbiga_12-aad.mp3` and `12.opus` are 12).
  final int number;

  /// The first and last ayah whose tafsir is in this file.
  final AyahPosition first;
  final AyahPosition last;

  const TafsirPart({
    required this.fileName,
    required this.number,
    required this.first,
    required this.last,
  });
}

/// Downloads and deletes a tafsir reciter's files in bulk: one part, every
/// part at once, or all of it gone again.
///
/// The Tafsiir button already downloads the one file an ayah needs the first
/// time it is played. This is for the reader who wants the whole tafsir on
/// the phone ahead of time — for a journey, or to listen without data. Held
/// for the life of the app rather than by the screen that shows it, so a
/// download carries on while the reader goes back to reading, and the screen
/// finds it still running when reopened.
///
/// One download at a time, the way `ReciterSurahsScreen` runs recitation
/// downloads: every file is ~56 MB, so two in parallel would only split the
/// same connection between them.
class TafsirDownloadManager extends ChangeNotifier {
  /// The average size of one of Sheekh Abdiqani's parts — 3.36 GB over the 60
  /// files on the server.
  static const int approxPartBytes = 56 * 1000 * 1000;

  /// Space left free on top of the download itself, so filling the phone to
  /// the last byte never becomes the thing this download does.
  static const int _spaceMarginBytes = 200 * 1024 * 1024;

  final TafsirAudioStore _store;
  final TafsirTimingDatabaseDataSource _timings;
  final FreeSpaceProvider _freeSpace;
  final int reciterId;
  final String reciterName;

  /// The average size of one part, used to estimate what a download will take
  /// before any of it has been fetched.
  final int partBytes;

  /// Whether a part is one hizb, rather than a lesson of no fixed length.
  bool get partsAreHizbs => reciterId == TafsirReciterTable.abdiqaniCayniId;

  /// Where an unfinished [downloadAll] is remembered, so a run the system
  /// killed resumes on the next launch ([resumePending]).
  final SharedPreferences? _prefs;
  static const String pendingKey = 'tafsir_download_all_pending';

  /// Sheekh Abdiqani's keeps the key it had when he was the only one.
  String get _pendingKey =>
      partsAreHizbs ? pendingKey : '${pendingKey}_$reciterId';

  TafsirDownloadManager({
    required TafsirAudioStore store,
    required TafsirTimingDatabaseDataSource timings,
    required FreeSpaceProvider freeSpace,
    SharedPreferences? prefs,
    this.reciterId = TafsirReciterTable.abdiqaniCayniId,
    this.reciterName = TafsirReciterTable.abdiqaniCayniName,
    this.partBytes = approxPartBytes,
  }) : _store = store,
       _timings = timings,
       _freeSpace = freeSpace,
       _prefs = prefs;

  /// Carries on a [downloadAll] the app was closed or killed during, from
  /// the parts already on the phone. A no-op when none was.
  Future<void> resumePending() async {
    if (_prefs?.getBool(_pendingKey) != true) return;
    try {
      await downloadAll();
    } on Object catch (error) {
      debugPrint('TafsirDownloadManager: resume failed ($error)');
    }
  }

  List<TafsirPart>? _parts;
  final Set<String> _downloaded = {};

  /// Every part, in Mushaf order, or null until [refresh] has read them.
  List<TafsirPart>? get parts => _parts;

  bool isDownloaded(TafsirPart part) => _downloaded.contains(part.fileName);

  int get downloadedCount => _downloaded.length;

  /// The parts not on the phone yet.
  List<TafsirPart> get remainingParts => [
    for (final part in _parts ?? const <TafsirPart>[])
      if (!isDownloaded(part)) part,
  ];

  /// The part downloading right now, if any.
  String? _currentFile;
  String? get currentFile => _currentFile;

  /// How much of [currentFile] has arrived, 0 → 1.
  double _currentFraction = 0;

  /// True while [downloadAll] is working through the list.
  bool _downloadingAll = false;
  bool get isDownloadingAll => _downloadingAll;

  /// How many parts this [downloadAll] run set out to fetch, and has fetched.
  int _runTotal = 0;
  int _runDone = 0;
  int get runTotal => _runTotal;

  /// The 1-based position of the part [downloadAll] is on.
  int get runPosition => _runDone + 1;

  bool _cancelRequested = false;

  bool get isBusy => _currentFile != null || _downloadingAll;

  /// Progress of the part downloading now, or null when nothing is.
  double? get currentProgress => _currentFile == null ? null : _currentFraction;

  /// Progress of the whole [downloadAll] run, or null outside one.
  double? get allProgress {
    if (!_downloadingAll || _runTotal == 0) return null;
    return ((_runDone + _currentFraction) / _runTotal).clamp(0.0, 1.0);
  }

  /// Why the last download stopped, if it failed — kept so the screen can
  /// say so even when the reader was elsewhere when it happened. Cleared by
  /// the next download.
  TafsirDownloadFailure? _lastFailure;
  TafsirDownloadFailure? get lastFailure => _lastFailure;

  /// Reads the parts and which of them are already downloaded.
  ///
  /// Cheap enough to call every time the screen opens: one grouped query and
  /// one file check per part. Also what notices a file the Tafsiir button
  /// downloaded on its own since the last look.
  Future<void> refresh() async {
    final spans = await _timings.fileSpansForReciter(reciterId);
    final parts = [
      for (final span in spans)
        TafsirPart(
          fileName: span.fileName,
          number: _partNumber(span.fileName) ?? 0,
          first: span.first,
          last: span.last,
        ),
    ];
    final downloaded = <String>{};
    for (final part in parts) {
      if (await _store.isDownloaded(part.fileName)) {
        downloaded.add(part.fileName);
      }
    }
    _parts = parts;
    _downloaded
      ..clear()
      ..addAll(downloaded);
    notifyListeners();
  }

  /// Total bytes of every downloaded part.
  Future<int> downloadedBytes() async {
    var total = 0;
    for (final name in _downloaded) {
      total += await _store.sizeOf(name);
    }
    return total;
  }

  /// Throws [InsufficientStorageException] when the phone cannot hold every
  /// remaining part — checked before [downloadAll] starts, so a download that
  /// could never finish is not begun.
  Future<void> ensureSpaceForAll() async {
    final needed = remainingParts.length * partBytes;
    if (needed == 0) return;
    final free = await _freeSpace.freeBytesAt(_store.directory.parent.path);
    if (free < needed + _spaceMarginBytes) {
      throw InsufficientStorageException(
        bytesNeeded: needed,
        bytesAvailable: free,
      );
    }
  }

  /// Downloads every part not on the phone yet, one after another.
  ///
  /// Stops at the first failure and rethrows it as a
  /// [TafsirDownloadException], leaving what finished in place: running it
  /// again picks up at the part that failed. [cancel] stops it quietly.
  Future<void> downloadAll() async {
    if (isBusy) return;
    if (_parts == null) await refresh();
    final queue = remainingParts;
    if (queue.isEmpty) return;

    _downloadingAll = true;
    _runTotal = queue.length;
    _runDone = 0;
    _cancelRequested = false;
    _lastFailure = null;
    notifyListeners();
    await _prefs?.setBool(_pendingKey, true);
    var finished = false;
    try {
      await _keepAlive('Downloading Tafsiir', () => allProgress, () async {
        for (final part in queue) {
          if (_cancelRequested) break;
          await _fetch(part);
          _runDone++;
          notifyListeners();
        }
      });
      finished = !_cancelRequested;
      if (finished) {
        DownloadKeepAlive.instance.notifyFinished(
          'Tafsiir',
          'Download complete',
        );
      }
    } on TafsirDownloadCancelled {
      // Asked for — nothing to report.
    } on TafsirDownloadException {
      // Left for the next launch to pick up, as for a run the system killed:
      // a phone that was offline has usually come back by then.
      finished = false;
      DownloadKeepAlive.instance.notifyFinished(
        'Tafsiir',
        'Download stopped — open the app to retry',
      );
      rethrow;
    } finally {
      // Kept only for a run that did not end on purpose.
      if (finished || _cancelRequested) await _prefs?.remove(_pendingKey);
      _downloadingAll = false;
      _runTotal = 0;
      _runDone = 0;
      _endFetch();
    }
  }

  /// Downloads one part.
  Future<void> downloadPart(TafsirPart part) async {
    if (isBusy || isDownloaded(part)) return;
    _cancelRequested = false;
    _lastFailure = null;
    try {
      await _keepAlive(
        'Downloading Tafsiir',
        () => currentProgress,
        () => _fetch(part),
      );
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
    String label,
    double? Function() progress,
    Future<void> Function() body,
  ) => DownloadKeepAlive.instance.track(label, (report) {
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

  Future<void> deletePart(TafsirPart part) async {
    if (_currentFile == part.fileName) return;
    await _store.delete(part.fileName);
    _downloaded.remove(part.fileName);
    notifyListeners();
  }

  /// Deletes every downloaded part. A no-op while a download is running, so
  /// it can never pull a file out from under it.
  Future<void> deleteAll() async {
    if (isBusy) return;
    for (final name in _downloaded.toList()) {
      await _store.delete(name);
    }
    _downloaded.clear();
    notifyListeners();
  }

  Future<void> _fetch(TafsirPart part) async {
    _currentFile = part.fileName;
    _currentFraction = 0;
    notifyListeners();
    try {
      await _store.ensureDownloaded(
        part.fileName,
        onProgress: _reportProgress,
        isCancelled: () => _cancelRequested,
      );
    } on TafsirDownloadException catch (error) {
      _lastFailure = error.reason;
      rethrow;
    }
    _downloaded.add(part.fileName);
  }

  void _endFetch() {
    _currentFile = null;
    _currentFraction = 0;
    _cancelRequested = false;
    notifyListeners();
  }

  /// Publishes progress only when it moves by a whole percent: a 56 MB body
  /// arrives in thousands of chunks, far more often than a ring can show.
  void _reportProgress(int received, int? total) {
    if (total == null || total <= 0) return;
    final fraction = received / total;
    if ((fraction - _currentFraction) * 100 < 1 && fraction < 1) return;
    _currentFraction = fraction;
    notifyListeners();
  }

  static final RegExp _digits = RegExp(r'\d+');

  static int? _partNumber(String fileName) {
    final match = _digits.firstMatch(fileName);
    return match == null ? null : int.tryParse(match.group(0)!);
  }
}
