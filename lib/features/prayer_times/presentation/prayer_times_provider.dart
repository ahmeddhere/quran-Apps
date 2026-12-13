import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../qibla/domain/qibla_location_result.dart';
import '../../qibla/domain/qibla_location_source.dart';
import '../data/prayer_notification_service.dart';
import '../domain/method_suggestion.dart';
import '../domain/prayer_alerts.dart';
import '../domain/prayer_times_calculator.dart';

/// What the Prayer Times screen shows. Mirrors the Qibla screen's location
/// states, since both read the same GPS source.
enum PrayerTimesStatus {
  loading,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  positionUnavailable,
  ready,
}

/// Why no Aadhan will play, when none will.
enum PrayerAlertsProblem {
  /// Turned off in this app.
  off,

  /// On here, but the phone blocks this app's notifications.
  blocked,
}

/// Drives Awqaat as-Salaat: finds the reader's position once (reusing the
/// Qibla tool's [QiblaLocationSource]), computes the day's times offline and
/// ticks a countdown to the next prayer.
///
/// The last good fix and the chosen method are kept in [SharedPreferences],
/// so the table opens instantly next time — even with GPS off — while a
/// fresh fix is fetched quietly behind it.
class PrayerTimesProvider extends ChangeNotifier {
  static const _kLatitude = 'prayer_times.latitude';
  static const _kLongitude = 'prayer_times.longitude';
  static const _kMethod = 'prayer_times.method';
  static const _kMadhab = 'prayer_times.madhab';
  static const _kNotify = 'prayer_times.notify';
  static const _kAutoLocation = 'prayer_times.auto_location';
  static const _kVoice = 'prayer_times.voice';
  static const _kExactAsked = 'prayer_times.exact_asked';
  static const _kAlert = 'prayer_times.alert';

  /// One key per prayer: 'prayer_times.alert.fajr' and so on.
  static String _kAlertFor(Prayer p) => '$_kAlert.${p.name}';

  /// How many days ahead notifications are written on each sync.
  static const int _notifyDays = 3;

  /// How long after a prayer's time [refreshSchedule] keeps its hands off:
  /// Android may deliver an inexact alarm up to an hour late, so the Aadhan
  /// can still be on its way (or playing), and re-scheduling would cancel it.
  static const Duration _adhanWindow = Duration(hours: 1);

  late final QiblaLocationSource _locationSource;
  final Future<SharedPreferences> _prefs;
  final DateTime Function() _clock;
  final PrayerNotifier _notifier;
  final PrayerNotificationText Function()? _notificationText;

  PrayerTimesStatus _status = PrayerTimesStatus.loading;
  double? _latitude;
  double? _longitude;
  CalculationMethod _method = CalculationMethod.muslimWorldLeague;
  AsrMadhab _madhab = AsrMadhab.standard;
  bool _methodChosen = false;
  bool _notify = true;
  bool _autoLocation = true;
  bool _notifyAllowed = true;
  bool _exactAllowed = true;
  bool _exactAsked = false;
  bool _applying = false;
  AdhanVoice _voice = AdhanVoice.makkah;
  Map<Prayer, PrayerAlertSetting> _alerts = _defaultAlerts;

  static const Map<Prayer, PrayerAlertSetting> _defaultAlerts = {
    Prayer.fajr: PrayerAlertSetting(),
    Prayer.dhuhr: PrayerAlertSetting(),
    Prayer.asr: PrayerAlertSetting(),
    Prayer.maghrib: PrayerAlertSetting(),
    Prayer.isha: PrayerAlertSetting(),
  };
  PrayerDay? _today;
  PrayerDay? _tomorrow;
  Timer? _ticker;
  bool _disposed = false;

  PrayerTimesProvider({
    required QiblaLocationSource locationSource,
    Future<SharedPreferences>? prefs,
    DateTime Function()? clock,
    PrayerNotifier? notifier,
    PrayerNotificationText Function()? notificationText,
  }) : _locationSource = locationSource,
       _prefs = prefs ?? SharedPreferences.getInstance(),
       _clock = clock ?? DateTime.now,
       _notifier = notifier ?? LocalPrayerNotifier(),
       _notificationText = notificationText {
    unawaited(_start());
  }

  /// Never starts and never reads GPS — only for [refreshSchedule].
  PrayerTimesProvider._saved({
    required Future<SharedPreferences> prefs,
    required DateTime Function() clock,
    required PrayerNotifier notifier,
    required PrayerNotificationText Function() notificationText,
  }) : _prefs = prefs,
       _clock = clock,
       _notifier = notifier,
       _notificationText = notificationText;

