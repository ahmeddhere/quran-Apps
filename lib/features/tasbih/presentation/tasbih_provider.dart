import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/tasbih_dhikr.dart';
import '../domain/tasbih_repository.dart';

/// Drives the Tasbih counter: which dhikr is active, its progress toward
/// its target, the reader's custom dhikr, and the lifetime/streak stats
/// shown above the dial. Seeded synchronously from [TasbihRepository]
/// (backed by [SharedPreferences], which reads without awaiting) so the
/// screen opens with real numbers on its first frame.
class TasbihProvider extends ChangeNotifier {
  static const int milestoneStep = 100;

  final TasbihRepository _repository;

  late final List<TasbihDhikr> _customDhikrs;
  late TasbihDhikr _activeDhikr;
  late int _count;
  late int _loops;
  late int _target;
  late bool _vibrateEnabled;
  late bool _soundEnabled;
  late int _lifetimeTotal;
  late int _streak;
  DateTime? _lastActiveDate;

  TasbihProvider(this._repository) {
    _customDhikrs = _repository.getCustomDhikrs();
    _vibrateEnabled = _repository.getVibrateEnabled();
    _soundEnabled = _repository.getSoundEnabled();
    _lifetimeTotal = _repository.getLifetimeTotal();
    _streak = _repository.getStreak();
    _lastActiveDate = _repository.getLastActiveDate();
    _activeDhikr = _findDhikr(_repository.getActiveDhikrId()) ?? presets.first;
    _loadProgressForActive();
  }

  List<TasbihDhikr> get presets => [...TasbihPresets.all, ..._customDhikrs];

  TasbihDhikr get activeDhikr => _activeDhikr;
  int get count => _count;
  int get loops => _loops;
  int get target => _target;
  bool get vibrateEnabled => _vibrateEnabled;
  bool get soundEnabled => _soundEnabled;
  int get lifetimeTotal => _lifetimeTotal;
  int get streak => _streak;

  /// Progress toward the next round-numbered lifetime milestone, e.g. 5/100.
  int get milestoneProgress => _lifetimeTotal % milestoneStep;

  TasbihDhikr? _findDhikr(String id) {
    for (final dhikr in presets) {
      if (dhikr.id == id) return dhikr;
    }
    return null;
  }

  void _loadProgressForActive() {
    _count = _repository.getCount(_activeDhikr.id);
    _loops = _repository.getLoops(_activeDhikr.id);
    _target = _repository.getTarget(
      _activeDhikr.id,
      _activeDhikr.defaultTarget,
    );
  }

  void selectDhikr(String id) {
    if (id == _activeDhikr.id) return;
    final dhikr = _findDhikr(id);
    if (dhikr == null) return;
    _activeDhikr = dhikr;
    _loadProgressForActive();
    notifyListeners();
    unawaited(_repository.setActiveDhikrId(id));
  }

  /// Adds one tap to the current cycle, rolling into a new loop once the
  /// target is reached. Returns whether this tap completed a loop, so the
  /// screen can give it a stronger haptic and a brief confirmation.
  bool increment() {
    _count++;
    var loopCompleted = false;
    if (_count >= _target) {
      _count = 0;
      _loops++;
      loopCompleted = true;
    }
    _lifetimeTotal++;
    _bumpStreak();
    notifyListeners();
    unawaited(_persistProgress());
    return loopCompleted;
  }

  /// Undoes a misclick — steps back one tap, including across a loop
  /// boundary. Does not touch the lifetime total or streak: an undone tap
  /// still happened.
  void decrement() {
    if (_count == 0 && _loops == 0) return;
    if (_count == 0) {
      _loops--;
      _count = _target - 1;
    } else {
      _count--;
    }
    notifyListeners();
    unawaited(
      _repository.saveProgress(_activeDhikr.id, count: _count, loops: _loops),
    );
  }

  void reset() {
    _count = 0;
    _loops = 0;
    notifyListeners();
    unawaited(_repository.saveProgress(_activeDhikr.id, count: 0, loops: 0));
  }

  /// Changes the current dhikr's target. Progress already made is kept —
  /// only clamped down if it now exceeds the new, smaller target — rather
  /// than wiped back to zero, so adjusting the target from Settings mid-count
  /// never feels like it threw away a count that was already made.
  Future<void> setTarget(int newTarget) async {
    if (newTarget <= 0 || newTarget == _target) return;
    _target = newTarget;
    if (_count > _target) _count = _target;
    notifyListeners();
    await _repository.setTarget(_activeDhikr.id, newTarget);
    await _repository.saveProgress(
      _activeDhikr.id,
      count: _count,
      loops: _loops,
    );
  }

  Future<void> setVibrateEnabled({required bool value}) async {
    if (value == _vibrateEnabled) return;
    _vibrateEnabled = value;
    notifyListeners();
    await _repository.setVibrateEnabled(value: value);
  }

  Future<void> setSoundEnabled({required bool value}) async {
    if (value == _soundEnabled) return;
    _soundEnabled = value;
    notifyListeners();
    await _repository.setSoundEnabled(value: value);
  }

  Future<void> addCustomDhikr({
    required String transliteration,
    required String arabicText,
    required int target,
  }) async {
    final dhikr = TasbihDhikr(
      id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
      arabicText: arabicText,
      transliteration: transliteration,
      translation: '',
      defaultTarget: target,
      isCustom: true,
    );
    _customDhikrs.add(dhikr);
    await _repository.addCustomDhikr(dhikr);
    selectDhikr(dhikr.id);
  }

  void _bumpStreak() {
    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);
    final last = _lastActiveDate;
    if (last == null) {
      _streak = 1;
    } else {
      final diff = todayOnly
          .difference(DateTime(last.year, last.month, last.day))
          .inDays;
      if (diff == 1) {
        _streak++;
      } else if (diff > 1) {
        _streak = 1;
      }
      // diff == 0 (already counted today): streak stays as-is.
    }
    _lastActiveDate = todayOnly;
  }

  Future<void> _persistProgress() async {
    await _repository.saveProgress(
      _activeDhikr.id,
      count: _count,
      loops: _loops,
    );
    await _repository.saveLifetimeStats(
      total: _lifetimeTotal,
      streak: _streak,
      lastActiveDate: _lastActiveDate ?? DateTime.now(),
    );
  }
}
