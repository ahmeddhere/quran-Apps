// [QiblaCalculator] — the bearing-to-Kaaba and distance-to-Kaaba math behind
// the Qibla compass. Pure Dart, no location or sensor plugin involved.

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/qibla/domain/qibla_calculator.dart';

void main() {
  group('bearingToKaaba', () {
    test('is 0 for a point due south of the Kaaba', () {
      // Same longitude as the Kaaba, well south of it — the great-circle
      // bearing to it is due north.
      final bearing = QiblaCalculator.bearingToKaaba(
        latitude: 0,
        longitude: QiblaCalculator.kaabaLongitude,
      );
      expect(bearing, closeTo(0, 0.01));
    });

    test('is roughly north from Mogadishu', () {
      // Mogadishu (2.0469°N, 45.3182°E) — cross-checked against an
      // independent great-circle calculation (not this implementation).
      final bearing = QiblaCalculator.bearingToKaaba(
        latitude: 2.0469,
        longitude: 45.3182,
      );
      expect(bearing, closeTo(344.97, 0.5));
    });

    test('is roughly north-west from Jakarta', () {
      // Jakarta (-6.2088°S, 106.8456°E) — cross-checked against an
      // independent great-circle calculation.
      final bearing = QiblaCalculator.bearingToKaaba(
        latitude: -6.2088,
        longitude: 106.8456,
      );
      expect(bearing, closeTo(295.15, 0.5));
    });

    test('is roughly south-east from London', () {
      // London (51.5074°N, -0.1278°W) — cross-checked against an
      // independent great-circle calculation.
      final bearing = QiblaCalculator.bearingToKaaba(
        latitude: 51.5074,
        longitude: -0.1278,
      );
      expect(bearing, closeTo(118.99, 0.5));
    });

    test('normalises into [0, 360)', () {
      final bearing = QiblaCalculator.bearingToKaaba(
        latitude: 51.5074,
        longitude: -0.1278,
      );
      expect(bearing, greaterThanOrEqualTo(0));
      expect(bearing, lessThan(360));
    });

    test('is undefined-but-finite exactly at the Kaaba', () {
      // atan2(0, 0) is a defined edge case (0 in Dart) rather than NaN — a
      // reader physically standing at the Kaaba shouldn't crash the screen.
      final bearing = QiblaCalculator.bearingToKaaba(
        latitude: QiblaCalculator.kaabaLatitude,
        longitude: QiblaCalculator.kaabaLongitude,
      );
      expect(bearing.isNaN, isFalse);
    });
  });

  group('distanceToKaabaKm', () {
    test('is zero at the Kaaba itself', () {
      final distance = QiblaCalculator.distanceToKaabaKm(
        latitude: QiblaCalculator.kaabaLatitude,
        longitude: QiblaCalculator.kaabaLongitude,
      );
      expect(distance, closeTo(0, 0.001));
    });

    test('matches an independent great-circle distance from Mogadishu', () {
      final distance = QiblaCalculator.distanceToKaabaKm(
        latitude: 2.0469,
        longitude: 45.3182,
      );
      expect(distance, closeTo(2235, 5));
    });

    test('matches an independent great-circle distance from London', () {
      final distance = QiblaCalculator.distanceToKaabaKm(
        latitude: 51.5074,
        longitude: -0.1278,
      );
      expect(distance, closeTo(4794, 5));
    });

    test('is always non-negative', () {
      final distance = QiblaCalculator.distanceToKaabaKm(
        latitude: -33.8688,
        longitude: 151.2093,
      );
      expect(distance, greaterThan(0));
    });
  });

  group('shortestAngleDelta', () {
    test('is the plain difference well away from the seam', () {
      expect(QiblaCalculator.shortestAngleDelta(10, 40), closeTo(30, 0.001));
      expect(QiblaCalculator.shortestAngleDelta(40, 10), closeTo(-30, 0.001));
    });

    test('takes the short way across the 0/360 seam', () {
      // 350 -> 10 is 20 degrees forward, not 340 degrees backward.
      expect(QiblaCalculator.shortestAngleDelta(350, 10), closeTo(20, 0.001));
      expect(QiblaCalculator.shortestAngleDelta(10, 350), closeTo(-20, 0.001));
    });

    test('is zero for equal headings', () {
      expect(QiblaCalculator.shortestAngleDelta(123, 123), closeTo(0, 0.001));
    });

    test('resolves an exact half-turn to +180', () {
      expect(QiblaCalculator.shortestAngleDelta(0, 180), closeTo(180, 0.001));
    });
  });
}
