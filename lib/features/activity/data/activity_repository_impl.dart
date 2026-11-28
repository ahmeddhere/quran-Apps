import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/activity_log.dart';
import '../domain/activity_repository.dart';

/// [ActivityRepository] in `SharedPreferences`, as one JSON document per
/// store — the same approach Tasbih's daily log takes. A day is a few dozen
/// bytes, so years of use stay well inside what preferences handle, and no
/// schema migration has to be coordinated with the user database.
class ActivityRepositoryImpl implements ActivityRepository {
  static const String daysKey = 'activity_log_v1';
  static const String khatmaKey = 'activity_khatma_v1';

  final SharedPreferences _prefs;

  ActivityRepositoryImpl(this._prefs);

  @override
  Map<String, ActivityDay> loadDays() {
    final raw = _prefs.getString(daysKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final json = jsonDecode(raw);
      if (json is! Map) return {};
      return {
        for (final e in json.entries)
          if (e.value is Map && parseActivityDayKey('${e.key}') != null)
            '${e.key}': ActivityDay.fromJson(
              (e.value as Map).cast<String, Object?>(),
            ),
      };
    } on FormatException catch (error) {
      debugPrint('ActivityRepository: unreadable log dropped ($error)');
      return {};
    }
  }

  @override
  Future<void> saveDays(Map<String, ActivityDay> days) => _prefs.setString(
    daysKey,
    jsonEncode({
      for (final e in days.entries)
        if (!e.value.isEmpty) e.key: e.value.toJson(),
    }),
  );

  @override
  KhatmaProgress loadKhatma() {
    final raw = _prefs.getString(khatmaKey);
    if (raw == null || raw.isEmpty) return KhatmaProgress();
    try {
      final json = jsonDecode(raw);
      if (json is! Map) return KhatmaProgress();
      return KhatmaProgress.fromJson(json.cast<String, Object?>());
    } on FormatException catch (error) {
      debugPrint('ActivityRepository: unreadable Khatma dropped ($error)');
      return KhatmaProgress();
    }
  }

  @override
  Future<void> saveKhatma(KhatmaProgress khatma) =>
      _prefs.setString(khatmaKey, jsonEncode(khatma.toJson()));
}
