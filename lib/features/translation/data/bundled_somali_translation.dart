import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../domain/translated_ayah.dart';
import '../domain/translation_edition.dart';

/// The one Somali translation the app offers: Mahmud Muhammad Abduh's, as
/// published by Quran Uni (https://quran-uni.com/mos-haf/translations/so).
///
/// Unlike every other edition — fetched from QuranEnc and cached per surah as it
/// is read — this one ships inside the app as `assets/translations/somali_abduh.json`
/// (built by `tool/build_somali_translation.py`), so all 114 surahs are there
/// from a fresh install with no network. `SomaliTranslationRepository` routes
/// the Somali edition key here and leaves the rest to QuranEnc.
class BundledSomaliTranslation {
  /// Edition key persisted as the reader's choice and matched in
  /// [SomaliTranslationRepository]. Kept identical to QuranEnc's own Abduh key
  /// so nothing downstream needs to special-case the string.
  static const String editionKey = 'somali_abduh';

  static const String _assetPath = 'assets/translations/somali_abduh.json';

  /// The picker entry for the bundled Somali translation.
  static const TranslationEdition edition = TranslationEdition(
    key: editionKey,
    name: 'Somali - Mahmud Muhammad Abduh',
    language: 'Somali',
    languageIso: 'so',
    direction: 'ltr',
  );

  final AssetBundle _bundle;

  BundledSomaliTranslation({AssetBundle? bundle})
    : _bundle = bundle ?? rootBundle;

  /// Parsed `{ surah: [ayah1, ayah2, ... ] }`, loaded from the asset once.
  Map<int, List<String>>? _cached;
  Future<Map<int, List<String>>>? _loading;

  Future<Map<int, List<String>>> _load() {
    return _loading ??= _bundle.loadString(_assetPath).then((raw) {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw const FormatException('somali_abduh.json is not a JSON object');
      }
      final result = <int, List<String>>{};
      decoded.forEach((key, value) {
        final surah = int.tryParse(key as String);
        if (surah == null || value is! List) return;
        result[surah] = [for (final verse in value) verse as String];
      });
      if (result.length != 114) {
        throw FormatException(
          'somali_abduh.json has ${result.length} surahs, expected 114',
        );
      }
      _cached = result;
      return result;
    });
  }

  /// Every verse of [surah] in the bundled Somali translation.
  Future<List<TranslatedAyah>> getSurah(int surah) async {
    final data = _cached ?? await _load();
    final verses = data[surah];
    if (verses == null) {
      throw FormatException('no Somali translation bundled for surah $surah');
    }
    return [
      for (var i = 0; i < verses.length; i++)
        TranslatedAyah(surah: surah, ayah: i + 1, translation: verses[i]),
    ];
  }
}
