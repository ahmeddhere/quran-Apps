import 'tasbih_dhikr.dart';
import 'tasbih_period.dart';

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

  /// Saves the cycle tally and loops. [periodStart] stamps which reset
  /// period the progress belongs to, so a later read can tell it is stale
  /// once that period has ended (null for a dhikr that never resets).
  Future<void> saveProgress(
    String dhikrId, {
    required int count,
    required int loops,
    int? total,
    DateTime? periodStart,
  });

  /// Every tap counted in [dhikrId]'s current progress, or null for
  /// progress saved before this was stored.
  int? getTotal(String dhikrId);

  /// The period start saved alongside [dhikrId]'s progress, if any.
  DateTime? getPeriodStart(String dhikrId);

  /// How often [dhikrId]'s progress resets on its own ([TasbihPeriod.none]
  /// unless the reader chose otherwise).
  TasbihPeriod getPeriod(String dhikrId);

  Future<void> setPeriod(String dhikrId, TasbihPeriod period);

  /// Every recorded day of activity: dhikr id → `yyyy-MM-dd` → entry.
  Map<String, Map<String, TasbihDayEntry>> getDailyLog();

  /// Adds [delta] (which may be negative, for an undo) to [dhikrId]'s entry
  /// for [day].
  Future<void> recordActivity(
    String dhikrId,
    DateTime day,
    TasbihDayEntry delta,
  );

  /// The reader's own target for [dhikrId], or [fallback] (the dhikr's
  /// default) if they never changed it.
  int getTarget(String dhikrId, int fallback);

  Future<void> setTarget(String dhikrId, int target);

  /// How much one tap adds to [dhikrId]'s count — 1 unless the reader chose
  /// otherwise (e.g. 10 when counting on all ten fingers at once).
  int getStep(String dhikrId);

  Future<void> setStep(String dhikrId, int step);

  List<TasbihDhikr> getCustomDhikrs();
  Future<void> addCustomDhikr(TasbihDhikr dhikr);
  Future<void> deleteCustomDhikr(String id);

  /// Ids of built-in dhikr the reader deleted from the picker.
  Set<String> getHiddenPresetIds();
  Future<void> hidePreset(String id);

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
