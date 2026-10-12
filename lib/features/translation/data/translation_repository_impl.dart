import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/translated_ayah.dart';
import '../domain/translation_edition.dart';
import '../domain/translation_repository.dart';
import 'quranenc_api.dart';
import 'translation_cache_data_source.dart';

/// [TranslationRepository] backed by [QuranEncApi] with an on-device cache:
/// surah payloads in the user database, the edition list in
/// [SharedPreferences].
class TranslationRepositoryImpl implements TranslationRepository {
  /// Storage key for the cached edition list.
  static const String editionsCacheKey = 'translation_editions_cache';

  /// How long the cached edition list is served before a refresh is attempted.
  /// A stale list is still served indefinitely if the refresh fails — editions
  /// change rarely, and a wrong-by-a-week list beats no picker at all offline.
  static const Duration _editionsTtl = Duration(days: 7);

  // Assigned in the constructor body: the fields are private and the
  // parameters share their names, which an initializing formal cannot express
  // (Dart has no private named parameters).
  late final QuranEncApi _api;
  late final TranslationCacheDataSource _cache;
  late final SharedPreferences _prefs;

  TranslationRepositoryImpl({
    required QuranEncApi api,
    required TranslationCacheDataSource cache,
    required SharedPreferences prefs,
  }) {
    _api = api;
    _cache = cache;
    _prefs = prefs;
  }

  @override
  Future<List<TranslationEdition>> listEditions() async {
    final cached = _readEditionsCache();
    if (cached != null && cached.fresh) return cached.editions;

    try {
      final fetched = await _api.listEditions();
      await _writeEditionsCache(fetched);
      return fetched;
    } on TranslationApiException catch (error) {
      if (cached != null) return cached.editions;
      throw TranslationUnavailable('could not load translations', error);
    }
  }

  @override
  Future<List<TranslatedAyah>> getSurah(String editionKey, int surah) async {
    final cached = await _cache.getSurah(editionKey, surah);
    if (cached != null) {
      final decoded = _decodeSurah(cached.payload);
      if (decoded != null) return decoded;
    }

    try {
      final fetched = await _api.getSurah(editionKey, surah);
      await _cache.putSurah(
        editionKey,
        surah,
        jsonEncode([for (final a in fetched) a.toJson()]),
      );
      return fetched;
    } on TranslationApiException catch (error) {
      throw TranslationUnavailable(
        'no translation for surah $surah offline',
        error,
      );
    }
  }

  @override
  Future<Map<String, int>> cachedSuraCounts() => _cache.countSurasByEdition();

  @override
  Future<void> downloadEdition(
    String editionKey, {
    void Function(int done, int total)? onProgress,
  }) async {
    for (var surah = 1; surah <= kTranslationSurahCount; surah++) {
      final cached = await _cache.getSurah(editionKey, surah);
      if (cached == null || _decodeSurah(cached.payload) == null) {
        try {
          final fetched = await _api.getSurah(editionKey, surah);
          await _cache.putSurah(
            editionKey,
            surah,
            jsonEncode([for (final a in fetched) a.toJson()]),
          );
        } on TranslationApiException catch (error) {
          throw TranslationUnavailable(
            'could not download surah $surah of $editionKey',
            error,
          );
        }
      }
      onProgress?.call(surah, kTranslationSurahCount);
    }
  }

  // ---- edition list cache ------------------------------------------------

  ({List<TranslationEdition> editions, bool fresh})? _readEditionsCache() {
    final raw = _prefs.getString(editionsCacheKey);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final fetchedAtMs = (decoded['fetchedAt'] as num?)?.toInt() ?? 0;
      final list = decoded['editions'];
      if (list is! List) return null;
      final editions = <TranslationEdition>[
        for (final e in list)
          if (e is Map<String, Object?>) TranslationEdition.fromJson(e),
      ];
      if (editions.isEmpty) return null;
      final age = DateTime.now().difference(
        DateTime.fromMillisecondsSinceEpoch(fetchedAtMs),
      );
      return (editions: editions, fresh: age < _editionsTtl);
    } on Object {
      return null;
    }
  }

  Future<void> _writeEditionsCache(List<TranslationEdition> editions) {
    return _prefs.setString(
      editionsCacheKey,
      jsonEncode({
        'fetchedAt': DateTime.now().millisecondsSinceEpoch,
        'editions': [for (final e in editions) e.toJson()],
      }),
    );
  }

  List<TranslatedAyah>? _decodeSurah(String payload) {
    try {
      final decoded = jsonDecode(payload);
      if (decoded is! List) return null;
      return [
        for (final e in decoded)
          if (e is Map<String, Object?>) TranslatedAyah.fromJson(e),
      ];
    } on Object {
      return null;
    }
  }
}
