import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/data/zip_bundle_download_strategy.dart';

import 'support/fake_audio_downloader.dart';
import 'support/fake_zip_extractor.dart';

void main() {
  late Directory tempDir;
  final zipUrl = Uri.parse('https://everyayah.com/data/bundle.zip');

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('zip_bundle_test');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('fileCount matches the expected filenames', () {
    final strategy = ZipBundleDownloadStrategy(
      zipUrl: zipUrl,
      destinationDirectory: tempDir,
      downloader: FakeAudioDownloader(),
      extractor: FakeZipExtractor(const []),
      expectedFileNames: const ['001001.mp3', '001002.mp3', '001003.mp3'],
    );
    expect(strategy.fileCount(), 3);
  });

  test('downloads and extracts the zip when files are missing', () async {
    final downloader = FakeAudioDownloader();
    final extractor = FakeZipExtractor(const ['001001.mp3', '001002.mp3']);
    final strategy = ZipBundleDownloadStrategy(
      zipUrl: zipUrl,
      destinationDirectory: tempDir,
      downloader: downloader,
      extractor: extractor,
      expectedFileNames: const ['001001.mp3', '001002.mp3'],
    );

    expect(await strategy.downloadFiles(), isTrue);
    expect(downloader.calledUrls, [zipUrl]);
    expect(extractor.callCount, 1);
    expect(File('${tempDir.path}/001001.mp3').existsSync(), isTrue);
    expect(File('${tempDir.path}/001002.mp3').existsSync(), isTrue);
  });

  test(
    'does not download the zip when every expected file already exists',
    () async {
      File('${tempDir.path}/001001.mp3').writeAsBytesSync([1]);
      File('${tempDir.path}/001002.mp3').writeAsBytesSync([1]);

      final downloader = FakeAudioDownloader();
      final extractor = FakeZipExtractor(const []);
      final strategy = ZipBundleDownloadStrategy(
        zipUrl: zipUrl,
        destinationDirectory: tempDir,
        downloader: downloader,
        extractor: extractor,
        expectedFileNames: const ['001001.mp3', '001002.mp3'],
      );

      expect(await strategy.downloadFiles(), isTrue);
      expect(downloader.calledUrls, isEmpty);
      expect(extractor.callCount, 0);
    },
  );

  test('returns false when the zip download fails', () async {
    final downloader = FakeAudioDownloader(failingUrls: {zipUrl.toString()});
    final strategy = ZipBundleDownloadStrategy(
      zipUrl: zipUrl,
      destinationDirectory: tempDir,
      downloader: downloader,
      extractor: FakeZipExtractor(const ['001001.mp3']),
      expectedFileNames: const ['001001.mp3'],
    );

    expect(await strategy.downloadFiles(), isFalse);
  });

  test(
    'returns false when the extracted zip is missing an expected file',
    () async {
      // The zip only actually contains one of the two expected files.
      final extractor = FakeZipExtractor(const ['001001.mp3']);
      final strategy = ZipBundleDownloadStrategy(
        zipUrl: zipUrl,
        destinationDirectory: tempDir,
        downloader: FakeAudioDownloader(),
        extractor: extractor,
        expectedFileNames: const ['001001.mp3', '001002.mp3'],
      );

      expect(await strategy.downloadFiles(), isFalse);
    },
  );

  test('cleans up the temporary zip file after extraction', () async {
    final strategy = ZipBundleDownloadStrategy(
      zipUrl: zipUrl,
      destinationDirectory: tempDir,
      downloader: FakeAudioDownloader(),
      extractor: FakeZipExtractor(const ['001001.mp3']),
      expectedFileNames: const ['001001.mp3'],
    );

    await strategy.downloadFiles();
    expect(File('${tempDir.path}/_bundle.zip').existsSync(), isFalse);
  });
}
