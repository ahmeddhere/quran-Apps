import 'dart:io';

import 'package:path/path.dart' as p;

import '../../quran/domain/surah.dart';
import 'audio_file_naming.dart';

/// How much of one Surah's audio is on disk for a reciter.
enum SurahDownloadStatus {
  /// No ayah of this Surah has been downloaded.
  none,

  /// Some, but not all, ayahs of this Surah have been downloaded — a run
  /// that was interrupted partway through. Downloading again resumes it,
  /// skipping whatever is already there, rather than starting over.
  partial,

  /// Every ayah of this Surah is on disk.
  complete,
}

/// The [SurahDownloadStatus] of every Surah in [surahs], for whichever
/// reciter [directory] belongs to.
///
/// For a [gapless] reciter a Surah is one file (`SSS.mp3`), so it is either
/// [SurahDownloadStatus.complete] or [SurahDownloadStatus.none].
///
/// One directory listing rather than one existence check per ayah — cheap
/// even for a reciter with the full Quran downloaded, since it scales with
/// files actually on disk rather than with every ayah that might be.
Map<int, SurahDownloadStatus> computeSurahStatuses(
  Directory directory,
  List<Surah> surahs, {
  bool gapless = false,
}) {
  if (!directory.existsSync()) {
    return {for (final surah in surahs) surah.number: SurahDownloadStatus.none};
  }

  final onDisk = directory
      .listSync()
      .whereType<File>()
      .map((file) => p.basename(file.path))
      .toSet();

  final statuses = <int, SurahDownloadStatus>{};
  for (final surah in surahs) {
    // A gapless surah is complete with its one file; short of it, its ayahs
    // may be on disk one by one, cut out of it (see `GappedDownloadStrategy`).
    if (gapless &&
        allowedExtensions.any(
          (ext) => onDisk.contains(
            AudioFileNaming.surahFileNameFor(surah.number, ext),
          ),
        )) {
      statuses[surah.number] = SurahDownloadStatus.complete;
      continue;
    }

    var downloaded = 0;
    for (var ayah = 1; ayah <= surah.ayahCount; ayah++) {
      if (onDisk.contains(
        AudioFileNaming.fileNameFor(surah.number, ayah, 'mp3'),
      )) {
        downloaded++;
      }
    }
    statuses[surah.number] = downloaded == 0
        ? SurahDownloadStatus.none
        : downloaded == surah.ayahCount
        ? SurahDownloadStatus.complete
        : SurahDownloadStatus.partial;
  }
  return statuses;
}
