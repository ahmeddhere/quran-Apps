import 'dart:math' as math;

/// The five daily prayers plus sunrise — the end of Fajr's time, shown in
/// the table but never counted as a prayer of its own.
enum Prayer { fajr, sunrise, dhuhr, asr, maghrib, isha }

extension PrayerKind on Prayer {
  /// False only for [Prayer.sunrise].
  bool get isPrayer => this != Prayer.sunrise;
}

/// How Asr's start is reckoned: the shadow at one object-length (Shafi'i,
/// Maliki, Hanbali — the default) or two (Hanafi).
enum AsrMadhab {
  standard(1),
  hanafi(2);

  final int shadowFactor;
  const AsrMadhab(this.shadowFactor);
}

/// A recognised authority's Fajr and Isha rules. Isha is either a sun angle
/// below the horizon or, for [ummAlQura], [gulf] and [qatar], a fixed number
/// of minutes after Maghrib.
enum CalculationMethod {
  muslimWorldLeague(fajrAngle: 18, ishaAngle: 17),
  egyptian(fajrAngle: 19.5, ishaAngle: 17.5),
  ummAlQura(fajrAngle: 18.5, ishaMinutes: 90),
  karachi(fajrAngle: 18, ishaAngle: 18),
  northAmerica(fajrAngle: 15, ishaAngle: 15),
  gulf(fajrAngle: 19.5, ishaMinutes: 90),
  kuwait(fajrAngle: 18, ishaAngle: 17.5),
  qatar(fajrAngle: 18, ishaMinutes: 90),
  singapore(fajrAngle: 20, ishaAngle: 18),
  turkey(fajrAngle: 18, ishaAngle: 17);

  final double fajrAngle;
  final double? ishaAngle;
  final int? ishaMinutes;

  const CalculationMethod({
    required this.fajrAngle,
    this.ishaAngle,
    this.ishaMinutes,
  });
}

/// One day's times, as local [DateTime]s (the device's own time zone).
class PrayerDay {
  final DateTime date;
  final Map<Prayer, DateTime> times;

  const PrayerDay({required this.date, required this.times});

  DateTime operator [](Prayer prayer) => times[prayer]!;
}

/// Offline prayer-time astronomy — the standard sun-position method used by
/// most published timetables (see praytimes.org), with the "angle-based"
/// rule for high latitudes where Fajr or Isha would otherwise not exist.
///
/// Pure and synchronous, like the Qibla maths beside it: no server, nothing
/// that can fail for want of a network.
class PrayerTimesCalculator {
  const PrayerTimesCalculator._();

  /// The sun's apparent radius plus refraction, below which sunrise and
  /// sunset are counted.
  static const double _horizonAngle = 0.833;

  static PrayerDay forDate({
    required DateTime date,
    required double latitude,
    required double longitude,
    CalculationMethod method = CalculationMethod.muslimWorldLeague,
    AsrMadhab madhab = AsrMadhab.standard,
  }) {
    final day = DateTime(date.year, date.month, date.day);
    final jDate =
        _julianDay(day.year, day.month, day.day) - longitude / (15 * 24);

    // Two passes: guess each time, then recompute the sun's position at that
    // guess — enough to settle within a few seconds.
    var hours = <Prayer, double>{
      Prayer.fajr: 5,
      Prayer.sunrise: 6,
      Prayer.dhuhr: 12,
      Prayer.asr: 13,
      Prayer.maghrib: 18,
      Prayer.isha: 18,
    };
    for (var i = 0; i < 2; i++) {
      hours = _computeHours(hours, jDate, latitude, method, madhab);
    }

    hours = _adjustHighLatitudes(hours, method);

    // Hours so far are local solar time; shift by longitude to get UTC, then
    // into the device's own zone (DST included) via toLocal.
    final utcMidnight = DateTime.utc(day.year, day.month, day.day);
    final times = <Prayer, DateTime>{};
    for (final entry in hours.entries) {
      final utcHours = entry.value - longitude / 15;
      final minutes = (utcHours * 60).round();
      times[entry.key] = utcMidnight.add(Duration(minutes: minutes)).toLocal();
    }
    return PrayerDay(date: day, times: times);
  }

  static Map<Prayer, double> _computeHours(
    Map<Prayer, double> guess,
    double jDate,
    double lat,
    CalculationMethod method,
    AsrMadhab madhab,
  ) {
    double at(Prayer p) {
      final h = guess[p]!;
      return jDate + (h.isNaN ? 0.5 : h / 24);
    }

    final fajr = _sunAngleTime(
      method.fajrAngle,
      at(Prayer.fajr),
      lat,
      ccw: true,
    );
    final sunrise = _sunAngleTime(
      _horizonAngle,
      at(Prayer.sunrise),
      lat,
      ccw: true,
    );
    final dhuhr = _midDay(at(Prayer.dhuhr));
    final asr = _asrTime(madhab.shadowFactor, at(Prayer.asr), lat);
    final maghrib = _sunAngleTime(_horizonAngle, at(Prayer.maghrib), lat);
    final isha = method.ishaMinutes != null
        ? maghrib + method.ishaMinutes! / 60
        : _sunAngleTime(method.ishaAngle!, at(Prayer.isha), lat);

    return {
      Prayer.fajr: fajr,
      Prayer.sunrise: sunrise,
      Prayer.dhuhr: dhuhr,
      Prayer.asr: asr,
      Prayer.maghrib: maghrib,
      Prayer.isha: isha,
    };
  }

