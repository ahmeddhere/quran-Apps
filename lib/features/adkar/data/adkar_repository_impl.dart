import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/adkar.dart';
import '../domain/adkar_repository.dart';
import 'adkar_database_data_source.dart';

/// Reads the Hisnul Muslim catalog straight from the user database — it's
/// already there from the moment the database is created, seeded by
/// `AdkarTable.migrations` itself (see `adkar_seed_data.dart`, generated
/// from hisnmuslim.com). There is no JSON asset to parse and no first-run
/// import step; a schema refresh is how the dataset ever changes.
///
/// Favorites, counters and the show-translation preference stay in
/// [SharedPreferences] — a favorited category-id list, a single
/// JSON-encoded counts map, and one bool, the same shape Tasbih's progress
/// uses (see `TasbihRepositoryImpl`), which is simpler than a table for
/// state this small and never queried by anything but this screen.
/// Favorites/counts are keyed by category/dhikr id, both of which are
/// hisnmuslim.com's own stable ids.
class AdkarRepositoryImpl implements AdkarRepository {
  static const _favoritesKey = 'adkar.favorites';
  static const _countsKey = 'adkar.counts';
  static const _showTranslationKey = 'adkar.showTranslation';

  final SharedPreferences _prefs;
  final AdkarDatabaseDataSource _dataSource;

  AdkarRepositoryImpl(this._prefs, this._dataSource);

  @override
  Future<List<AdkarCategory>> loadCategories() =>
      _dataSource.getAllCategories();

  Set<int> _readFavorites() =>
      (_prefs.getStringList(_favoritesKey) ?? const []).map(int.parse).toSet();

  @override
  Set<int> getFavoriteCategoryIds() => _readFavorites();

  @override
  Future<void> setCategoryFavorite(int categoryId, {required bool value}) {
    final favorites = _readFavorites();
    if (value) {
      favorites.add(categoryId);
    } else {
      favorites.remove(categoryId);
    }
    return _prefs.setStringList(
      _favoritesKey,
      favorites.map((id) => '$id').toList(),
    );
  }

  Map<String, dynamic> _readCounts() {
    final raw = _prefs.getString(_countsKey);
    if (raw == null) return {};
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  @override
  int getCount(String key) => (_readCounts()[key] as num?)?.toInt() ?? 0;

  @override
  Future<void> saveCount(String key, int count) {
    final counts = _readCounts();
    counts[key] = count;
    return _prefs.setString(_countsKey, jsonEncode(counts));
  }

  @override
  Future<void> resetCategoryCounts(int categoryId) {
    final counts = _readCounts()
      ..removeWhere((key, _) => key.startsWith('$categoryId:'));
    return _prefs.setString(_countsKey, jsonEncode(counts));
  }

  @override
  bool getShowTranslation() => _prefs.getBool(_showTranslationKey) ?? false;

  @override
  Future<void> setShowTranslation({required bool value}) =>
      _prefs.setBool(_showTranslationKey, value);
}
