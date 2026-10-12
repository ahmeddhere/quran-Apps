import 'package:geolocator/geolocator.dart';

import '../domain/qibla_location_result.dart';
import '../domain/qibla_location_source.dart';

/// Real [QiblaLocationSource], backed by `package:geolocator` — the only
/// place in the Qibla feature that talks to the location plugin.
class GeolocatorQiblaLocationSource implements QiblaLocationSource {
  const GeolocatorQiblaLocationSource();

  @override
  Future<QiblaLocationResult> currentLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const QiblaLocationFailure(
        QiblaLocationFailureReason.serviceDisabled,
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      return const QiblaLocationFailure(
        QiblaLocationFailureReason.permissionDenied,
      );
    }
    if (permission == LocationPermission.deniedForever) {
      return const QiblaLocationFailure(
        QiblaLocationFailureReason.permissionDeniedForever,
      );
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return QiblaLocationSuccess(
        latitude: position.latitude,
        longitude: position.longitude,
      );
    } catch (_) {
      return const QiblaLocationFailure(
        QiblaLocationFailureReason.positionUnavailable,
      );
    }
  }

  @override
  Future<void> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();
}
