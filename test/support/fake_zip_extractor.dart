import 'dart:io';

import 'package:quran_app/features/audio/domain/zip_extractor.dart';

/// In-memory [ZipExtractor] — writes canned filenames instead of actually
/// inflating [zipFile], so a test can control exactly what an "extraction"
/// leaves on disk without building a real zip.
class FakeZipExtractor implements ZipExtractor {
  final List<String> filesToWrite;
  int callCount = 0;

  FakeZipExtractor(this.filesToWrite);

  @override
  Future<void> extract(File zipFile, Directory destinationDirectory) async {
    callCount++;
    if (!destinationDirectory.existsSync()) {
      destinationDirectory.createSync(recursive: true);
    }
    for (final name in filesToWrite) {
      File('${destinationDirectory.path}/$name').writeAsBytesSync([1, 2, 3]);
    }
  }
}
