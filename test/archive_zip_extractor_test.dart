import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/data/archive_zip_extractor.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('archive_zip_extractor_test');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  File buildZip(Map<String, List<int>> entries) {
    final archive = Archive();
    for (final entry in entries.entries) {
      archive.addFile(
        ArchiveFile.bytes(entry.key, Uint8List.fromList(entry.value)),
      );
    }
    final bytes = ZipEncoder().encode(archive);
    final zipFile = File('${tempDir.path}/_source.zip')
      ..writeAsBytesSync(bytes);
    return zipFile;
  }

  test('extracts every file entry with its content intact', () async {
    final zipFile = buildZip({
      '001001.mp3': [1, 2, 3],
      '001002.mp3': [4, 5, 6, 7],
    });
    final destination = Directory('${tempDir.path}/out');

    await const ArchiveZipExtractor().extract(zipFile, destination);

    expect(File('${destination.path}/001001.mp3').readAsBytesSync(), [1, 2, 3]);
    expect(File('${destination.path}/001002.mp3').readAsBytesSync(), [
      4,
      5,
      6,
      7,
    ]);
  });

  test(
    'flattens nested paths inside the zip to the destination top level',
    () async {
      final zipFile = buildZip({
        'Alafasy_128kbps/001001.mp3': [9, 9],
      });
      final destination = Directory('${tempDir.path}/out');

      await const ArchiveZipExtractor().extract(zipFile, destination);

      expect(File('${destination.path}/001001.mp3').existsSync(), isTrue);
      expect(
        Directory('${destination.path}/Alafasy_128kbps').existsSync(),
        isFalse,
      );
    },
  );

  test('creates the destination directory if it does not exist yet', () async {
    final zipFile = buildZip({
      '001001.mp3': [1],
    });
    final destination = Directory('${tempDir.path}/does_not_exist_yet');
    expect(destination.existsSync(), isFalse);

    await const ArchiveZipExtractor().extract(zipFile, destination);

    expect(destination.existsSync(), isTrue);
    expect(File('${destination.path}/001001.mp3').existsSync(), isTrue);
  });
}
