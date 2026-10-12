import 'dart:math';

/// The Kaaba's coordinates and the great-circle math that turns a user's
/// position into a direction and distance to it. Pure and platform-free —
/// no GPS or sensor plugin involved — so it is exercised directly in tests
/// without faking location or compass hardware.
class QiblaCalculator {
  const QiblaCalculator._();

  static const double kaabaLatitude = 21.4225;
  static const double kaabaLongitude = 39.8262;

  static const double _earthRadiusKm = 6371.0088;

  /// The initial great-circle bearing from `(latitude, longitude)` to the
  /// Kaaba, in degrees clockwise from true north, normalised to `[0, 360)`.
  static double bearingToKaaba({
    required double latitude,
    required double longitude,
  }) {
    final phi1 = _toRadians(latitude);
    final phi2 = _toRadians(kaabaLatitude);
    final deltaLambda = _toRadians(kaabaLongitude - longitude);

    final y = sin(deltaLambda) * cos(phi2);
    final x = cos(phi1) * sin(phi2) - sin(phi1) * cos(phi2) * cos(deltaLambda);
    final theta = atan2(y, x);

    return (_toDegrees(theta) + 360) % 360;
  }

  /// The great-circle distance from `(latitude, longitude)` to the Kaaba, in
  /// kilometres, via the haversine formula.
  static double distanceToKaabaKm({
    required double latitude,
    required double longitude,
  }) => distanceBetweenKm(latitude, longitude, kaabaLatitude, kaabaLongitude);

  /// The great-circle distance between any two points, in kilometres, via
  /// the haversine formula — what [distanceToKaabaKm] itself is built on,
  /// and what [WorldCities.nearest] uses to find the closest bundled city
  /// to a GPS fix.
  static double distanceBetweenKm(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    final phi1 = _toRadians(lat1);
    final phi2 = _toRadians(lat2);
    final deltaPhi = _toRadians(lat2 - lat1);
    final deltaLambda = _toRadians(lng2 - lng1);

    final a =
        sin(deltaPhi / 2) * sin(deltaPhi / 2) +
        cos(phi1) * cos(phi2) * sin(deltaLambda / 2) * sin(deltaLambda / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return _earthRadiusKm * c;
  }

  /// The signed shortest angular distance from [from] to [to], both in
  /// degrees on a 0-360 circle — in `(-180, 180]`. Positive means [to] is
  /// clockwise of [from]. Used to smooth a live compass heading without a
  /// jump when it crosses the 0/360 seam, and to find how far a device is
  /// from facing the Kaaba.
  static double shortestAngleDelta(double from, double to) {
    final diff = (to - from) % 360;
    if (diff > 180) return diff - 360;
    if (diff < -180) return diff + 360;
    return diff;
  }

  static double _toRadians(double degrees) => degrees * pi / 180;
  static double _toDegrees(double radians) => radians * 180 / pi;
}