  /// Writes the next few days' notifications again from what is saved — the
  /// last location and the reader's settings — without the Prayer Times
  /// screen. Called as the app opens, so the Aadhan does not run out for a
  /// reader who never visits that screen.
  ///
  /// False when a prayer's time has only just begun and it should be tried
  /// again later; true otherwise, also when there is nothing to schedule
  /// (no setup yet, or notifications off).
  static Future<bool> refreshSchedule({
    required PrayerNotificationText Function() notificationText,
    Future<SharedPreferences>? prefs,
    DateTime Function()? clock,
    PrayerNotifier? notifier,
  }) async {
    final saved = PrayerTimesProvider._saved(
      prefs: prefs ?? SharedPreferences.getInstance(),
      clock: clock ?? DateTime.now,
      notifier: notifier ?? LocalPrayerNotifier(askPermission: false),
      notificationText: notificationText,
    );
    try {
      saved._load(await saved._prefs);
      if (!saved._methodChosen || !saved._notify) return true;
      final upcoming = saved._upcoming();
      if (upcoming.isEmpty) return true;
      final current = saved.now;
      for (final (prayer, time) in upcoming) {
        if (prayer.isPrayer &&
            !time.isAfter(current) &&
            current.difference(time) < _adhanWindow) {
          return false;
        }
      }
      await saved._syncNotifications();
      return true;
    } finally {
      saved.dispose();
    }
  }

  PrayerTimesStatus get status => _status;
  double? get latitude => _latitude;
  double? get longitude => _longitude;
  CalculationMethod get method => _method;
  AsrMadhab get madhab => _madhab;

  /// A notification when each prayer's time begins. On — with the
  /// Aadhan for all five — until the reader turns it off; a saved choice,
  /// on or off, is always kept.
  bool get notify => _notify;

  /// Read GPS on every visit (on by default). Off keeps the saved location,
  /// for a reader who prays by one city's timetable wherever the phone is.
  bool get autoLocation => _autoLocation;

  /// The Aadhan recitation played by [PrayerAlert.adhan] notifications.
  AdhanVoice get voice => _voice;

  /// How each of the five prayers notifies — its own on/off, full Aadhan
  /// or the usual short sound, and silent / vibrate / sound / both.
  Map<Prayer, PrayerAlertSetting> get alerts => _alerts;

  /// True until the reader has picked a method once — the screen shows the
  /// first-time setup instead of the table while it is.
  bool get needsSetup => !_methodChosen;

  /// What the setup pre-selects: the usual method for the reader's country.
  CalculationMethod get suggestedMethod {
    final lat = _latitude;
    final lng = _longitude;
    if (lat == null || lng == null) return CalculationMethod.muslimWorldLeague;
    return MethodSuggestion.forLocation(lat, lng);
  }

  /// Android is holding the Aadhan to inexact alarms (up to an hour late)
  /// until the reader allows "Alarms & reminders".
  bool get needsExactPermission => !_exactAllowed;

  /// Time to explain that permission, once — with the Aadhan on, setup done
  /// and no other system prompt (notifications) up.
  bool get shouldAskExact =>
      !_exactAllowed &&
      !_exactAsked &&
      _notify &&
      _notifyAllowed &&
      _methodChosen &&
      !_applying;

  /// Null while the Aadhan can play. The screen shows the rest, so it never
  /// looks on while the phone stays quiet.
  PrayerAlertsProblem? get alertsProblem {
    if (!_notify) return PrayerAlertsProblem.off;
    return _notifyAllowed ? null : PrayerAlertsProblem.blocked;
  }

