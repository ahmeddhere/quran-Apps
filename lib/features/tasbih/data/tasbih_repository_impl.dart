import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/tasbih_dhikr.dart';
import '../domain/tasbih_period.dart';
import '../domain/tasbih_repository.dart';

/// Stores Tasbih progress, presets and preferences in [SharedPreferences] —
/// a handful of small values plus two JSON-encoded maps (per-dhikr progress
/// and per-dhikr targets), which is simpler than a table for state this
/// small and never queried by anything but this screen.
class TasbihRepositoryImpl implements TasbihRepository {
  static const _activeDhikrIdKey = 'tasbih.active_dhikr_id';
  static const _countersKey = 'tasbih.counters';
  static const _targetsKey = 'tasbih.targets';
  static const _stepsKey = 'tasbih.steps';
  static const _customDhikrsKey = 'tasbih.custom_dhikrs';
  static const _hiddenPresetsKey = 'tasbih.hidden_presets';
  static const _vibrateEnabledKey = 'tasbih.vibrate_enabled';
  static const _soundEnabledKey = 'tasbih.sound_enabled';
  static const _lifetimeTotalKey = 'tasbih.lifetime_total';
  static const _streakKey = 'tasbih.streak';
  static const _lastActiveDateKey = 'tasbih.last_active_date';
  static const _periodsKey = 'tasbih.periods';
  static const _dailyLogKey = 'tasbih.daily_log';

  final SharedPreferences _prefs;

  TasbihRepositoryImpl(this._prefs);

  Map<String, dynamic> _readJsonMap(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return {};
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  @override
  String getActiveDhikrId() =>
      _prefs.getString(_activeDhikrIdKey) ?? TasbihPresets.all.first.id;

  @override
  Future<void> setActiveDhikrId(String id) =>
      _prefs.setString(_activeDhikrIdKey, id);

  @override
  int getCount(String dhikrId) =>
      ((_readJsonMap(_countersKey)[dhikrId] as Map?)?['count'] as num?)
          ?.toInt() ??
      0;

  @override
  int getLoops(String dhikrId) =>
      ((_readJsonMap(_countersKey)[dhikrId] as Map?)?['loops'] as num?)
          ?.toInt() ??
      0;

  @override
  Future<void> saveProgress(
    String dhikrId, {
    required int count,
    required int loops,
    int? total,
    DateTime? periodStart,
  }) {
    final counters = _readJsonMap(_countersKey);
    counters[dhikrId] = {
      'count': count,
      'loops': loops,
      'total': ?total,
      if (periodStart != null) 'period': tasbihDayKey(periodStart),
    };
    return _prefs.setString(_countersKey, jsonEncode(counters));
  }

  @override
  int? getTotal(String dhikrId) =>
      ((_readJsonMap(_countersKey)[dhikrId] as Map?)?['total'] as num?)
          ?.toInt();

  @override
  DateTime? getPeriodStart(String dhikrId) {
    final raw = (_readJsonMap(_countersKey)[dhikrId] as Map?)?['period'];
    return raw is String ? DateTime.tryParse(raw) : null;
  }

  @override
  TasbihPeriod getPeriod(String dhikrId) =>
      TasbihPeriod.fromName(_readJsonMap(_periodsKey)[dhikrId] as String?);

  @override
  Future<void> setPeriod(String dhikrId, TasbihPeriod period) {
    final periods = _readJsonMap(_periodsKey);
    if (period == TasbihPeriod.none) {
      periods.remove(dhikrId);
    } else {
      periods[dhikrId] = period.name;
    }
    return _prefs.setString(_periodsKey, jsonEncode(periods));
  }

  @override
  Map<String, Map<String, TasbihDayEntry>> getDailyLog() {
    final raw = _readJsonMap(_dailyLogKey);
    return {
      for (final dhikr in raw.entries)
        dhikr.key: {
          for (final day in (dhikr.value as Map).entries)
            day.key as String: TasbihDayEntry.fromJson(
              Map<String, Object?>.from(day.value as Map),
            ),
        },
    };
  }

  @override
  Future<void> recordActivity(
    String dhikrId,
    DateTime day,
    TasbihDayEntry delta,
  ) {
    final log = getDailyLog();
    final days = log.putIfAbsent(dhikrId, () => {});
    final key = tasbihDayKey(day);
    final next = (days[key] ?? const TasbihDayEntry()) + delta;
    final clamped = TasbihDayEntry(
      taps: next.taps < 0 ? 0 : next.taps,
      completions: next.completions < 0 ? 0 : next.completions,
    );
    if (clamped.isEmpty) {
      days.remove(key);
    } else {
      days[key] = clamped;
    }
    // Keep a little over a year — enough for every report the screen draws.
    final cutoff = tasbihDayKey(day.subtract(const Duration(days: 400)));
    for (final d in log.values) {
      d.removeWhere((k, _) => k.compareTo(cutoff) < 0);
    }
    log.removeWhere((_, d) => d.isEmpty);
    return _prefs.setString(
      _dailyLogKey,
      jsonEncode({
        for (final e in log.entries)
          e.key: {for (final d in e.value.entries) d.key: d.value.toJson()},
      }),
    );
  }

  @override
  int getTarget(String dhikrId, int fallback) =>
      (_readJsonMap(_targetsKey)[dhikrId] as num?)?.toInt() ?? fallback;

  @override
  Future<void> setTarget(String dhikrId, int target) {
    final targets = _readJsonMap(_targetsKey);
    targets[dhikrId] = target;
    return _prefs.setString(_targetsKey, jsonEncode(targets));
  }

  @override
  int getStep(String dhikrId) {
    final step = (_readJsonMap(_stepsKey)[dhikrId] as num?)?.toInt() ?? 1;
    return step < 1 ? 1 : step;
  }

  @override
  Future<void> setStep(String dhikrId, int step) {
    final steps = _readJsonMap(_stepsKey);
    if (step <= 1) {
      steps.remove(dhikrId);
    } else {
      steps[dhikrId] = step;
    }
    return _prefs.setString(_stepsKey, jsonEncode(steps));
  }

  @override
  List<TasbihDhikr> getCustomDhikrs() {
    final raw = _prefs.getString(_customDhikrsKey);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => TasbihDhikr.fromJson(Map<String, Object?>.from(e as Map)))
        .toList();
  }

