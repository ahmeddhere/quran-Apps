import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'audio_catalog.dart';
import 'timing_files.dart';

/// Keeps this phone's copy of the server's [AudioCatalog], published by
/// `tool/publish_audio_catalog.py` as `catalog.json` beside the timings (see
/// [TimingFiles]).
///
/// Its version is the SHA-256 of the text, and the copy held is that text
/// with its version, in [file]. A catalog fetched by [sync] is read by [load]
/// on the next launch — the lists are built at launch.
class AudioCatalogSync {
  final File file;
  final TimingFiles? server;

  const AudioCatalogSync({required this.file, this.server});

  /// The catalog held on this phone, or the bundled one when none is held or
  /// it cannot be read. Never throws.
  Future<AudioCatalog> load() async {
    try {
      final held = await _held();
      if (held == null) return AudioCatalog.bundled();
      return AudioCatalog.fromJson(jsonDecode(held.text));
    } on Object {
      return AudioCatalog.bundled();
    }
  }

  /// Fetches the catalog published on the server when it differs from the one
  /// held. Returns whether a new one was saved; throws on any failure (none
  /// published, no connection, a catalog this build cannot read), which
  /// leaves the held copy as it was.
  Future<bool> sync() async {
    final server = this.server;
    if (server == null) return false;
    final text = await server.catalog();
    final version = versionOf(text);
    if (version == (await _held())?.version) return false;
    // Throws for a catalog this build cannot read, so it is never saved.
    AudioCatalog.fromJson(jsonDecode(text));

    await file.parent.create(recursive: true);
    final temp = File('${file.path}.new');
    await temp.writeAsString(
      jsonEncode({'version': version, 'catalog_json': text}),
      flush: true,
    );
    await temp.rename(file.path);
    return true;
  }

  Future<({String version, String text})?> _held() async {
    if (!await file.exists()) return null;
    final held = jsonDecode(await file.readAsString());
    if (held is! Map) return null;
    final version = held['version'];
    final text = held['catalog_json'];
    if (version is! String || text is! String || versionOf(text) != version) {
      return null;
    }
    return (version: version, text: text);
  }

  /// The version of a catalog's text.
  static String versionOf(String catalogJson) =>
      sha256.convert(utf8.encode(catalogJson)).toString();
}
