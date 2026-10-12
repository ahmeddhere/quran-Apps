import 'package:quran_app/features/qibla/domain/qibla_location_result.dart';
import 'package:quran_app/features/qibla/domain/qibla_location_source.dart';

/// Hands back whatever [nextResult] is set to, so a test can drive
/// [QiblaProvider] through every location/permission outcome without a real
/// GPS or platform channel.
class FakeQiblaLocationSource implements QiblaLocationSource {
  QiblaLocationResult nextResult;
  int currentLocationCalls = 0;
  int openAppSettingsCalls = 0;
  int openLocationSettingsCalls = 0;

  FakeQiblaLocationSource(this.nextResult);

  @override
  Future<QiblaLocationResult> currentLocation() async {
    currentLocationCalls++;
    return nextResult;
  }

  @override
  Future<void> openAppSettings() async {
    openAppSettingsCalls++;
  }

  @override
  Future<void> openLocationSettings() async {
    openLocationSettingsCalls++;
  }
}
