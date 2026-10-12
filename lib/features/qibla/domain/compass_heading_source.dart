/// One reading from the device's magnetometer-derived compass.
class CompassReading {
  /// Degrees clockwise from true (or magnetic, platform-dependent) north
  /// that the top of the device currently points to, in `[0, 360)`. Null
  /// when the platform reports a reading it can't resolve to a heading yet
  /// (e.g. immediately after launch, before the sensor has settled).
  final double? heading;

  /// The sensor's own estimate of [heading]'s deviation error, in degrees —
  /// reliable on iOS, coarser (hardcoded buckets) on Android. Null when the
  /// platform doesn't report one. A larger value means less certain, which
  /// is what drives the "move in a figure-8 to calibrate" guidance.
  final double? accuracy;

  const CompassReading({required this.heading, required this.accuracy});
}

/// Streams live device heading for the Qibla compass. See
/// `FlutterCompassHeadingSource` for the real implementation, backed by
/// `package:flutter_compass`.
abstract class CompassHeadingSource {
  /// Whether this device exposes a compass at all. False on hardware with
  /// no magnetometer — [QiblaProvider] shows a dedicated "no compass" state
  /// rather than a dial stuck at zero.
  bool get isSupported;

  /// Live heading updates. Never emits again once the underlying sensor
  /// stream closes.
  Stream<CompassReading> get readings;
}
