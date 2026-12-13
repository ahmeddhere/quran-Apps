import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/tasbih_dhikr.dart';
import '../domain/tasbih_period.dart';
import '../domain/tasbih_repository.dart';

/// One dhikr's standing right now, as the picker and reports show it.
@immutable
class TasbihProgress {
  final int count;
  final int loops;
  final int target;

  /// Every tap counted in this progress — kept on its own, so changing
  /// the target never changes it.
  final int total;
  final TasbihPeriod period;

  /// When this progress next starts over on its own (null: never).
  final DateTime? resetsAt;

  const TasbihProgress({
    required this.count,
    required this.loops,
    required this.target,
    required this.total,
    required this.period,
    this.resetsAt,
  });

  /// 0..1 through the current cycle — full once at least one loop is done
  /// and nothing more has been counted since.
  double get cycleFraction {
    if (target <= 0) return 0;
    if (count == 0 && loops > 0) return 1;
    return (count / target).clamp(0, 1).toDouble();
  }

  bool get isComplete => loops > 0;
}

/// Drives the Tasbih counter: which dhikr is active, its progress toward
/// its target, the reader's custom dhikr, and the lifetime/streak stats
/// shown above the dial. Seeded synchronously from [TasbihRepository]
/// (backed by [SharedPreferences], which reads without awaiting) so the
/// screen opens with real numbers on its first frame.
///
/// A dhikr with a [TasbihPeriod] other than none has its progress stamped
/// with the period it belongs to; once that period ends the progress reads
/// as zero, and a timer at each midnight refreshes whatever is on screen.
class TasbihProvider extends ChangeNotifier {
  final TasbihRepository _repository;
  final DateTime Function() _now;

  late final List<TasbihDhikr> _customDhikrs;
  late final Set<String> _hiddenPresetIds;
  late TasbihDhikr _activeDhikr;
  late int _count;
  late int _loops;
  late int _target;
  late int _total;
  late int _step;
  late bool _vibrateEnabled;
  late bool _soundEnabled;
  late int _lifetimeTotal;
  late int _streak;
  DateTime? _lastActiveDate;
  late Map<String, Map<String, TasbihDayEntry>> _log;
  Timer? _rolloverTimer;

