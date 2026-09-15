import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../domain/audio_downloader.dart';
import '../domain/download_strategy.dart';
import '../domain/local_audio_files.dart';
import '../domain/zip_extractor.dart';

/// Downloads one zip bundle and extracts it into [destinationDirectory],
/// instead of fetching one file per ayah.
///
/// Optional, and inert until a real bundle URL is supplied: EveryAyah/data
/// itself only ever serves one file per ayah — see [GappedDownloadStrategy],
/// the strategy this app actually uses against that source. This class
/// exists for a reciter or source that is separately known to publish a
/// verified zip bundle; [zipUrl] is always given explicitly by the caller,
/// never guessed or derived from a `Reciter`.
///
/// [expectedFileNames] should be exactly the filenames
/// [GappedDownloadStrategy] would generate for the same range, so this
/// shares [audioFileExists] with it: a file already on disk — downloaded
/// individually or extracted by an earlier run of this same strategy — is
/// never re-fetched, and if every expected file is already present the zip
/// is never even downloaded.
class ZipBundleDownloadStrategy implements DownloadStrategy {
  final Uri zipUrl;
  final Directory destinationDirectory;
  final AudioDownloader downloader;
  final ZipExtractor extractor;
  final List<String> expectedFileNames;

  ZipBundleDownloadStrategy({
    required this.zipUrl,
    required this.destinationDirectory,
    required this.downloader,
    required this.extractor,
    required this.expectedFileNames,
  });

  @override
  int fileCount() => expectedFileNames.length;

  @override
  Future<bool> downloadFiles() async {
    if (!destinationDirectory.existsSync()) {
      destinationDirectory.createSync(recursive: true);
    }

    if (_allFilesPresent()) return true;

    final zipFile = File(p.join(destinationDirectory.path, '_bundle.zip'));
    try {
      final Uint8List bytes;
      try {
        bytes = await downloader.download(zipUrl);
      } catch (_) {
        return false;
      }
      await zipFile.writeAsBytes(bytes);
      await extractor.extract(zipFile, destinationDirectory);
    } finally {
      if (zipFile.existsSync()) zipFile.deleteSync();
    }

    // The zip may not actually have carried everything this range needs —
    // a valid archive from an unexpected reciter, a stale bundle, and so on.
    // That is a failed download too, not a silent partial success.
    return _allFilesPresent();
  }

  bool _allFilesPresent() => expectedFileNames.every(
    (name) => audioFileExists(destinationDirectory, name),
  );
}
