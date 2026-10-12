import 'tasbih_dhikr.dart';

/// Persists everything the Tasbih counter needs between launches: each
/// dhikr's own progress and target, the reader's custom dhikr, quick-toggle
/// preferences, and the lifetime/streak stats shown at the top of the
/// screen.
abstract class TasbihRepository {
  String getActiveDhikrId();
  Future<void> setActiveDhikrId(String id);

  /// The tally within the current cycle for [dhikrId] — reset to 0 each time
  /// [getLoops] increments.
  int getCount(String dhikrId);

  /// How many full cycles of [dhikrId] have been completed.
  int getLoops(String dhikrId);

  Future<void> saveProgress(
    String dhikrId, {
    required int count,
    required int loops,
  });

  /// The reader's own target for [dhikrId], or [fallback] (the dhikr's
  /// default) if they never changed it.
  int getTarget(String dhikrId, int fallback);

  Future<void> setTarget(String dhikrId, int target);

  List<TasbihDhikr> getCustomDhikrs();
  Future<void> addCustomDhikr(TasbihDhikr dhikr);
  Future<void> deleteCustomDhikr(String id);

  bool getVibrateEnabled();
  Future<void> setVibrateEnabled({required bool value});

  bool getSoundEnabled();
  Future<void> setSoundEnabled({required bool value});

  /// Every tap ever recorded, across every dhikr — what the trophy badge's
  /// progress toward its next milestone is measured against.
  int getLifetimeTotal();

  /// Consecutive days the reader has counted at least one dhikr.
  int getStreak();

  DateTime? getLastActiveDate();

  Future<void> saveLifetimeStats({
    required int total,
    required int streak,
    required DateTime lastActiveDate,
  });
}