  /// Where the sun never dips far enough (summer far from the equator),
  /// Fajr and Isha are capped at angle/60 of the night from sunrise and
  /// sunset.
  static Map<Prayer, double> _adjustHighLatitudes(
    Map<Prayer, double> hours,
    CalculationMethod method,
  ) {
    final result = Map<Prayer, double>.of(hours);
    final sunrise = hours[Prayer.sunrise]!;
    final sunset = hours[Prayer.maghrib]!;
    final noon = hours[Prayer.dhuhr]!;
    if (sunrise.isNaN || sunset.isNaN) {
      // Polar day or night: no sunrise at all. Fall back to fixed hours
      // around solar noon so the table still has something sane.
      result[Prayer.sunrise] = noon - 6;
      result[Prayer.maghrib] = noon + 6;
      result[Prayer.fajr] = noon - 7.5;
      result[Prayer.isha] = noon + 7.5;
      if (hours[Prayer.asr]!.isNaN) result[Prayer.asr] = noon + 3.5;
      return result;
    }
    final night = _fixHour(sunrise - sunset);

    final fajrPortion = method.fajrAngle / 60 * night;
    final fajr = hours[Prayer.fajr]!;
    if (fajr.isNaN || _fixHour(sunrise - fajr) > fajrPortion) {
      result[Prayer.fajr] = sunrise - fajrPortion;
    }

    final ishaAngle = method.ishaAngle;
    if (ishaAngle != null) {
      final ishaPortion = ishaAngle / 60 * night;
      final isha = hours[Prayer.isha]!;
      if (isha.isNaN || _fixHour(isha - sunset) > ishaPortion) {
        result[Prayer.isha] = sunset + ishaPortion;
      }
    }
    return result;
  }

  static double _midDay(double jd) {
    final eqt = _sunPosition(jd).equationOfTime;
    return _fixHour(12 - eqt);
  }

  static double _sunAngleTime(
    double angle,
    double jd,
    double lat, {
    bool ccw = false,
  }) {
    final decl = _sunPosition(jd).declination;
    final noon = _midDay(jd);
    final cosT =
        (-_sin(angle) - _sin(decl) * _sin(lat)) / (_cos(decl) * _cos(lat));
    if (cosT < -1 || cosT > 1) return double.nan;
    final t = _acos(cosT) / 15;
    return noon + (ccw ? -t : t);
  }

  static double _asrTime(int factor, double jd, double lat) {
    final decl = _sunPosition(jd).declination;
    final angle = -_acot(factor + _tan((lat - decl).abs()));
    return _sunAngleTime(angle, jd, lat);
  }

  static ({double declination, double equationOfTime}) _sunPosition(double jd) {
    final d = jd - 2451545.0;
    final g = _fixAngle(357.529 + 0.98560028 * d);
    final q = _fixAngle(280.459 + 0.98564736 * d);
    final l = _fixAngle(q + 1.915 * _sin(g) + 0.020 * _sin(2 * g));
    final e = 23.439 - 0.00000036 * d;
    final ra = _atan2(_cos(e) * _sin(l), _cos(l)) / 15;
    return (
      declination: _asin(_sin(e) * _sin(l)),
      equationOfTime: q / 15 - _fixHour(ra),
    );
  }

  static double _julianDay(int year, int month, int day) {
    var y = year;
    var m = month;
    if (m <= 2) {
      y -= 1;
      m += 12;
    }
    final a = (y / 100).floor();
    final b = 2 - a + (a / 4).floor();
    return (365.25 * (y + 4716)).floor() +
        (30.6001 * (m + 1)).floor() +
        day +
        b -
        1524.5;
  }

  static double _rad(double d) => d * math.pi / 180;
  static double _deg(double r) => r * 180 / math.pi;
  static double _sin(double d) => math.sin(_rad(d));
  static double _cos(double d) => math.cos(_rad(d));
  static double _tan(double d) => math.tan(_rad(d));
  static double _asin(double x) => _deg(math.asin(x));
  static double _acos(double x) => _deg(math.acos(x));
  static double _atan2(double y, double x) => _deg(math.atan2(y, x));
  static double _acot(double x) => _deg(math.atan(1 / x));
  static double _fixAngle(double a) => a - 360 * (a / 360).floor();
  static double _fixHour(double h) => h - 24 * (h / 24).floor();
}
