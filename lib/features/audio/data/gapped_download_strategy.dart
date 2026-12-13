import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:path/path.dart' as p;

import '../../quran/domain/quran_metadata_repository.dart';
import '../domain/audio_download_repository.dart';
import '../domain/audio_downloader.dart';
import '../domain/audio_file_naming.dart';
import '../domain/audio_format.dart';
import '../domain/audio_size_estimate.dart';
import '../domain/download_strategy.dart';
import '../domain/local_audio_files.dart';
import '../domain/reciter.dart';
import '../domain/storage_checker.dart';
import 'mp3_layout.dart';
import 'recitation_timings.dart';

/// Downloads one EveryAyah/data file per ayah in `[startSurah:startAyah,
/// endSurah:endAyah]`, inclusive, for [reciter].
///
/// An [Reciter.isGapless] reciter only has whole-surah files (`SSS.opus` or
/// `SSS.mp3`, see [surahAudioFormatFor]; up to ~124 MB as MP3, about half
/// that as Opus). A surah already on disk in either format is skipped, so an
/// MP3 fetched before Opus support is never fetched again. A surah the range covers whole is fetched as that file; one
/// it covers only part of — a page or a juz inside Al-Baqarah — is fetched
/// an ayah at a time, each ayah cut out of the surah file by HTTP range at
/// its [timings] span and saved as its own `SSSAAA.mp3`, so the Download
/// amount setting means the same for these reciters as for any other. That
/// needs [timings], a [downloader] that is an [AudioRangeDownloader], and a
/// constant-bitrate file (see [Mp3Layout]); short of any of them, the whole
/// surah file is fetched instead.
///
/// [quranMetadata] supplies each surah's ayah count, which is what lets the
/// range span more than one surah: it is the same source of truth the reader
/// and the rest of the app already use, not a count this class keeps its own
/// copy of.
///
/// A surah other than Surah 1 whose opening ayah needs Bismillah (see
/// [AudioFileNaming.requiresBasmallah]) does not get its own Bismillah
/// download — Surah 1 Ayah 1 *is* the Bismillah recitation, so every other
/// opener's Bismillah is fetched from that one URL and cached once, as
/// `bismillah.<extension>`, no matter how many surahs in the range need it.
///
/// Safe to construct and run again after the app was backgrounded, killed,
/// or a previous run failed partway: every file already on disk (checked via
/// [audioFileExists], see [downloadFiles]) is skipped rather than re-fetched,
/// so a second run simply picks up wherever the first one stopped. That
/// resumability — not an OS-level background transfer, which this app has no
/// plugin for — is what "continuing" a download across an interruption means
/// here.
///
/// [downloadRegistry], when given, records every file this run confirms is
/// actually on disk — freshly downloaded, or already there from an earlier
/// run — as a queryable, database-backed log of what has been fetched,
/// alongside the files themselves. It is never what decides whether a file
/// is skipped: only [audioFileExists] does, so a record can never outlive
/// the file it describes and claim one still there that a reader (or the
/// OS) has since removed.
class GappedDownloadStrategy implements DownloadStrategy {
  final int startSurah;
  final int startAyah;
  final int endSurah;
  final int endAyah;
  final Reciter reciter;
  final Directory destinationDirectory;
  final AudioDownloader downloader;
  final QuranMetadataRepository quranMetadata;
  final String extension;

  /// The gapless reciters' ayah spans — what an ayah is cut out of its surah
  /// file by. Null leaves a gapless reciter fetching whole surah files.
  final RecitationTimings? timings;

  /// Checked once, right before the first byte is fetched, if provided.
  /// Left null (the default) to skip the check entirely.
  final StorageChecker? storageChecker;

  /// Logs every file this run confirms is on disk. Left null (the default)
  /// to skip the database entirely — [downloadFiles] still works, purely off
  /// the filesystem, exactly as it did before this repository existed.
  final AudioDownloadRepository? downloadRegistry;

  /// Called after each required file is resolved — already on disk or just
  /// downloaded — with the running count and [fileCount].
  final void Function(int completed, int total)? onProgress;

