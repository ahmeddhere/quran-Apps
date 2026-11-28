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
  static const _kAlert = 'prayer_times.alert';

  /// One key per prayer: 'prayer_times.alert.fajr' and so on.
  static String _kAlertFor(Prayer p) => '$_kAlert.${p.name}';

  /// How many days ahead notifications are written on each sync.
  static const int _notifyDays = 3;

  final QiblaLocationSource _locationSource;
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
  bool _notify = false;
  bool _autoLocation = true;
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

  PrayerTimesStatus get status => _status;
  double? get latitude => _latitude;
  double? get longitude => _longitude;
  CalculationMethod get method => _method;
  AsrMadhab get madhab => _madhab;

  /// A notification when each prayer's time begins. Off until turned on.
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
    _notify = prefs.getBool(_kNotify) ?? false;
    _notifyWasOn = _notify;
    _autoLocation = prefs.getBool(_kAutoLocation) ?? true;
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