  /// Turns the Aadhan on here and asks the phone to allow it.
  Future<void> turnOnAlerts() async {
    if (_applying) return;
    _applying = true;
    try {
      if (!_notify) {
        _notify = true;
        await (await _prefs).setBool(_kNotify, true);
      }
      await _notifier.allowNotify();
      _notifyAllowed = await _notifier.canNotify();
      if (!_disposed) await _syncNotifications();
    } finally {
      _applying = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Reads the phone's notification switch again — it can be changed there
  /// at any time.
  Future<void> _checkNotify() async {
    final allowed = await _notifier.canNotify();
    if (_disposed || _applying || allowed == _notifyAllowed) return;
    _notifyAllowed = allowed;
    notifyListeners();
    if (allowed) await _syncNotifications();
  }

  /// The explanation was shown; it does not come back by itself.
  Future<void> exactAsked() async {
    _exactAsked = true;
    await (await _prefs).setBool(_kExactAsked, true);
  }

  /// Opens the system page, and re-schedules if the reader allowed it.
  Future<void> allowExact() async {
    await _notifier.requestExact();
    await _checkExact();
  }

  /// Reads the permission again; newly allowed, every Aadhan is written
  /// again as an exact alarm.
  Future<void> _checkExact() async {
    final allowed = await _notifier.canBeExact();
    if (_disposed || allowed == _exactAllowed) return;
    _exactAllowed = allowed;
    notifyListeners();
    if (allowed) await _syncNotifications();
  }

  /// Saves every setting at once, leaves first-time setup if it was up,
  /// and re-schedules (or cancels) the notifications.
  Future<void> applySettings({
    required CalculationMethod method,
    required AsrMadhab madhab,
    bool? notify,
    bool? autoLocation,
    AdhanVoice? voice,
    Map<Prayer, PrayerAlertSetting>? alerts,
  }) async {
    _method = method;
    _voice = voice ?? _voice;
    if (alerts != null) _alerts = {..._alerts, ...alerts};
    _madhab = madhab;
    _notify = notify ?? _notify;
    _autoLocation = autoLocation ?? _autoLocation;
    _methodChosen = true;
    _applying = true;
    _recompute();
    notifyListeners();
    final prefs = await _prefs;
    await prefs.setString(_kMethod, method.name);
    await prefs.setString(_kMadhab, madhab.name);
    await prefs.setBool(_kNotify, _notify);
    await prefs.setBool(_kAutoLocation, _autoLocation);
    await prefs.setString(_kVoice, _voice.name);
    for (final MapEntry(key: p, value: a) in _alerts.entries) {
      await prefs.setString(_kAlertFor(p), a.encode());
    }
    await _syncNotifications();
    // The sync may just have asked, and been refused.
    _notifyAllowed = await _notifier.canNotify();
    _applying = false;
    if (!_disposed) notifyListeners();
  }

  /// Every prayer from now over the next few days, for the notifier.
  List<(Prayer, DateTime)> _upcoming() {
    final lat = _latitude;
    final lng = _longitude;
    if (lat == null || lng == null) return const [];
    final start = now;
    return [
      for (var d = 0; d < _notifyDays; d++)
        for (final e in PrayerTimesCalculator.forDate(
          date: DateTime(start.year, start.month, start.day + d),
          latitude: lat,
          longitude: lng,
          method: _method,
          madhab: _madhab,
        ).times.entries)
          (e.key, e.value),
    ];
  }

  Future<void> _syncNotifications() async {
    final text = _notificationText;
    if (text == null || !_methodChosen) return;
    // Nothing on and nothing ever turned on: no need to touch the plugin.
    if (!_notify && !_notifyWasOn) return;
    _notifyWasOn = _notify;
    await _notifier.sync(
      enabled: _notify,
      upcoming: _upcoming(),
      text: text(),
      alerts: _alerts,
      voice: _voice,
      // Fajr's Aadhan adds "prayer is better than sleep", so Fajr always
      // plays it, whichever voice the reader chose for the rest.
      fajrVoice: AdhanVoice.chebaeFajr,
    );
  }

  bool _notifyWasOn = false;

  DateTime get now => _clock();

  /// Today's times. Non-null once [status] is [PrayerTimesStatus.ready].
  PrayerDay? get today {
    _rollDayIfNeeded();
    return _today;
  }

  /// The next of the five prayers (sunrise skipped) and when it starts —
  /// tomorrow's Fajr after Isha.
  (Prayer, DateTime)? get nextPrayer {
    final day = today;
    final tomorrow = _tomorrow;
    if (day == null || tomorrow == null) return null;
    final current = now;
    for (final prayer in Prayer.values) {
      if (!prayer.isPrayer) continue;
      if (day[prayer].isAfter(current)) return (prayer, day[prayer]);
    }
    return (Prayer.fajr, tomorrow[Prayer.fajr]);
  }

  /// The prayer whose Aadhan has gone but whose Iqamah is still ahead, and
  /// when that Iqamah is — null between Iqamah and the next Aadhan.
  (Prayer, DateTime)? get pendingIqamah {
    final day = today;
    if (day == null) return null;
    final current = now;
    for (final prayer in Prayer.values) {
      final iqamah = IqamahConfig.iqamahFor(prayer, day[prayer]);
      if (iqamah == null) continue;
      if (!day[prayer].isAfter(current) && iqamah.isAfter(current)) {
        return (prayer, iqamah);
      }
    }
    return null;
  }

  /// [days] consecutive days of times, starting on [from] (a calendar date).
  /// Computed offline on demand — a month is ~30 cheap calls.
  List<PrayerDay> scheduleFrom(DateTime from, int days) {
    final lat = _latitude;
    final lng = _longitude;
    if (lat == null || lng == null) return const [];
    return [
      for (var d = 0; d < days; d++)
        PrayerTimesCalculator.forDate(
          date: DateTime(from.year, from.month, from.day + d),
          latitude: lat,
          longitude: lng,
          method: _method,
          madhab: _madhab,
        ),
    ];
  }

  Future<void> retry() => _resolveLocation(showLoading: true);

  Future<void> resumeAfterSettings() async {
    unawaited(_checkNotify().then((_) => _checkExact()));
    if (_status == PrayerTimesStatus.serviceDisabled ||
        _status == PrayerTimesStatus.permissionDeniedForever) {
      await _resolveLocation(showLoading: true);
    }
  }

  Future<void> openAppSettings() => _locationSource.openAppSettings();

  Future<void> openLocationSettings() => _locationSource.openLocationSettings();

  Future<void> _start() async {
    final prefs = await _prefs;
    if (_disposed) return;
    _load(prefs);
    if (_latitude != null && _longitude != null) {
      _becomeReady();
      notifyListeners();
      if (_autoLocation) {
        await _resolveLocation(showLoading: false);
      } else {
        await _syncNotifications();
      }
    } else {
      await _resolveLocation(showLoading: true);
    }
    await _checkNotify();
    await _checkExact();
  }

  /// Every saved setting, and the last location.
  void _load(SharedPreferences prefs) {
    _methodChosen = prefs.containsKey(_kMethod);
    _method = _byName(
      CalculationMethod.values,
      prefs.getString(_kMethod),
      CalculationMethod.muslimWorldLeague,
    );
    _madhab = _byName(
      AsrMadhab.values,
      prefs.getString(_kMadhab),
      AsrMadhab.standard,
    );
    _notify = prefs.getBool(_kNotify) ?? true;
    _notifyWasOn = _notify;
    _autoLocation = prefs.getBool(_kAutoLocation) ?? true;
    _exactAsked = prefs.getBool(_kExactAsked) ?? false;
    _voice = _byName(AdhanVoice.regular, prefs.getString(_kVoice), _voice);
    // Before per-prayer settings one choice covered all five; it seeds any
    // prayer not saved on its own yet.
    final legacy = PrayerAlertSetting.fromLegacy(
      _byName(PrayerAlert.values, prefs.getString(_kAlert), PrayerAlert.adhan),
    );
    _alerts = {
      for (final p in _defaultAlerts.keys)
        p: PrayerAlertSetting.decode(prefs.getString(_kAlertFor(p))) ?? legacy,
    };
    final lat = prefs.getDouble(_kLatitude);
    final lng = prefs.getDouble(_kLongitude);
    if (lat != null && lng != null) {
      _latitude = lat;
      _longitude = lng;
    }
  }

  Future<void> _resolveLocation({required bool showLoading}) async {
    if (_disposed) return;
    final hasTable = _today != null;
    if (showLoading || !hasTable) {
      _status = PrayerTimesStatus.loading;
      notifyListeners();
    }

    final result = await _locationSource.currentLocation();
    if (_disposed) return;
    switch (result) {
      case QiblaLocationSuccess(:final latitude, :final longitude):
        _latitude = latitude;
        _longitude = longitude;
        _becomeReady();
        final prefs = await _prefs;
        await prefs.setDouble(_kLatitude, latitude);
        await prefs.setDouble(_kLongitude, longitude);
        await _syncNotifications();
      case QiblaLocationFailure(:final reason):
        // With a table already up (cached or earlier fix) a failed refresh
        // keeps it rather than swapping it for an error screen.
        _status = hasTable ? PrayerTimesStatus.ready : _statusFor(reason);
    }
    if (_disposed) return;
    notifyListeners();
  }

  void _becomeReady() {
    _recompute();
    _status = PrayerTimesStatus.ready;
    _ticker ??= Timer.periodic(const Duration(seconds: 20), (_) {
      if (!_disposed) notifyListeners();
    });
  }

  void _recompute() {
    final lat = _latitude;
    final lng = _longitude;
    if (lat == null || lng == null) return;
    final date = now;
    PrayerDay compute(DateTime d) => PrayerTimesCalculator.forDate(
      date: d,
      latitude: lat,
      longitude: lng,
      method: _method,
      madhab: _madhab,
    );
    _today = compute(date);
    _tomorrow = compute(DateTime(date.year, date.month, date.day + 1));
  }

  void _rollDayIfNeeded() {
    final day = _today;
    if (day == null) return;
    final current = now;
    if (day.date.year != current.year ||
        day.date.month != current.month ||
        day.date.day != current.day) {
      _recompute();
    }
  }

  static T _byName<T extends Enum>(List<T> values, String? name, T fallback) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return fallback;
  }

  PrayerTimesStatus _statusFor(QiblaLocationFailureReason reason) =>
      switch (reason) {
        QiblaLocationFailureReason.serviceDisabled =>
          PrayerTimesStatus.serviceDisabled,
        QiblaLocationFailureReason.permissionDenied =>
          PrayerTimesStatus.permissionDenied,
        QiblaLocationFailureReason.permissionDeniedForever =>
          PrayerTimesStatus.permissionDeniedForever,
        QiblaLocationFailureReason.positionUnavailable =>
          PrayerTimesStatus.positionUnavailable,
      };

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    super.dispose();
  }
}
