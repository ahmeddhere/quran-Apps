import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/mushaf.dart';
import '../../adkar/domain/adkar.dart';
import '../domain/activity_log.dart';
import '../domain/activity_repository.dart';

/// Records what the reader does, as they do it, into the activity log the
/// Library's Activity Report is drawn from (see [ActivityDay]).
///
/// A page or hadith only counts once the reader has stayed on it, with the
/// app in front and the screen actually showing it, for a few seconds — so
/// flicking through the Mushaf to find a page, or swiping past hadiths, does
/// not count as reading them.
class ActivityProvider extends ChangeNotifier with WidgetsBindingObserver {
  /// Seconds on a Mushaf page before it counts as read.
  static const int quranDwellSeconds = 40;

  /// Seconds on a hadith before it counts as read.
  static const int hadithDwellSeconds = 20;

  static const Duration _writeDelay = Duration(seconds: 1);

  final ActivityRepository _repository;

  /// Whether the app is in front. Overridable so tests don't need a binding.
  final bool Function() _isForeground;

  late final Map<String, ActivityDay> _days;
  late KhatmaProgress _khatma;

  ActivityProvider(this._repository, {bool Function()? isForeground})
    : _isForeground = isForeground ?? _bindingResumed {
    _days = _repository.loadDays();
    _khatma = _repository.loadKhatma();
    WidgetsBinding.instance.addObserver(this);
  }

  /// The app's recorder, or null where none is provided (widget tests that
  /// build a screen on its own).
  static ActivityProvider? maybeOf(BuildContext context) {
    try {
      return Provider.of<ActivityProvider>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  static bool _bindingResumed() {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  /// Every recorded day, keyed by [activityDayKey]. Read-only.
  Map<String, ActivityDay> get days => Map.unmodifiable(_days);

  KhatmaProgress get khatma => _khatma;

  DateTime get now => clock.now();

  ActivityDay? dayOf(DateTime date) => _days[activityDayKey(date)];

  ActivityDay _today() =>
      _days.putIfAbsent(activityDayKey(clock.now()), ActivityDay.new);

  // ── Quran ────────────────────────────────────────────────────────────

  /// Set by the Mushaf reader: whether its page is what's on screen right
  /// now (no other route covering it). Null counts as visible.
  bool Function()? quranVisible;

  int? _quranPage;
  int _quranSeconds = 0;
  String? _quranCreditedDay;
  Timer? _quranTicker;

  /// The Mushaf now shows [page]. Starts its dwell; the previous page's, if
  /// still running, is dropped.
  void quranPageShown(int page) {
    if (page < Mushaf.firstPage || page > Mushaf.lastPage) return;
    if (page == _quranPage && _quranTicker != null) return;
    _quranPage = page;
    _quranSeconds = 0;
    _quranCreditedDay = null;
    _armQuran();
  }

  void _armQuran() {
    _quranTicker?.cancel();
    _quranTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_isForeground() || !(quranVisible?.call() ?? true)) return;
      _quranSeconds++;
      if (_quranSeconds < quranDwellSeconds) return;
      _quranTicker?.cancel();
      _quranTicker = null;
      final page = _quranPage;
      if (page != null) _creditQuranPage(page);
    });
  }

  void _creditQuranPage(int page) {
    final now = clock.now();
    final today = DateTime(now.year, now.month, now.day);
    _quranCreditedDay = activityDayKey(now);
    _today().quranPages.add(page);
    final started = _khatma.started ?? today;
    final pages = {..._khatma.pages, page};
    if (pages.length >= Mushaf.pageCount) {
      _khatma = KhatmaProgress(
        completed: [
          ..._khatma.completed,
          CompletedKhatma(started: started, finished: today),
        ],
      );
    } else {
      _khatma = KhatmaProgress(
        started: started,
        pages: pages,
        completed: _khatma.completed,
      );
    }
    unawaited(_repository.saveKhatma(_khatma));
    _changed();
  }