  TasbihProvider(this._repository, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now {
    _customDhikrs = _repository.getCustomDhikrs();
    _hiddenPresetIds = _repository.getHiddenPresetIds();
    _vibrateEnabled = _repository.getVibrateEnabled();
    _soundEnabled = _repository.getSoundEnabled();
    _lifetimeTotal = _repository.getLifetimeTotal();
    _streak = _repository.getStreak();
    _lastActiveDate = _repository.getLastActiveDate();
    _log = _repository.getDailyLog();
    _activeDhikr = _findDhikr(_repository.getActiveDhikrId()) ?? presets.first;
    _loadProgressForActive();
    _scheduleRollover();
  }

  /// Every dhikr the picker shows: built-ins the reader kept, then their own.
  List<TasbihDhikr> get presets => [
    ...TasbihPresets.all.where((d) => !_hiddenPresetIds.contains(d.id)),
    ..._customDhikrs,
  ];

  /// [presets] plus deleted built-ins, so reports still name their past days.
  List<TasbihDhikr> get allDhikrs => [...TasbihPresets.all, ..._customDhikrs];

  /// The picker always keeps one dhikr to count.
  bool get canDelete => presets.length > 1;

  TasbihDhikr get activeDhikr => _activeDhikr;
  int get count => _count;
  int get loops => _loops;
  int get target => _target;
  int get total => _total;

  /// How much one tap adds to the active dhikr's count.
  int get step => _step;

  /// [step] for any dhikr — each keeps its own.
  int stepFor(String dhikrId) => _repository.getStep(dhikrId);
  TasbihPeriod get period => _repository.getPeriod(_activeDhikr.id);
  bool get vibrateEnabled => _vibrateEnabled;
  bool get soundEnabled => _soundEnabled;
  int get lifetimeTotal => _lifetimeTotal;
  int get streak => _streak;

  /// Every recorded day: dhikr id → `yyyy-MM-dd` → taps and completions.
  Map<String, Map<String, TasbihDayEntry>> get dailyLog => _log;

  DateTime get now => _now();

  /// The fixed rungs of the lifetime ladder. Past the last one, every
  /// [_milestoneBeyondStep] is a rung, so there is always a next goal.
  static const List<int> milestones = [
    100,
    500,
    1000,
    5000,
    10000,
    50000,
    100000,
  ];
  static const int _milestoneBeyondStep = 100000;

  /// Set by [increment] when that very tap crossed a rung; the screen reads
  /// it once to celebrate, then it is stale until the next crossing.
  int? lastMilestoneReached;

  static int nextMilestoneAfter(int total) {
    for (final m in milestones) {
      if (total < m) return m;
    }
    return (total ~/ _milestoneBeyondStep + 1) * _milestoneBeyondStep;
  }

  /// The lifetime total the reader is working toward, e.g. 500 once 100 has
  /// been passed — the badge climbs instead of wrapping back to zero.
  int get nextMilestone => nextMilestoneAfter(_lifetimeTotal);

  /// The rung most recently passed (0 before the first).
  int get previousMilestone {
    if (_lifetimeTotal >= milestones.last) {
      return _lifetimeTotal ~/ _milestoneBeyondStep * _milestoneBeyondStep;
    }
    var prev = 0;
    for (final m in milestones) {
      if (_lifetimeTotal >= m) prev = m;
    }
    return prev;
  }

  /// 0..1 progress through the current rung, for the bar in the sheet.
  double get milestoneFraction {
    final span = nextMilestone - previousMilestone;
    return span <= 0 ? 0 : (_lifetimeTotal - previousMilestone) / span;
  }

  TasbihDhikr? _findDhikr(String id) {
    for (final dhikr in presets) {
      if (dhikr.id == id) return dhikr;
    }
    return null;
  }

  /// [dhikr]'s progress as of now: zeroed if it was made in a reset period
  /// that has since ended.
  TasbihProgress progressFor(TasbihDhikr dhikr) {
    final period = _repository.getPeriod(dhikr.id);
    final target = _repository.getTarget(dhikr.id, dhikr.defaultTarget);
    final now = _now();
    var count = _repository.getCount(dhikr.id);
    var loops = _repository.getLoops(dhikr.id);
    // Progress saved before the total was stored on its own falls back to
    // what the counter used to show.
    var total = _repository.getTotal(dhikr.id) ?? loops * target + count;
    if (_isStale(dhikr.id, period, now)) {
      count = 0;
      loops = 0;
      total = 0;
    }
    return TasbihProgress(
      count: count,
      loops: loops,
      total: total,
      target: target,
      period: period,
      resetsAt: period.nextStartAfter(now),
    );
  }

  bool _isStale(String dhikrId, TasbihPeriod period, DateTime now) {
    final current = period.startOf(now);
    if (current == null) return false;
    final saved = _repository.getPeriodStart(dhikrId);
    // Progress saved before this dhikr had a period belongs to none; it is
    // adopted into the current one rather than wiped.
    if (saved == null) return false;
    return saved.isBefore(current);
  }

  void _loadProgressForActive() {
    final p = progressFor(_activeDhikr);
    _count = p.count;
    _loops = p.loops;
    _target = p.target;
    _total = p.total;
    _step = _repository.getStep(_activeDhikr.id);
  }

  /// Rolls the active dhikr's progress over if its period just ended.
  void _rollOverIfNeeded() {
    if (_isStale(_activeDhikr.id, period, _now())) {
      _count = 0;
      _loops = 0;
      _total = 0;
    }
  }

  DateTime? _periodStampFor(String dhikrId) =>
      _repository.getPeriod(dhikrId).startOf(_now());

  /// Every period boundary falls on a midnight, so one timer to the next
  /// midnight is enough to refresh the counter and the picker on time.
  void _scheduleRollover() {
    _rolloverTimer?.cancel();
    final now = _now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    _rolloverTimer = Timer(
      nextMidnight.difference(now) + const Duration(seconds: 1),
      () {
        _loadProgressForActive();
        notifyListeners();
        _scheduleRollover();
      },
    );
  }

  /// Re-reads the active dhikr — for when the app comes back to the
  /// foreground after a period may have ended while it was asleep.
  void refresh() {
    _loadProgressForActive();
    _scheduleRollover();
    notifyListeners();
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

  /// Adds one tap — [step] counts — to the current cycle, rolling into a
  /// new loop once the target is reached; anything past the target carries
  /// into the next loop. Returns whether this tap completed a loop, so the
  /// screen can give it a stronger haptic and a brief confirmation.
  bool increment() {
    _rollOverIfNeeded();
    final step = _step;
    _count += step;
    _total += step;
    var loopsDone = 0;
    if (_count >= _target) {
      loopsDone = _count ~/ _target;
      _count %= _target;
      _loops += loopsDone;
    }
    final lifetimeBefore = _lifetimeTotal;
    _lifetimeTotal += step;
    final passed = previousMilestone;
    lastMilestoneReached = passed > lifetimeBefore ? passed : null;
    _bumpStreak();
    _logActivity(TasbihDayEntry(taps: step, completions: loopsDone));
    notifyListeners();
    unawaited(_persistProgress());
    return loopsDone > 0;
  }

  /// Undoes a misclick — steps back one tap ([step] counts), including
  /// across a loop boundary. Does not touch the lifetime total or streak: an undone tap
  /// still happened. Today's report does drop it, so the numbers there
  /// match the counter.
  void decrement() {
    _rollOverIfNeeded();
    if (_count == 0 && _loops == 0) return;
    final position = _loops * _target + _count;
    final back = _step < position ? _step : position;
    final loopsBefore = _loops;
    _loops = (position - back) ~/ _target;
    _count = (position - back) % _target;
    _total = _total - back < 0 ? 0 : _total - back;
    _logActivity(
      TasbihDayEntry(taps: -back, completions: _loops - loopsBefore),
    );
    notifyListeners();
    unawaited(
      _repository.saveProgress(
        _activeDhikr.id,
        count: _count,
        loops: _loops,
        total: _total,
        periodStart: _periodStampFor(_activeDhikr.id),
      ),
    );
  }

  void _logActivity(TasbihDayEntry delta) {
    final today = TasbihPeriod.dateOnly(_now());
    final days = _log.putIfAbsent(_activeDhikr.id, () => {});
    final key = tasbihDayKey(today);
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
    unawaited(_repository.recordActivity(_activeDhikr.id, today, delta));
  }

  /// Clears the active dhikr's count and takes those same taps off the
  /// lifetime total, so the trophy goal (e.g. 157 / 500) drops by exactly
  /// what was reset.
  void reset() {
    _lifetimeTotal = _lifetimeTotal - _total < 0 ? 0 : _lifetimeTotal - _total;
    _count = 0;
    _loops = 0;
    _total = 0;
    notifyListeners();
    unawaited(
      _repository.saveProgress(
        _activeDhikr.id,
        count: 0,
        loops: 0,
        total: 0,
        periodStart: _periodStampFor(_activeDhikr.id),
      ),
    );
    unawaited(
      _repository.saveLifetimeStats(
        total: _lifetimeTotal,
        streak: _streak,
        lastActiveDate: _lastActiveDate ?? _now(),
      ),
    );
  }

  /// Changes the current dhikr's target. Progress already made is kept —
  /// only clamped down if it now exceeds the new, smaller target — rather
  /// than wiped back to zero, so adjusting the target from Settings mid-count
  /// never feels like it threw away a count that was already made.
  Future<void> setTarget(int newTarget) =>
      setTargetFor(_activeDhikr.id, newTarget);

  /// [setTarget] for any dhikr, from the picker's edit sheet.
  Future<void> setTargetFor(String dhikrId, int newTarget) async {
    final dhikr = _findDhikr(dhikrId);
    if (dhikr == null || newTarget <= 0) return;
    final p = progressFor(dhikr);
    if (newTarget == p.target) return;
    final count = p.count > newTarget ? newTarget : p.count;
    if (dhikrId == _activeDhikr.id) {
      _target = newTarget;
      _count = count;
    }
    notifyListeners();
    await _repository.setTarget(dhikrId, newTarget);
    await _repository.saveProgress(
      dhikrId,
      count: count,
      loops: p.loops,
      total: p.total,
      periodStart: _periodStampFor(dhikrId),
    );
    notifyListeners();
  }

  /// Changes how much one tap adds to [dhikrId]'s count. Only that dhikr
  /// changes; what it has counted so far is kept.
  Future<void> setStepFor(String dhikrId, int step) async {
    if (_findDhikr(dhikrId) == null || step < 1) return;
    if (step == _repository.getStep(dhikrId)) return;
    await _repository.setStep(dhikrId, step);
    if (dhikrId == _activeDhikr.id) _step = step;
    notifyListeners();
  }

  /// Changes how often [dhikrId] resets on its own. What has been counted
  /// so far is kept and counts toward the current period of the new
  /// schedule.
  Future<void> setPeriodFor(String dhikrId, TasbihPeriod period) async {
    final dhikr = _findDhikr(dhikrId);
    if (dhikr == null) return;
    final p = progressFor(dhikr);
    if (period == p.period) return;
    await _repository.setPeriod(dhikrId, period);
    await _repository.saveProgress(
      dhikrId,
      count: p.count,
      loops: p.loops,
      total: p.total,
      periodStart: period.startOf(_now()),
    );
    if (dhikrId == _activeDhikr.id) _loadProgressForActive();
    notifyListeners();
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
    TasbihPeriod period = TasbihPeriod.none,
    int step = 1,
  }) async {
    final dhikr = TasbihDhikr(
      id: 'custom_${_now().microsecondsSinceEpoch}',
      arabicText: arabicText,
      transliteration: transliteration,
      translation: '',
      defaultTarget: target,
      isCustom: true,
    );
    _customDhikrs.add(dhikr);
    await _repository.addCustomDhikr(dhikr);
    if (period != TasbihPeriod.none) {
      await _repository.setPeriod(dhikr.id, period);
    }
    if (step > 1) await _repository.setStep(dhikr.id, step);
    selectDhikr(dhikr.id);
  }

  /// Removes [id] from the picker — a dhikr the reader added is deleted, a
  /// built-in one is hidden. Its past days stay in the reports. The last
  /// dhikr left is kept, so there is always one to count.
  Future<void> deleteDhikr(String id) async {
    if (!canDelete) return;
    final index = _customDhikrs.indexWhere((d) => d.id == id);
    final isPreset = TasbihPresets.all.any((d) => d.id == id);
    if (index < 0 && (!isPreset || _hiddenPresetIds.contains(id))) return;
    if (index >= 0) {
      _customDhikrs.removeAt(index);
    } else {
      _hiddenPresetIds.add(id);
    }
    if (_activeDhikr.id == id) {
      _activeDhikr = presets.first;
      _loadProgressForActive();
      unawaited(_repository.setActiveDhikrId(_activeDhikr.id));
    }
    notifyListeners();
    if (index >= 0) {
      await _repository.deleteCustomDhikr(id);
    } else {
      await _repository.hidePreset(id);
    }
  }

  /// The dhikr with [id], or null once a custom one was deleted.
  TasbihDhikr? dhikrById(String id) {
    for (final dhikr in allDhikrs) {
      if (dhikr.id == id) return dhikr;
    }
    return null;
  }

  void _bumpStreak() {
    final today = _now();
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
      total: _total,
      periodStart: _periodStampFor(_activeDhikr.id),
    );
    await _repository.saveLifetimeStats(
      total: _lifetimeTotal,
      streak: _streak,
      lastActiveDate: _lastActiveDate ?? _now(),
    );
  }

  @override
  void dispose() {
    _rolloverTimer?.cancel();
    super.dispose();
  }
}
