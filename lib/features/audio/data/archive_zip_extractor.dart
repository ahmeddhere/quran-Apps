import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

import '../domain/zip_extractor.dart';

/// [ZipExtractor] backed by `package:archive` — pure Dart, no platform code,
/// so it needs no native setup on Android or iOS.
///
/// Every entry is flattened to [destinationDirectory]'s top level, keyed by
/// its own basename, rather than recreating whatever folder structure the
/// zip carries: [GappedDownloadStrategy] and [audioFileExists] both expect
/// ayah files to sit flat, exactly as EveryAyah names them.
class ArchiveZipExtractor implements ZipExtractor {
  const ArchiveZipExtractor();

  @override
  Future<void> extract(File zipFile, Directory destinationDirectory) async {
    if (!destinationDirectory.existsSync()) {
      destinationDirectory.createSync(recursive: true);
    }

    final bytes = await zipFile.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    for (final entry in archive) {
      if (!entry.isFile) continue;
      final outFile = File(
        p.join(destinationDirectory.path, p.basename(entry.name)),
      );
      await outFile.create(recursive: true);
      await outFile.writeAsBytes(entry.content);
    }
  }
}
