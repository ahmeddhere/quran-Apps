import 'activity_log.dart';

/// Persists the activity log and the Khatma in progress — see
/// [ActivityDay] and [KhatmaProgress].
abstract class ActivityRepository {
  /// Every recorded day, keyed by `yyyy-MM-dd` (see [activityDayKey]).
  Map<String, ActivityDay> loadDays();

  Future<void> saveDays(Map<String, ActivityDay> days);

  KhatmaProgress loadKhatma();

  Future<void> saveKhatma(KhatmaProgress khatma);
}
