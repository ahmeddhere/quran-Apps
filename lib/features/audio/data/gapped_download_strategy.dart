import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../../quran/domain/quran_metadata_repository.dart';
import '../domain/audio_download_repository.dart';
import '../domain/audio_downloader.dart';
import '../domain/audio_file_naming.dart';
import '../domain/audio_size_estimate.dart';
import '../domain/download_strategy.dart';
import '../domain/local_audio_files.dart';
import '../domain/reciter.dart';
import '../domain/storage_checker.dart';

/// Downloads one EveryAyah/data file per ayah in `[startSurah:startAyah,
/// endSurah:endAyah]`, inclusive, for [reciter] — never a whole-surah file.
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

  /// Polled before each file this run would otherwise fetch. Once it
  /// answers true, [downloadFiles] stops without fetching anything more —
  /// files already resolved before that point are left on disk, exactly as
  /// a genuine failure partway through would. Left null (the default) to
  /// never cancel.
  final bool Function()? isCancelled;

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
    this.isCancelled,
    this.extension = 'mp3',
  }) : assert(allowedExtensions.contains(extension));

  /// Filename -> source URL, in download order. A `Map` rather than a list
  /// of pairs so the shared Bismillah entry naturally collapses to one
  /// download no matter how many surahs in the range ask for it.
  late final Map<String, Uri> _requiredFiles = _buildRequiredFiles();

  @override
  int fileCount() => _requiredFiles.length;

  /// Estimated bytes still needed to finish this run — missing files only
  /// (requirement: already-downloaded files must not count), at
  /// [estimatedBytesPerAyahFile] each. This is a planning figure for
  /// [storageChecker], not a byte-accurate prediction — see
  /// [estimatedBytesPerAyahFile] for why an exact size isn't assumed.
  int estimatedBytesRequired() =>
      _requiredFiles.keys
          .where((name) => !audioFileExists(destinationDirectory, name))
          .length *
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
      if (!audioFileExists(destinationDirectory, entry.key)) {
        final Uint8List bytes;
        try {
          bytes = await downloader.download(entry.value);
        } catch (_) {
          return false;
        }
        await File(
          p.join(destinationDirectory.path, entry.key),
        ).writeAsBytes(bytes);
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
    }

    return true;
  }

  Map<String, Uri> _buildRequiredFiles() {
    final files = <String, Uri>{};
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
