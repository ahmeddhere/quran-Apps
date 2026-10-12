// [QiblaProvider] — the Qibla compass's state machine, over fakes for both
// the location source and the compass source so every permission, service
// and sensor-support outcome is reachable without real hardware.

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/qibla/domain/qibla_calculator.dart';
import 'package:quran_app/features/qibla/domain/qibla_location_result.dart';
import 'package:quran_app/features/qibla/presentation/qibla_provider.dart';

import 'support/fake_compass_heading_source.dart';
import 'support/fake_qibla_location_source.dart';

void main() {
  group('location outcomes', () {
    test('resolves bearing and distance once a fix succeeds', () async {
      final location = FakeQiblaLocationSource(
        const QiblaLocationSuccess(latitude: 2.0469, longitude: 45.3182),
      );
      final provider = QiblaProvider(
        locationSource: location,
        compassSource: FakeCompassHeadingSource(),
      );

      await pumpEventQueue();

      expect(provider.status, QiblaStatus.ready);
      expect(
        provider.qiblaBearing,
        closeTo(
          QiblaCalculator.bearingToKaaba(latitude: 2.0469, longitude: 45.3182),
          0.001,
        ),
      );
      expect(provider.distanceKm, greaterThan(0));
      expect(provider.latitude, closeTo(2.0469, 0.0001));
      expect(provider.longitude, closeTo(45.3182, 0.0001));
    });

    test('reports a disabled location service', () async {
      final location = FakeQiblaLocationSource(
        const QiblaLocationFailure(QiblaLocationFailureReason.serviceDisabled),
      );
      final provider = QiblaProvider(
        locationSource: location,
        compassSource: FakeCompassHeadingSource(),
      );

      await pumpEventQueue();

      expect(provider.status, QiblaStatus.serviceDisabled);
      expect(provider.latitude, isNull);
      expect(provider.longitude, isNull);
    });

    test('reports permission denied, retryable', () async {
      final location = FakeQiblaLocationSource(
        const QiblaLocationFailure(QiblaLocationFailureReason.permissionDenied),
      );
      final provider = QiblaProvider(
        locationSource: location,
        compassSource: FakeCompassHeadingSource(),
      );

      await pumpEventQueue();
      expect(provider.status, QiblaStatus.permissionDenied);

      location.nextResult = const QiblaLocationSuccess(
        latitude: 2.0469,
        longitude: 45.3182,
      );
      await provider.retry();

      expect(provider.status, QiblaStatus.ready);
      expect(location.currentLocationCalls, 2);
    });

    test(
      'reports permission denied forever, distinct from a plain denial',
      () async {
        final location = FakeQiblaLocationSource(
          const QiblaLocationFailure(
            QiblaLocationFailureReason.permissionDeniedForever,
          ),
        );
        final provider = QiblaProvider(
          locationSource: location,
          compassSource: FakeCompassHeadingSource(),
        );

        await pumpEventQueue();

        expect(provider.status, QiblaStatus.permissionDeniedForever);

        await provider.openAppSettings();
        expect(location.openAppSettingsCalls, 1);
      },
    );

    test('reports a position that could not be resolved', () async {
      final location = FakeQiblaLocationSource(
        const QiblaLocationFailure(
          QiblaLocationFailureReason.positionUnavailable,
        ),
      );
      final provider = QiblaProvider(
        locationSource: location,
        compassSource: FakeCompassHeadingSource(),
      );

      await pumpEventQueue();

      expect(provider.status, QiblaStatus.positionUnavailable);
    });
  });

  group('compass readings', () {
    test('smooths heading updates without exposing the raw jump', () async {
      final compass = FakeCompassHeadingSource();
      final provider = QiblaProvider(
        locationSource: FakeQiblaLocationSource(
          const QiblaLocationSuccess(latitude: 2.0469, longitude: 45.3182),
        ),
        compassSource: compass,
      );

      await pumpEventQueue();
      expect(provider.status, QiblaStatus.ready);

      compass.emit(10);
      await pumpEventQueue();
      expect(provider.heading, 10);

      // A big single jump should be damped toward the new reading rather
      // than snapping straight to it.
      compass.emit(100);
      await pumpEventQueue();
      expect(provider.heading, isNotNull);
      expect(provider.heading!, greaterThan(10));
      expect(provider.heading!, lessThan(100));
    });

    test('tracks calibration accuracy from readings', () async {
      final compass = FakeCompassHeadingSource();
      final provider = QiblaProvider(
        locationSource: FakeQiblaLocationSource(
          const QiblaLocationSuccess(latitude: 2.0469, longitude: 45.3182),
        ),
        compassSource: compass,
      );

      await pumpEventQueue();

      compass.emit(50, accuracy: 30);
      await pumpEventQueue();
      expect(provider.needsCalibration, isTrue);

      compass.emit(51, accuracy: 2);
      await pumpEventQueue();
      expect(provider.needsCalibration, isFalse);
    });

    test(
      'isAligned only once heading is within tolerance of the bearing',
      () async {
        final compass = FakeCompassHeadingSource();
        final provider = QiblaProvider(
          locationSource: FakeQiblaLocationSource(
            const QiblaLocationSuccess(latitude: 2.0469, longitude: 45.3182),
          ),
          compassSource: compass,
        );

        await pumpEventQueue();
        final bearing = provider.qiblaBearing;

        compass.emit((bearing + 90) % 360);
        await pumpEventQueue();
        expect(provider.isAligned, isFalse);

        // Repeated readings at the bearing itself converge the smoothed
        // heading to within tolerance, rather than a single reading snapping
        // straight to it (see the damping test above).
        for (var i = 0; i < 30; i++) {
          compass.emit(bearing);
          await pumpEventQueue();
        }
        expect(provider.isAligned, isTrue);
      },
    );

    test('a device with no magnetometer never reports a heading', () async {
      final compass = FakeCompassHeadingSource(isSupported: false);
      final provider = QiblaProvider(
        locationSource: FakeQiblaLocationSource(
          const QiblaLocationSuccess(latitude: 2.0469, longitude: 45.3182),
        ),
        compassSource: compass,
      );

      await pumpEventQueue();

      expect(provider.status, QiblaStatus.ready);
      expect(provider.compassSupported, isFalse);
      expect(provider.heading, isNull);

      // Even if something tried to emit, an unsupported source's stream is
      // never listened to.
      compass.emit(42);
      await pumpEventQueue();
      expect(provider.heading, isNull);
    });
  });
}
