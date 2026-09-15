import 'dart:io';

import 'package:path/path.dart' as p;

/// Whether [fileName] is already present in [directory].
///
/// The one existence check every download strategy in the audio feature
/// shares — a gapped run, its size estimate, and a zip extraction all agree
/// on what counts as "already downloaded", so a file fetched one way is
/// never re-fetched the other way.
bool audioFileExists(Directory directory, String fileName) =>
    File(p.join(directory.path, fileName)).existsSync();

/// Whether [directory] holds any downloaded audio file at all — a cheap
/// disk check the reciter picker uses to group a reciter under "already has
/// downloads", without caring which ayahs specifically are present.
bool reciterHasAnyDownloads(Directory directory) {
  if (!directory.existsSync()) return false;
  return directory.listSync().whereType<File>().isNotEmpty;
}
