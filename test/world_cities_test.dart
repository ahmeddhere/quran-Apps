// [WorldCities.nearest] — the offline city-name lookup behind the Qibla
// screen's "Your location: near X" label. Pure Dart, no location plugin.

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/qibla/domain/world_cities.dart';

void main() {
  test('matches a point right on a bundled city to that city', () {
    final (city, distanceKm) = WorldCities.nearest(2.0469, 45.3182);
    expect(city.name, 'Mogadishu');
    expect(distanceKm, lessThan(1));
  });

  test('matches a point near, but not exactly on, a bundled city', () {
    // A few km north of central Nairobi.
    final (city, distanceKm) = WorldCities.nearest(-1.20, 36.82);
    expect(city.name, 'Nairobi');
    expect(distanceKm, lessThan(20));
  });

  test('picks the closer of two nearby bundled cities', () {
    // Roughly between Jeddah and Makkah, but nearer Jeddah.
    final (city, _) = WorldCities.nearest(21.47, 39.35);
    expect(city.name, 'Jeddah');
  });

  test('a point far from every bundled city still returns one, with a '
      'large distance', () {
    // The open Pacific — nowhere near a bundled city.
    final (_, distanceKm) = WorldCities.nearest(-10, -140);
    expect(distanceKm, greaterThan(1000));
  });

  test('every bundled city has a plausible latitude and longitude', () {
    for (final city in WorldCities.all) {
      expect(
        city.latitude,
        inInclusiveRange(-90, 90),
        reason: '${city.name} has an invalid latitude',
      );
      expect(
        city.longitude,
        inInclusiveRange(-180, 180),
        reason: '${city.name} has an invalid longitude',
      );
      expect(city.name, isNotEmpty);
      expect(city.country, isNotEmpty);
    }
  });
}
