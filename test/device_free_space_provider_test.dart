// DeviceFreeSpaceProvider's one safety-critical behaviour: it must never
// throw. `disk_capacity` has no Windows/macOS/Linux/web implementation,
// and `flutter test` binds no platform channel handler for any platform, so
// every call here hits exactly the MissingPluginException path a real
// desktop or web build would also hit — proving the "unknown, so don't
// block the download" fallback actually engages rather than crashing the
// storage check.

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/data/device_free_space_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('reports free space as effectively unlimited when the platform has no '
      'disk_capacity implementation, rather than throwing', () async {
    final provider = DeviceFreeSpaceProvider();

    final bytes = await provider.freeBytesAt('.');

    expect(bytes, greaterThan(1 << 60));
  });
}
