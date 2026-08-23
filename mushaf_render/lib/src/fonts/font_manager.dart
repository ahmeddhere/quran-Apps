import 'package:flutter/services.dart' show FontLoader, rootBundle;

/// Lazily registers the QCF fonts a page actually needs as Flutter font
/// families, loaded from [fontAssetDir] on first use and cached for the
/// app's lifetime (Flutter has no font-unload API). With 605 fonts
/// totalling ~93MB, loading all of them upfront would be wasteful --
/// a reading session only ever touches the handful of pages visited.
class FontManager {
  /// Asset directory holding the `QCF_*.TTF` files, without a trailing
  /// slash. Defaults to this package's own bundled copy; pass the host
  /// app's own path (e.g. `'assets/fonts'`) if the fonts are declared
  /// there instead.
  final String fontAssetDir;

  FontManager({this.fontAssetDir = 'packages/mushaf_render/assets/fonts'});

  final Set<String> _loaded = {};

  /// The Flutter font family name a given font asset is registered under.
  String familyName(String fontFile) => fontFile; // filenames are already unique (e.g. "QCF_P001.TTF").

  Future<void> ensureLoaded(String fontFile) async {
    if (_loaded.contains(fontFile)) return;
    final data = await rootBundle.load('$fontAssetDir/$fontFile');
    final loader = FontLoader(familyName(fontFile));
    loader.addFont(Future.value(data));
    await loader.load();
    _loaded.add(fontFile);
  }

  Future<void> ensureLoadedAll(Iterable<String> fontFiles) async {
    for (final fontFile in fontFiles) {
      await ensureLoaded(fontFile);
    }
  }
}