  /// The whole run's progress, 0..1, including how far into the file in
  /// flight it has got when [downloader] can say ([ProgressAudioDownloader]).
  /// What a progress bar wants: a gapless reciter's surah is one file, so a
  /// count of files ([onProgress]) would read 0 until it is all in. Called at
  /// most once per tenth of a percent, and once after every file.
  final void Function(double fraction)? onFraction;

  /// A whole-surah file's bytes as they arrive: which surah, how many bytes
  /// are in, and the file's size when the server says — what "Downloaded
  /// X MB / Y MB of surah N" is drawn from.
  final void Function(int surah, int received, int? total)? onSurahBytes;

  /// Polled before each file this run would otherwise fetch. Once it
  /// answers true, [downloadFiles] stops without fetching anything more —
  /// files already resolved before that point are left on disk, exactly as
  /// a genuine failure partway through would. Left null (the default) to
  /// never cancel.
  final bool Function()? isCancelled;

  /// Tries per file before the run gives up on it. A phone on mobile data
  /// drops the odd connection — a lift, a cell handover — and a run of
  /// thousands of files (a whole reciter) must not end at the first one.
  final int maxAttempts;

  /// Pause before a retry, multiplied by the attempt number.
  final Duration retryDelay;

  GappedDownloadStrategy({
    required this.startSurah,
    required this.startAyah,
    required this.endSurah,
    required this.endAyah,
    required this.reciter,
    required this.destinationDirectory,
    required this.downloader,
    required this.quranMetadata,
    this.storageChecker,
    this.downloadRegistry,
    this.onProgress,
    this.onFraction,
    this.onSurahBytes,
    this.isCancelled,
    this.timings,
    this.extension = 'mp3',
    this.maxAttempts = 4,
    this.retryDelay = const Duration(seconds: 2),
  }) : assert(allowedExtensions.contains(extension)),
       assert(maxAttempts >= 1);

  /// Filename -> source URL, in download order. A `Map` rather than a list
  /// of pairs so the shared Bismillah entry naturally collapses to one
  /// download no matter how many surahs in the range ask for it.
  late final Map<String, Uri> _requiredFiles = _buildRequiredFiles();

  /// How many ayahs each required file holds — 1 for a per-ayah file, the
  /// surah's ayah count for a whole-surah one — so [estimatedBytesRequired]
  /// weighs a surah file like the ayah files it stands in for.
  final Map<String, int> _ayahsPerFile = {};

  /// The required files that are one ayah cut out of a gapless surah file:
  /// that file's name, and the span of it to take.
  final Map<String, ({String surahFile, int startMs, int endMs})> _slices = {};

  /// Each surah file's layout, read once per run from its first bytes; null
  /// for one that cannot be cut by time.
  final Map<Uri, Future<Mp3Layout?>> _layouts = {};

  /// Each whole-surah file's surah number, for [onSurahBytes].
  final Map<String, int> _surahOfFile = {};

  /// Whether [name] is on disk — for a whole-surah file, in either format.
  bool _present(String name) {
    if (audioFileExists(destinationDirectory, name)) return true;
    final surah = _surahOfFile[name];
    return surah != null &&
        allowedExtensions.any(
          (ext) => audioFileExists(
            destinationDirectory,
            AudioFileNaming.surahFileNameFor(surah, ext),
          ),
        );
  }

  @override
  int fileCount() => _requiredFiles.length;

  /// Estimated bytes still needed to finish this run — missing files only
  /// (requirement: already-downloaded files must not count), at
  /// [estimatedBytesPerAyahFile] each. This is a planning figure for
  /// [storageChecker], not a byte-accurate prediction — see
  /// [estimatedBytesPerAyahFile] for why an exact size isn't assumed.
  int estimatedBytesRequired() =>
      _requiredFiles.keys
          .where((name) => !_present(name))
          .fold(0, (sum, name) => sum + (_ayahsPerFile[name] ?? 1)) *
      estimatedBytesPerAyahFile;

