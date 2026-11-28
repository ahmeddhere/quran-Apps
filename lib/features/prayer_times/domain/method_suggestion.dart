import '../../qibla/domain/world_cities.dart';
import 'prayer_times_calculator.dart';

/// The method most local timetables use, from the country of the nearest
/// bundled city — a starting point for first-time setup, never applied
/// without the reader confirming it.
class MethodSuggestion {
  const MethodSuggestion._();

  /// Past this, the "nearest city" is too far to say anything about the
  /// reader's country.
  static const double _maxDistanceKm = 600;

  static const Map<String, CalculationMethod> _byCountry = {
    'Saudi Arabia': CalculationMethod.ummAlQura,
    'Yemen': CalculationMethod.ummAlQura,
    'United Arab Emirates': CalculationMethod.gulf,
    'Oman': CalculationMethod.gulf,
    'Bahrain': CalculationMethod.gulf,
    'Kuwait': CalculationMethod.kuwait,
    'Qatar': CalculationMethod.qatar,
    'Egypt': CalculationMethod.egyptian,
    'Sudan': CalculationMethod.egyptian,
    'South Sudan': CalculationMethod.egyptian,
    'Libya': CalculationMethod.egyptian,
    'Syria': CalculationMethod.egyptian,
    'Lebanon': CalculationMethod.egyptian,
    'Jordan': CalculationMethod.egyptian,
    'Palestine': CalculationMethod.egyptian,
    'Iraq': CalculationMethod.egyptian,
    'Somalia': CalculationMethod.egyptian,
    'Djibouti': CalculationMethod.egyptian,
    'Eritrea': CalculationMethod.egyptian,
    'Ethiopia': CalculationMethod.egyptian,
    'Kenya': CalculationMethod.egyptian,
    'Tanzania': CalculationMethod.egyptian,
    'Uganda': CalculationMethod.egyptian,
    'Rwanda': CalculationMethod.egyptian,
    'Mozambique': CalculationMethod.egyptian,
    'Madagascar': CalculationMethod.egyptian,
    'Zambia': CalculationMethod.egyptian,
    'Zimbabwe': CalculationMethod.egyptian,
    'DR Congo': CalculationMethod.egyptian,
    'Angola': CalculationMethod.egyptian,
    'South Africa': CalculationMethod.egyptian,
    'Nigeria': CalculationMethod.egyptian,
    'Niger': CalculationMethod.egyptian,
    'Chad': CalculationMethod.egyptian,
    'Cameroon': CalculationMethod.egyptian,
    'Ghana': CalculationMethod.egyptian,
    'Mali': CalculationMethod.egyptian,
    'Senegal': CalculationMethod.egyptian,
    'Burkina Faso': CalculationMethod.egyptian,
    "Côte d'Ivoire": CalculationMethod.egyptian,
    'Mauritania': CalculationMethod.egyptian,
    'Pakistan': CalculationMethod.karachi,
    'India': CalculationMethod.karachi,
    'Bangladesh': CalculationMethod.karachi,
    'Afghanistan': CalculationMethod.karachi,
    'Nepal': CalculationMethod.karachi,
    'Sri Lanka': CalculationMethod.karachi,
    'Maldives': CalculationMethod.karachi,
    'United States': CalculationMethod.northAmerica,
    'Canada': CalculationMethod.northAmerica,
    'Mexico': CalculationMethod.northAmerica,
    'Singapore': CalculationMethod.singapore,
    'Malaysia': CalculationMethod.singapore,
    'Indonesia': CalculationMethod.singapore,
    'Turkey': CalculationMethod.turkey,
    'Bosnia and Herzegovina': CalculationMethod.turkey,
    'Albania': CalculationMethod.turkey,
  };

  static CalculationMethod forLocation(double latitude, double longitude) {
    final (city, distanceKm) = WorldCities.nearest(latitude, longitude);
    if (distanceKm > _maxDistanceKm) {
      return CalculationMethod.muslimWorldLeague;
    }
    return _byCountry[city.country] ?? CalculationMethod.muslimWorldLeague;
  }
}
