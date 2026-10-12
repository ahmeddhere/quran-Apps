import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/compass_heading_source.dart';
import '../domain/qibla_calculator.dart';
import '../domain/qibla_location_result.dart';
import '../domain/qibla_location_source.dart';

/// What the Qibla screen is currently showing — one state machine covering
/// the location half of the feature. The compass half is orthogonal (a
/// device can have a working GPS and no magnetometer, or vice versa), so it
/// is tracked separately via [QiblaProvider.compassSupported] rather than
/// folded into this enum.
enum QiblaStatus {
  /// Resolving the location service, permission and first fix.
  loading,

  /// The device's location service (GPS) is switched off.
  serviceDisabled,

  /// Permission was denied but [QiblaProvider.retry] can ask again.
  permissionDenied,

  /// Permission was denied for good — only Settings can fix this.
  permissionDeniedForever,

  /// The platform failed to produce a fix for some other reason.
  positionUnavailable,

  /// A fix was obtained. [QiblaProvider.qiblaBearing] and
  /// [QiblaProvider.distanceKm] are valid from here on.
  ready,
}

/// Drives the Qibla compass: resolves the device's location once, derives
/// the bearing and distance to the Kaaba from it, and — while a magnetometer
/// is available — streams a smoothed live heading so the screen can show how
/// far the device is from facing the Kaaba right now.
///
/// The two calculations behind this ([QiblaCalculator.bearingToKaaba] and
/// [QiblaCalculator.distanceToKaabaKm]) are pure, offline, great-circle math
/// — no server round-trip, matching every other offline-first tool in this
/// app.
class QiblaProvider extends ChangeNotifier {
  /// How much a new compass reading pulls the displayed heading toward it,
  /// as a fraction of the shortest angular distance between them each
  /// update. Low enough to absorb magnetometer jitter into a steady sweep
  /// rather than a flickering needle, high enough that turning the phone
  /// still feels immediate.
  static const double _smoothingFactor = 0.25;

  /// Above this many degrees of reported sensor deviation, calibration
  /// guidance is shown.
  static const double _calibrationThresholdDegrees = 15;

  /// How close the live heading has to be to [qiblaBearing] to count as
  /// "facing the Kaaba".
  static const double alignmentToleranceDegrees = 3;

  final QiblaLocationSource _locationSource;
  final CompassHeadingSource _compassSource;

  QiblaStatus _status = QiblaStatus.loading;
  double? _latitude;
  double? _longitude;
  double _qiblaBearing = 0;
  double _distanceKm = 0;
  double? _heading;
  double? _headingAccuracy;
  StreamSubscription<CompassReading>? _compassSubscription;

  QiblaProvider({
    required QiblaLocationSource locationSource,
    required CompassHeadingSource compassSource,
  }) : _locationSource = locationSource,
       _compassSource = compassSource {
    unawaited(_resolveLocation());
  }

  QiblaStatus get status => _status;

  /// True once this device has reported a magnetometer at all — false means
  /// the dial can never move, so the screen shows a static direction instead
  /// of a needle stuck at zero.
  bool get compassSupported => _compassSource.isSupported;

  /// Degrees clockwise from true north to the Kaaba from the device's last
  /// known position. Only meaningful once [status] is [QiblaStatus.ready].
  double get qiblaBearing => _qiblaBearing;

  /// Great-circle distance to the Kaaba, in kilometres. Only meaningful once
  /// [status] is [QiblaStatus.ready].
  double get distanceKm => _distanceKm;

  /// The device's own last GPS fix — what the bearing and distance above
  /// were computed from. Null until [status] is [QiblaStatus.ready].
  double? get latitude => _latitude;
  double? get longitude => _longitude;

  /// The device's current heading, smoothed — null until the first compass
  /// reading arrives (or forever, on a device with no magnetometer).
  double? get heading => _heading;

  double? get headingAccuracy => _headingAccuracy;

  bool get needsCalibration =>
      _headingAccuracy != null &&
      _headingAccuracy!.abs() > _calibrationThresholdDegrees;

  /// Whether the device is currently pointed at the Kaaba, within
  /// [alignmentToleranceDegrees].
  bool get isAligned {
    final heading = _heading;
    if (status != QiblaStatus.ready || heading == null) return false;
    return QiblaCalculator.shortestAngleDelta(heading, _qiblaBearing).abs() <=
        alignmentToleranceDegrees;
  }

  /// Re-runs the whole location flow — what the status screens' "Try again"
  /// button calls after the reader grants permission or turns location on.
  Future<void> retry() => _resolveLocation();

  /// Called when the app comes back to the front. If the reader was sent to
  /// Settings to turn location on (or grant permission), carries straight on
  /// to finding the position rather than leaving the recovery screen up.
  Future<void> resumeAfterSettings() async {
    if (_status == QiblaStatus.serviceDisabled ||
        _status == QiblaStatus.permissionDeniedForever) {
      await _resolveLocation();
    }
  }

  Future<void> openAppSettings() => _locationSource.openAppSettings();

  Future<void> openLocationSettings() => _locationSource.openLocationSettings();

  Future<void> _resolveLocation() async {
    await _compassSubscription?.cancel();
    _compassSubscription = null;
    _status = QiblaStatus.loading;
    notifyListeners();

    final result = await _locationSource.currentLocation();
    switch (result) {
      case QiblaLocationSuccess(:final latitude, :final longitude):
        _latitude = latitude;
        _longitude = longitude;
        _qiblaBearing = QiblaCalculator.bearingToKaaba(
          latitude: latitude,
          longitude: longitude,
        );
        _distanceKm = QiblaCalculator.distanceToKaabaKm(
          latitude: latitude,
          longitude: longitude,
        );
        _status = QiblaStatus.ready;
        _startCompass();
      case QiblaLocationFailure(:final reason):
        _status = _statusFor(reason);
    }
    notifyListeners();
  }

  void _startCompass() {
    if (!compassSupported) return;
    _compassSubscription = _compassSource.readings.listen(_onReading);
  }

  void _onReading(CompassReading reading) {
    _headingAccuracy = reading.accuracy;
    final rawHeading = reading.heading;
    if (rawHeading != null) {
      final previous = _heading;
      _heading = previous == null
          ? rawHeading
          : _smoothed(previous, rawHeading);
    }
    notifyListeners();
  }

  double _smoothed(double previous, double next) {
    final delta = QiblaCalculator.shortestAngleDelta(previous, next);
    return (previous + delta * _smoothingFactor + 360) % 360;
  }

  QiblaStatus _statusFor(QiblaLocationFailureReason reason) => switch (reason) {
    QiblaLocationFailureReason.serviceDisabled => QiblaStatus.serviceDisabled,
    QiblaLocationFailureReason.permissionDenied => QiblaStatus.permissionDenied,
    QiblaLocationFailureReason.permissionDeniedForever =>
      QiblaStatus.permissionDeniedForever,
    QiblaLocationFailureReason.positionUnavailable =>
      QiblaStatus.positionUnavailable,
  };

  @override
  void dispose() {
    _compassSubscription?.cancel();
    super.dispose();
  }
}