  @override
  Future<bool> downloadFiles() async {
    final checker = storageChecker;
    final estimated = estimatedBytesRequired();
    // Checked only when something is actually missing: a device with almost
    // no free space left must still be able to re-run this against a
    // reciter it has fully fetched already — nothing here would write a
    // byte to it either way.
    if (checker != null && estimated > 0) {
      // Thrown, not swallowed into a `false` return: insufficient storage is
      // a precondition failure the caller needs to show the user, not just
      // "a download failed" the way one bad file would be.
      await checker.ensureEnoughSpace(estimated);
    }

    if (!destinationDirectory.existsSync()) {
      destinationDirectory.createSync(recursive: true);
    }

    final total = _requiredFiles.length;
    var completed = 0;

    final registry = downloadRegistry;

    for (final entry in _requiredFiles.entries) {
      if (isCancelled?.call() ?? false) return false;
      final slice = _slices[entry.key];
      final present =
          _present(entry.key) ||
          (slice != null &&
              audioFileExists(destinationDirectory, slice.surahFile));
      if (!present) {
        var target = p.join(destinationDirectory.path, entry.key);
        Uint8List? bytes;
        for (var attempt = 1; bytes == null; attempt++) {
          try {
            final layout = slice == null ? null : await _layoutOf(entry.value);
            if (slice == null) {
              bytes = await _downloadWhole(
                entry.value,
                completed,
                total,
                surah: _surahOfFile[entry.key],
              );
            } else if (layout == null) {
              // Not cuttable by time: the whole surah file, which then serves
              // every other ayah of it in this run too.
              bytes = await _downloadWhole(entry.value, completed, total);
              target = p.join(destinationDirectory.path, slice.surahFile);
            } else {
              final (start, end) = layout.byteRange(slice.startMs, slice.endMs);
              bytes = await (downloader as AudioRangeDownloader).downloadRange(
                entry.value,
                start,
                end,
              );
            }
          } catch (error) {
            // Logged: a run that ends here otherwise leaves no trace of why
            // the reciter's audio never arrived.
            debugPrint(
              'GappedDownloadStrategy: ${entry.key} attempt $attempt failed '
              '($error)',
            );
            // A cancel aborts the file in flight, which lands here too: stop
            // rather than fetch it again.
            if (attempt >= maxAttempts || (isCancelled?.call() ?? false)) {
              return false;
            }
            await Future<void>.delayed(retryDelay * attempt);
            if (isCancelled?.call() ?? false) return false;
          }
        }
        // Written beside the real name and renamed into place, so a run
        // killed mid-write (a whole surah can be over 100 MB) never leaves a
        // truncated file that [audioFileExists] would take as downloaded.
        final partial = await File('$target.part').writeAsBytes(bytes);
        try {
          await partial.rename(target);
        } on FileSystemException {
          // Another run (Play while a whole reciter downloads) fetched the
          // same file and renamed the shared `.part` into place first.
          if (!File(target).existsSync()) rethrow;
        }
      }
      // Logged every time this run confirms the file is there — freshly
      // written above, or already on disk from an earlier run — not only
      // on a fresh download, so an install upgrading from a build before
      // this repository existed backfills its record the first time each
      // file is touched again, rather than staying unrecorded forever.
      await registry?.recordDownloaded(
        reciterId: reciter.id,
        fileName: entry.key,
      );
      completed++;
      onProgress?.call(completed, total);
      onFraction?.call(completed / total);
    }

    return true;
  }

  /// The whole file at [url], reporting [onFraction] as its bytes arrive —
  /// [completed] of [total] files are already in.
  Future<Uint8List> _downloadWhole(
    Uri url,
    int completed,
    int total, {
    int? surah,
  }) {
    final report = onFraction;
    final bytes = surah == null ? null : onSurahBytes;
    final downloader = this.downloader;
    if ((report == null && bytes == null) ||
        downloader is! ProgressAudioDownloader) {
      return downloader.download(url);
    }
    var lastPermille = -1;
    return downloader.downloadWithProgress(url, (received, length) {
      bytes?.call(surah!, received, length);
      if (report == null || length == null || length <= 0) return;
      final permille = (received * 1000 ~/ length).clamp(0, 1000);
      if (permille == lastPermille) return;
      lastPermille = permille;
      report((completed + permille / 1000) / total);
    });
  }

  /// [url]'s layout, fetched once per run; null when it cannot be read or
  /// is not constant-bitrate.
  Future<Mp3Layout?> _layoutOf(Uri url) => _layouts[url] ??= () async {
    try {
      final head = await (downloader as AudioRangeDownloader).downloadRange(
        url,
        0,
        Mp3Layout.headBytes - 1,
      );
      return Mp3Layout.parse(head);
    } catch (error) {
      debugPrint('GappedDownloadStrategy: no layout for $url ($error)');
      return null;
    }
  }();