  @override
  Future<void> addCustomDhikr(TasbihDhikr dhikr) {
    final list = getCustomDhikrs()..add(dhikr);
    return _prefs.setString(
      _customDhikrsKey,
      jsonEncode(list.map((d) => d.toJson()).toList()),
    );
  }

  @override
  Future<void> deleteCustomDhikr(String id) {
    final list = getCustomDhikrs()..removeWhere((d) => d.id == id);
    return _prefs.setString(
      _customDhikrsKey,
      jsonEncode(list.map((d) => d.toJson()).toList()),
    );
  }

  @override
  Set<String> getHiddenPresetIds() =>
      (_prefs.getStringList(_hiddenPresetsKey) ?? const []).toSet();

  @override
  Future<void> hidePreset(String id) => _prefs.setStringList(
    _hiddenPresetsKey,
    (getHiddenPresetIds()..add(id)).toList(),
  );

  @override
  bool getVibrateEnabled() => _prefs.getBool(_vibrateEnabledKey) ?? true;

  @override
  Future<void> setVibrateEnabled({required bool value}) =>
      _prefs.setBool(_vibrateEnabledKey, value);

  @override
  bool getSoundEnabled() => _prefs.getBool(_soundEnabledKey) ?? true;

  @override
  Future<void> setSoundEnabled({required bool value}) =>
      _prefs.setBool(_soundEnabledKey, value);

  @override
  int getLifetimeTotal() => _prefs.getInt(_lifetimeTotalKey) ?? 0;

  @override
  int getStreak() => _prefs.getInt(_streakKey) ?? 0;

  @override
  DateTime? getLastActiveDate() {
    final raw = _prefs.getString(_lastActiveDateKey);
    if (raw == null) return null;
    return DateTime.tryParse(raw);
  }

  @override
  Future<void> saveLifetimeStats({
    required int total,
    required int streak,
    required DateTime lastActiveDate,
  }) async {
    await _prefs.setInt(_lifetimeTotalKey, total);
    await _prefs.setInt(_streakKey, streak);
    final dateOnly = DateTime(
      lastActiveDate.year,
      lastActiveDate.month,
      lastActiveDate.day,
    );
    await _prefs.setString(_lastActiveDateKey, dateOnly.toIso8601String());
  }
}
