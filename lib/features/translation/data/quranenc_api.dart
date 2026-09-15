import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/translated_ayah.dart';
import '../domain/translation_edition.dart';
import 'language_names.dart';

/// Raised when the QuranEnc API could not be reached or returned something
/// unusable. The repository above catches this and falls back to the cache.
class TranslationApiException implements Exception {
  final String message;
  final Object? cause;

  const TranslationApiException(this.message, [this.cause]);

  @override
  String toString() => 'TranslationApiException: $message';
}

/// The one place the app talks to quranenc.com over the network.
///
/// Modelled on `HttpAudioDownloader`: the [http.Client] is injectable so tests
/// stand in a `MockClient`, and every failure mode is funnelled into one typed
/// exception. It knows nothing about caching — that is the repository's job.
class QuranEncApi {
  static const String _base = 'https://quranenc.com/api/v1';

  /// Long enough for a slow connection to pull one surah's JSON (tens of KB),
  /// short enough that one stalled request does not hang the view.
  static const Duration _timeout = Duration(seconds: 20);

  final http.Client _client;

  QuranEncApi({http.Client? client}) : _client = client ?? http.Client();

  /// `GET /translations/list`.
  Future<List<TranslationEdition>> listEditions() async {
    final body = await _getJson(Uri.parse('$_base/translations/list'));
    final list = body['translations'];
    if (list is! List) {
      throw const TranslationApiException('translations list missing');
    }
    final editions = <TranslationEdition>[];
    for (final entry in list) {
      if (entry is! Map) continue;
      final key = entry['key'];
      final title = entry['title'];
      if (key is! String || title is! String) continue;
      final iso = entry['language_iso_code'] is String
          ? entry['language_iso_code']! as String
          : '';
      final direction = entry['direction'] is String
          ? entry['direction']! as String
          : 'ltr';
      editions.add(
        TranslationEdition(
          key: key,
          name: title,
          language: languageNameFor(iso),
          languageIso: iso,
          direction: direction,
        ),
      );
    }
    if (editions.isEmpty) {
      throw const TranslationApiException('no editions in response');
    }
    return editions;
  }

  /// `GET /translation/sura/{key}/{sura}`.
  Future<List<TranslatedAyah>> getSurah(String editionKey, int surah) async {
    final body = await _getJson(
      Uri.parse('$_base/translation/sura/$editionKey/$surah'),
    );
    final result = body['result'];
    if (result is! List) {
      throw const TranslationApiException('surah result missing');
    }
    final ayahs = <TranslatedAyah>[];
    for (final entry in result) {
      if (entry is! Map) continue;
      final translation = entry['translation'];
      if (translation is! String) continue;
      final footnotes = entry['footnotes'];
      ayahs.add(
        TranslatedAyah(
          surah: _asInt(entry['sura']) ?? surah,
          ayah: _asInt(entry['aya']) ?? ayahs.length + 1,
          translation: translation,
          footnotes: footnotes is String && footnotes.trim().isNotEmpty
              ? footnotes
              : null,
        ),
      );
    }
    if (ayahs.isEmpty) {
      throw const TranslationApiException('surah response had no ayahs');
    }
    return ayahs;
  }

  Future<Map<String, Object?>> _getJson(Uri url) async {
    final http.Response response;
    try {
      response = await _client.get(url).timeout(_timeout);
    } on TimeoutException catch (error) {
      throw TranslationApiException('timed out fetching $url', error);
    } catch (error) {
      throw TranslationApiException('could not reach $url', error);
    }
    if (response.statusCode != 200) {
      throw TranslationApiException(
        '$url responded with status ${response.statusCode}',
      );
    }
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, Object?>) return decoded;
      throw const TranslationApiException('response was not a JSON object');
    } on FormatException catch (error) {
      throw TranslationApiException('malformed JSON from $url', error);
    }
  }

  static int? _asInt(Object? value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  void close() => _client.close();
}