  Map<String, Uri> _buildRequiredFiles() {
    final files = <String, Uri>{};
    if (reciter.isGapless) {
      // The surah file opens with its own Bismillah, so there is no shared
      // clip to fetch either.
      final bySurah = <int, List<int>>{};
      for (final (surah, ayah) in _ayahsInRange()) {
        (bySurah[surah] ??= []).add(ayah);
      }
      final format = surahAudioFormatFor(reciter);
      for (final MapEntry(key: surah, value: ayahs) in bySurah.entries) {
        final surahFile = AudioFileNaming.surahFileNameFor(
          surah,
          format.extension,
        );
        final ayahCount = quranMetadata
            .getSurahs()
            .firstWhere((s) => s.number == surah)
            .ayahCount;
        // An ayah is cut out by MP3 byte range (see [Mp3Layout]); an Opus
        // file has no such layout, so it is always fetched whole.
        final slices = ayahs.length < ayahCount && format.extension == 'mp3'
            ? _slicesOf(surah, ayahs, surahFile)
            : null;
        if (slices == null) {
          files[surahFile] = Uri.parse('${format.baseUrl}$surahFile');
          _ayahsPerFile[surahFile] = ayahCount;
          _surahOfFile[surahFile] = surah;
          continue;
        }
        for (final MapEntry(key: name, value: slice) in slices.entries) {
          files[name] = _urlFor(surahFile);
          _slices[name] = slice;
        }
      }
      return files;
    }

    var needsBismillah = false;

    for (final (surah, ayah) in _ayahsInRange()) {
      final fileName = AudioFileNaming.fileNameFor(surah, ayah, extension);
      files[fileName] = _urlFor(fileName);
      if (surah != 1 && AudioFileNaming.requiresBasmallah(surah, ayah)) {
        needsBismillah = true;
      }
    }

    if (needsBismillah) {
      final bismillahFileName = 'bismillah.$extension';
      files.putIfAbsent(
        bismillahFileName,
        () => _urlFor(AudioFileNaming.fileNameFor(1, 1, extension)),
      );
    }

    return files;
  }

  Uri _urlFor(String fileName) => Uri.parse('${reciter.baseUrl}$fileName');

  /// [ayahs] of [surah] as slices of [surahFile], keyed by each ayah's own
  /// file name — or null when they cannot be cut: no range downloader, or no
  /// timing for one of them.
  Map<String, ({String surahFile, int startMs, int endMs})>? _slicesOf(
    int surah,
    List<int> ayahs,
    String surahFile,
  ) {
    final timings = this.timings;
    if (timings == null || downloader is! AudioRangeDownloader) return null;
    final slices = <String, ({String surahFile, int startMs, int endMs})>{};
    for (final ayah in ayahs) {
      final span = timings.spanOf(reciter.id, surah, ayah);
      if (span == null) return null;
      slices[AudioFileNaming.fileNameFor(surah, ayah, extension)] = (
        surahFile: surahFile,
        // Ayah 1 keeps what the recording opens with (the Isti'adha and the
        // Basmala), as playing the surah file from its start does.
        startMs: ayah == 1 ? 0 : span.start.inMilliseconds,
        endMs: span.end.inMilliseconds,
      );
    }
    return slices;
  }

  /// Every `(surah, ayah)` from `startSurah:startAyah` to `endSurah:endAyah`,
  /// inclusive, in Mushaf order.
  List<(int, int)> _ayahsInRange() {
    final result = <(int, int)>[];
    var inRange = false;

    for (final surah in quranMetadata.getSurahs()) {
      if (surah.number == startSurah) inRange = true;
      if (!inRange) continue;

      final firstAyah = surah.number == startSurah ? startAyah : 1;
      final lastAyah = surah.number == endSurah ? endAyah : surah.ayahCount;
      for (var ayah = firstAyah; ayah <= lastAyah; ayah++) {
        result.add((surah.number, ayah));
      }

      if (surah.number == endSurah) break;
    }

    return result;
  }
}
