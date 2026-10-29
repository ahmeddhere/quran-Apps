import 'dart:async';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

/// Unzips a Mushaf set — Quran Android's `ZipUtils.unzipFile`.
///
/// Reads the zip a file at a time rather than whole (a set is up to ~115 MB),
/// refuses any entry that would land outside [destination] (an entry named
/// `../x` is how a hostile zip writes anywhere it likes), and stops at
/// [maxFiles] / [maxBytes] so a decompression bomb cannot fill the disk. The
/// limits are Quran Android's: 12,000 files and 500 MB. No one entry may be
/// more than [maxEntryBytes], since each is held in memory while it is written:
/// the biggest file in a set is its few-MB word database.
///
/// A set is 9,060 small files, so unpacking is bound by the disk creating
/// files, not by the zip: measured on Windows with real-time scanning, ~1.5 to
/// 3 ms a file whichever way the bytes are written, against 0.5 ms for the same
/// files with nothing to scan.
///
/// [onProgress] gets `(entriesDone, entriesTotal)`. The event loop is yielded
/// every few entries so a progress ring keeps turning while ~600 files are
/// written; the zip itself is deleted by the caller once this returns.
Future<void> extractMushafZip(
  File zip,
  Directory destination, {
  void Function(int done, int total)? onProgress,
  int maxFiles = 12000,
  int maxBytes = 500 * 1024 * 1024,
  int maxEntryBytes = 64 * 1024 * 1024,
}) async {
  await destination.create(recursive: true);
  final root = p.normalize(destination.absolute.path);
  final input = InputFileStream(zip.path);
  try {
    final archive = ZipDecoder().decodeStream(input);
    final total = archive.length;
    var done = 0;
    var files = 0;
    var bytes = 0;
    // A set is 9,060 files in 604 folders: ask the disk for each folder once.
    final made = <String>{};
    Future<void> ensureDirectory(String path) async {
      if (made.add(path)) await Directory(path).create(recursive: true);
    }

    for (final entry in archive) {
      final out = p.normalize(p.join(root, entry.name));
      if (out != root && !p.isWithin(root, out)) {
        throw FormatException('Invalid zip entry: ${entry.name}');
      }
      if (!entry.isFile) {
        await ensureDirectory(out);
      } else {
        files++;
        bytes += entry.size;
        if (files > maxFiles ||
            bytes > maxBytes ||
            entry.size > maxEntryBytes) {
          throw const FormatException('Zip is larger than any Mushaf set');
        }
        await ensureDirectory(p.dirname(out));
        await File(out).writeAsBytes(entry.content as List<int>);
      }
      done++;
      onProgress?.call(done, total);
      if (done % 16 == 0) await Future<void>.delayed(Duration.zero);
    }
  } finally {
    await input.close();
  }
}
