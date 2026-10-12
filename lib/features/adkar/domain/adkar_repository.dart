import 'adkar.dart';

/// Loads the bundled Hisnul Muslim catalog and persists everything the
/// reader does with it: which Duas (categories) are favorited, and each
/// individual dua's tap-counter progress. Favorites are at the Dua/category
/// level — the same thing "All Dhikr" lists — not at the level of the
/// individual duas inside one, so a favorited Dua shows as a single row
/// wherever favorites are shown, matching how the catalog itself is
/// browsed. Counters stay per individual dua, addressed by `key` —
/// `"categoryId:dhikrId"` (see `AdkarProvider.keyFor`), since a dua's own
/// id is only unique within its category.
abstract class AdkarRepository {
  /// The catalog, read from the database — already seeded there by
  /// `AdkarTable.migrations`. Called once, at startup.
  Future<List<AdkarCategory>> loadCategories();

  Set<int> getFavoriteCategoryIds();
  Future<void> setCategoryFavorite(int categoryId, {required bool value});

  int getCount(String key);
  Future<void> saveCount(String key, int count);

  /// Zeroes every dua's counter within [categoryId] — what the reader
  /// screen's reset action calls.
  Future<void> resetCategoryCounts(int categoryId);

  /// Whether the reader shows each dhikr's English translation underneath
  /// its Arabic text — a reader-wide preference, on by default, toggled
  /// from the reader screen's menu (see `AdkarReaderScreen._openMenu`).
  bool getShowTranslation();
  Future<void> setShowTranslation({required bool value});
}
