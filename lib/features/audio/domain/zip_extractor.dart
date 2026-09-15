import 'dart:io';

/// Extracts a downloaded zip bundle onto local storage.
///
/// The only thing [ZipBundleDownloadStrategy] knows about how a zip's
/// entries actually get to disk — swapped for a fake in tests.
abstract class ZipExtractor {
  /// Extracts every file entry in [zipFile] into [destinationDirectory],
  /// creating it first if needed.
  Future<void> extract(File zipFile, Directory destinationDirectory);
}