  /// Sets the Khatma in progress aside and starts a fresh one from the next
  /// page read. Finished Khatmas are kept.
  Future<void> startNewKhatma() async {
    _khatma = KhatmaProgress(completed: _khatma.completed);
    notifyListeners();
    await _repository.saveKhatma(_khatma);
  }

  // ── Hadith ───────────────────────────────────────────────────────────

  Timer? _hadithTimer;
  int _hadithSeconds = 0;

  /// A hadith of [bookId], known by [key], is now on screen.
  void hadithShown(int bookId, String key) {
    _hadithTimer?.cancel();
    _hadithSeconds = 0;
    _hadithTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_isForeground()) return;
      _hadithSeconds++;
      if (_hadithSeconds < hadithDwellSeconds) return;
      _hadithTimer?.cancel();
      _hadithTimer = null;
      final keys = _today().hadiths.putIfAbsent(bookId, () => <String>{});
      if (keys.add(key)) _changed();
    });
  }

  /// The hadith reader closed: whatever was on screen didn't stay long
  /// enough to count.
  void hadithLeft() {
    _hadithTimer?.cancel();
    _hadithTimer = null;
  }

  // ── Adkar ────────────────────────────────────────────────────────────

  /// One tap ([delta] 1) or undo (-1) on [dhikr] in [category];
  /// [categoryDone] says whether every dhikr in it is now at its target.
  void adkarCounted(
    AdkarCategory category,
    AdkarDhikr dhikr,
    int delta, {
    required bool categoryDone,
  }) {
    final today = _today();
    final byDhikr = today.adkarTaps.putIfAbsent(
      category.id,
      () => <int, int>{},
    );
    final next = (byDhikr[dhikr.id] ?? 0) + delta;
    if (next > 0) {
      byDhikr[dhikr.id] = next;
    } else {
      byDhikr.remove(dhikr.id);
      if (byDhikr.isEmpty) today.adkarTaps.remove(category.id);
    }
    if (categoryDone && delta > 0) today.adkarCompleted.add(category.id);
    _changed();
  }

  /// Seconds a dhikr must stay on screen in the Adkar reader before it
  /// counts as said.
  static const int adkarDwellSeconds = 6;

  /// The Adkar reader kept [dhikr] of [category] on screen long enough (see
  /// [adkarDwellSeconds]): it counts as said today, its full repetitions.
  /// The reader has no tap counter, so this is how its Duas — the Morning
  /// and Evening lists among them — reach the log. Saying it again the same
  /// day changes nothing.
  void adkarRead(AdkarCategory category, AdkarDhikr dhikr) {
    final today = _today();
    final byDhikr = today.adkarTaps.putIfAbsent(
      category.id,
      () => <int, int>{},
    );
    final target = _targetOf(dhikr);
    if ((byDhikr[dhikr.id] ?? 0) >= target) return;
    byDhikr[dhikr.id] = target;
    if (category.items.every((d) => (byDhikr[d.id] ?? 0) >= _targetOf(d))) {
      today.adkarCompleted.add(category.id);
    }
    _changed();
  }

  static int _targetOf(AdkarDhikr dhikr) {
    final n = dhikr.count ?? 1;
    return n < 1 ? 1 : n;
  }

  // ── Persistence ──────────────────────────────────────────────────────

  Timer? _writeTimer;

  void _changed() {
    notifyListeners();
    _writeTimer?.cancel();
    _writeTimer = Timer(_writeDelay, _flush);
  }

  void _flush() {
    _writeTimer?.cancel();
    _writeTimer = null;
    unawaited(_repository.saveDays(_days));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      if (_writeTimer != null) _flush();
    }
    // Back in front on a new day with the same page still open: that page
    // is read again today, so its dwell starts over.
    if (state == AppLifecycleState.resumed &&
        _quranPage != null &&
        _quranTicker == null &&
        _quranCreditedDay != activityDayKey(clock.now())) {
      _quranSeconds = 0;
      _armQuran();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _quranTicker?.cancel();
    _hadithTimer?.cancel();
    if (_writeTimer != null) _flush();
    super.dispose();
  }
}
