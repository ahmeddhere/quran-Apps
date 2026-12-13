import 'dart:io';

import 'package:path/path.dart' as p;

import '../../quran/domain/quran_metadata_repository.dart';
import '../../quran/domain/surah.dart';
import '../domain/audio_download_repository.dart';
import '../domain/audio_downloader.dart';
import '../domain/download_strategy.dart';
import '../domain/free_space_provider.dart';
import '../domain/reciter.dart';
import '../domain/reciter_repository.dart';
import '../domain/storage_checker.dart';
import '../domain/surah_download_status.dart';
import 'gapped_download_strategy.dart';
import 'quran_app_timing_database.dart';
import 'recitation_timings.dart';
import 'reciter_audio_directory.dart';

/// Everything the Audio Manager screens need, in one dependency: the reciter
/// catalog, which of them already have downloads, and how to download or
/// delete one Surah — or every Surah — of a given reciter.
///
/// A facade for the same reason [ReciterSelectionController] is one: the
/// screens should not have to hold four separate repositories just to list
/// reciters and move files around.
class AudioManagerController {
  final ReciterRepository reciters;
  final AudioDownloadRepository downloads;
  final AudioDownloader downloader;
  final FreeSpaceProvider freeSpaceProvider;
  final QuranMetadataRepository quranMetadata;
  final Directory audioRoot;

  /// Reloaded after a timing database lands, so playback and highlighting
  /// use it at once. Null in tests that have none.
  final RecitationTimings? timings;

  const AudioManagerController({
    required this.reciters,
    required this.downloads,
    required this.downloader,
    required this.freeSpaceProvider,
    required this.quranMetadata,
    required this.audioRoot,
    this.timings,
  });

  /// Whether [reciter] has a quran.app timing database at all.
  bool hasTimingDatabase(Reciter reciter) =>
      reciter.isGapless && reciter.databaseName != null;

  bool isTimingDatabaseDownloaded(Reciter reciter) =>
      QuranAppTimingDatabase.isDownloaded(audioRoot, reciter);

  /// Downloads [reciter]'s timing database once, then reloads [timings].
  Future<void> downloadTimingDatabase(
    Reciter reciter, {
    void Function(int received, int? total)? onBytes,
  }) async {
    if (!hasTimingDatabase(reciter) || isTimingDatabaseDownloaded(reciter)) {
      return;
    }
    await QuranAppTimingDatabase.download(
      audioRoot,
      reciter,
      downloader,
      onBytes: onBytes,
    );
    await timings?.reload();
  }

  /// Every reciter in display order — see [ReciterRepository.getReciters].
  List<Reciter> get allReciters => reciters.getReciters();

  /// Every Surah, in Mushaf order — what the per-reciter Surah list is built
  /// from.
  List<Surah> get surahs => quranMetadata.getSurahs();

  /// Every reciter id with at least one ayah already downloaded — what the
  /// reciter list uses to mark a row as having local audio.
  Future<Set<int>> reciterIdsWithDownloads() =>
      downloads.reciterIdsWithDownloads();

  /// [reciter]'s own downloaded-audio folder.
  Directory directoryFor(Reciter reciter) =>
      reciterAudioDirectory(audioRoot, reciter);

  /// The [SurahDownloadStatus] of every Surah, for [reciter].
  Map<int, SurahDownloadStatus> surahStatuses(Reciter reciter) =>
      computeSurahStatuses(
        directoryFor(reciter),
        quranMetadata.getSurahs(),
        gapless: reciter.isGapless,
      );

  /// How many of [reciter]'s Surahs are fully downloaded — what the reciter
  /// list's subtitle counts.
  int downloadedSurahCount(Reciter reciter) => surahStatuses(
    reciter,
  ).values.where((status) => status == SurahDownloadStatus.complete).length;

  /// A strategy that downloads every remaining ayah of [surah], for
  /// [reciter]. Skips whatever is already on disk — see
  /// [GappedDownloadStrategy].
  DownloadStrategy strategyForSurah(
    Reciter reciter,
    Surah surah, {
    void Function(int completed, int total)? onProgress,
    void Function(double fraction)? onFraction,
    void Function(int surah, int received, int? total)? onSurahBytes,
    bool Function()? isCancelled,
  }) => GappedDownloadStrategy(
    startSurah: surah.number,
    startAyah: 1,
    endSurah: surah.number,
    endAyah: surah.ayahCount,
    reciter: reciter,
    destinationDirectory: directoryFor(reciter),
    downloader: downloader,
    quranMetadata: quranMetadata,
    storageChecker: StorageChecker(
      freeSpaceProvider: freeSpaceProvider,
      path: directoryFor(reciter).path,
    ),
    downloadRegistry: downloads,
    onProgress: onProgress,
    onFraction: onFraction,
    onSurahBytes: onSurahBytes,
    isCancelled: isCancelled,
  );

  /// A strategy that downloads every remaining ayah of every Surah, for
  /// [reciter] — one file list covering the whole Quran, so a shared
  /// Bismillah is fetched once no matter how many Surahs still need it.
  DownloadStrategy strategyForAllSurahs(
    Reciter reciter, {
    void Function(int completed, int total)? onProgress,
    void Function(double fraction)? onFraction,
    void Function(int surah, int received, int? total)? onSurahBytes,
    bool Function()? isCancelled,
  }) {
    final surahs = quranMetadata.getSurahs();
    final last = surahs.last;
    return GappedDownloadStrategy(
      startSurah: surahs.first.number,
      startAyah: 1,
      endSurah: last.number,
      endAyah: last.ayahCount,
      reciter: reciter,
      destinationDirectory: directoryFor(reciter),
      downloader: downloader,
      quranMetadata: quranMetadata,
      storageChecker: StorageChecker(
        freeSpaceProvider: freeSpaceProvider,
        path: directoryFor(reciter).path,
      ),
      downloadRegistry: downloads,
      onProgress: onProgress,
      onFraction: onFraction,
      onSurahBytes: onSurahBytes,
      isCancelled: isCancelled,
    );
  }

  /// Deletes every downloaded ayah file of [surah], for [reciter], and
  /// forgets their records.
  ///
  /// Leaves the shared `bismillah.<ext>` file untouched — other Surahs'
  /// openers may still need it, and it never carries this Surah's own
  /// number as a prefix, so it is never matched here in the first place.
  Future<void> deleteSurah(Reciter reciter, Surah surah) async {
    final directory = directoryFor(reciter);
    if (!directory.existsSync()) return;

    final prefix = surah.number.toString().padLeft(3, '0');
    final removed = <String>[];
    for (final entity in directory.listSync()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (!name.startsWith(prefix)) continue;
      entity.deleteSync();
      removed.add(name);
    }

    if (removed.isNotEmpty) {
      await downloads.forgetDownloaded(
        reciterId: reciter.id,
        fileNames: removed,
      );
    }
  }
}
