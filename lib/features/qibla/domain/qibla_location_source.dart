import 'qibla_location_result.dart';

/// Resolves the device's current GPS position for the Qibla compass —
/// checking the location service and permission state along the way rather
/// than letting either fail as an opaque exception. See
/// `GeolocatorQiblaLocationSource` for the real implementation, backed by
/// `package:geolocator`.
abstract class QiblaLocationSource {
  /// Requests permission if needed and resolves one fix. Never throws —
  /// every failure mode is reported through [QiblaLocationFailure].
  Future<QiblaLocationResult> currentLocation();

  /// Opens the platform's app-settings screen, the only way out of
  /// [QiblaLocationFailureReason.permissionDeniedForever].
  Future<void> openAppSettings();

  /// Opens the platform's location-service settings, offered alongside
  /// [QiblaLocationFailureReason.serviceDisabled].
  Future<void> openLocationSettings();
}
