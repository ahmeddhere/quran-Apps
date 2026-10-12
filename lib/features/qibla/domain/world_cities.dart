import 'qibla_calculator.dart';
import 'world_city.dart';

/// A bundled list of major world cities, used to give a GPS fix a place
/// name — "near Mogadishu" reads at a glance; "2.05°N, 45.32°E" does not.
///
/// Offline and fixed at build time on purpose, the same as every other
/// Qibla calculation: no reverse-geocoding service, no network round trip,
/// nothing that could leave the reader's location waiting on a server that
/// might not answer. The trade-off is precision — a device far from any
/// bundled city gets the nearest one regardless of how far that actually
/// is, which is why [nearest] carries a distance the caller can judge for
/// itself rather than asserting a match always makes sense.
class WorldCities {
  const WorldCities._();

  /// The closest bundled city to `(latitude, longitude)`, and its distance
  /// in kilometres — a plain linear scan, which is plenty fast for a list
  /// this size run once per GPS fix rather than per frame.
  static (WorldCity city, double distanceKm) nearest(
    double latitude,
    double longitude,
  ) {
    var closest = all.first;
    var closestDistance = QiblaCalculator.distanceBetweenKm(
      latitude,
      longitude,
      closest.latitude,
      closest.longitude,
    );
    for (final city in all.skip(1)) {
      final distance = QiblaCalculator.distanceBetweenKm(
        latitude,
        longitude,
        city.latitude,
        city.longitude,
      );
      if (distance < closestDistance) {
        closest = city;
        closestDistance = distance;
      }
    }
    return (closest, closestDistance);
  }

  static const List<WorldCity> all = [
    // ---- Horn of Africa & East Africa ----
    WorldCity(
      name: 'Mogadishu',
      country: 'Somalia',
      latitude: 2.0469,
      longitude: 45.3182,
    ),
    WorldCity(
      name: 'Hargeisa',
      country: 'Somalia',
      latitude: 9.5600,
      longitude: 44.0650,
    ),
    WorldCity(
      name: 'Kismayo',
      country: 'Somalia',
      latitude: -0.3582,
      longitude: 42.5454,
    ),
    WorldCity(
      name: 'Bosaso',
      country: 'Somalia',
      latitude: 11.2842,
      longitude: 49.1816,
    ),
    WorldCity(
      name: 'Djibouti City',
      country: 'Djibouti',
      latitude: 11.5721,
      longitude: 43.1456,
    ),
    WorldCity(
      name: 'Addis Ababa',
      country: 'Ethiopia',
      latitude: 9.0250,
      longitude: 38.7469,
    ),
    WorldCity(
      name: 'Nairobi',
      country: 'Kenya',
      latitude: -1.2921,
      longitude: 36.8219,
    ),
    WorldCity(
      name: 'Mombasa',
      country: 'Kenya',
      latitude: -4.0435,
      longitude: 39.6682,
    ),
    WorldCity(
      name: 'Kampala',
      country: 'Uganda',
      latitude: 0.3476,
      longitude: 32.5825,
    ),
    WorldCity(
      name: 'Kigali',
      country: 'Rwanda',
      latitude: -1.9441,
      longitude: 30.0619,
    ),
    WorldCity(
      name: 'Dar es Salaam',
      country: 'Tanzania',
      latitude: -6.7924,
      longitude: 39.2083,
    ),
    WorldCity(
      name: 'Dodoma',
      country: 'Tanzania',
      latitude: -6.1630,
      longitude: 35.7516,
    ),
    WorldCity(
      name: 'Zanzibar City',
      country: 'Tanzania',
      latitude: -6.1659,
      longitude: 39.2026,
    ),
    WorldCity(
      name: 'Khartoum',
      country: 'Sudan',
      latitude: 15.5007,
      longitude: 32.5599,
    ),
    WorldCity(
      name: 'Juba',
      country: 'South Sudan',
      latitude: 4.8594,
      longitude: 31.5713,
    ),
    WorldCity(
      name: 'Asmara',
      country: 'Eritrea',
      latitude: 15.3229,
      longitude: 38.9251,
    ),

    // ---- North Africa ----
    WorldCity(
      name: 'Cairo',
      country: 'Egypt',
      latitude: 30.0444,
      longitude: 31.2357,
    ),
    WorldCity(
      name: 'Alexandria',
      country: 'Egypt',
      latitude: 31.2001,
      longitude: 29.9187,
    ),
    WorldCity(
      name: 'Tripoli',
      country: 'Libya',
      latitude: 32.8872,
      longitude: 13.1913,
    ),
    WorldCity(
      name: 'Tunis',
      country: 'Tunisia',
      latitude: 36.8065,
      longitude: 10.1815,
    ),
    WorldCity(
      name: 'Algiers',
      country: 'Algeria',
      latitude: 36.7538,
      longitude: 3.0588,
    ),
    WorldCity(
      name: 'Rabat',
      country: 'Morocco',
      latitude: 34.0209,
      longitude: -6.8416,
    ),
    WorldCity(
      name: 'Casablanca',
      country: 'Morocco',
      latitude: 33.5731,
      longitude: -7.5898,
    ),
    WorldCity(
      name: 'Nouakchott',
      country: 'Mauritania',
      latitude: 18.0735,
      longitude: -15.9582,
    ),

    // ---- West & Central Africa ----
    WorldCity(
      name: 'Lagos',
      country: 'Nigeria',
      latitude: 6.5244,
      longitude: 3.3792,
    ),
    WorldCity(
      name: 'Abuja',
      country: 'Nigeria',
      latitude: 9.0765,
      longitude: 7.3986,
    ),
    WorldCity(
      name: 'Kano',
      country: 'Nigeria',
      latitude: 12.0022,
      longitude: 8.5920,
    ),
    WorldCity(
      name: 'Accra',
      country: 'Ghana',
      latitude: 5.6037,
      longitude: -0.1870,
    ),
    WorldCity(
      name: 'Abidjan',
      country: "Côte d'Ivoire",
      latitude: 5.3600,
      longitude: -4.0083,
    ),
    WorldCity(
      name: 'Dakar',
      country: 'Senegal',
      latitude: 14.7167,
      longitude: -17.4677,
    ),
    WorldCity(
      name: 'Bamako',
      country: 'Mali',
      latitude: 12.6392,
      longitude: -8.0029,
    ),
    WorldCity(
      name: 'Niamey',
      country: 'Niger',
      latitude: 13.5117,
      longitude: 2.1251,
    ),
    WorldCity(
      name: "N'Djamena",
      country: 'Chad',
      latitude: 12.1348,
      longitude: 15.0557,
    ),
    WorldCity(
      name: 'Ouagadougou',
      country: 'Burkina Faso',
      latitude: 12.3714,
      longitude: -1.5197,
    ),
    WorldCity(
      name: 'Yaoundé',
      country: 'Cameroon',
      latitude: 3.8480,
      longitude: 11.5021,
    ),
    WorldCity(
      name: 'Kinshasa',
      country: 'DR Congo',
      latitude: -4.4419,
      longitude: 15.2663,
    ),
    WorldCity(
      name: 'Luanda',
      country: 'Angola',
      latitude: -8.8390,
      longitude: 13.2894,
    ),

    // ---- Southern Africa ----
    WorldCity(
      name: 'Johannesburg',
      country: 'South Africa',
      latitude: -26.2041,
      longitude: 28.0473,
    ),
    WorldCity(
      name: 'Cape Town',
      country: 'South Africa',
      latitude: -33.9249,
      longitude: 18.4241,
    ),
    WorldCity(
      name: 'Durban',
      country: 'South Africa',
      latitude: -29.8587,
      longitude: 31.0218,
    ),
    WorldCity(
      name: 'Harare',
      country: 'Zimbabwe',
      latitude: -17.8252,
      longitude: 31.0335,
    ),
    WorldCity(
      name: 'Lusaka',
      country: 'Zambia',
      latitude: -15.3875,
      longitude: 28.3228,
    ),
    WorldCity(
      name: 'Maputo',
      country: 'Mozambique',
      latitude: -25.9692,
      longitude: 32.5732,
    ),
    WorldCity(
      name: 'Antananarivo',
      country: 'Madagascar',
      latitude: -18.8792,
      longitude: 47.5079,
    ),

    // ---- Middle East ----
    WorldCity(
      name: 'Makkah',
      country: 'Saudi Arabia',
      latitude: 21.4225,
      longitude: 39.8262,
    ),
    WorldCity(
      name: 'Madinah',
      country: 'Saudi Arabia',
      latitude: 24.5247,
      longitude: 39.5692,
    ),
    WorldCity(
      name: 'Jeddah',
      country: 'Saudi Arabia',
      latitude: 21.4858,
      longitude: 39.1925,
    ),
    WorldCity(
      name: 'Riyadh',
      country: 'Saudi Arabia',
      latitude: 24.7136,
      longitude: 46.6753,
    ),
    WorldCity(
      name: 'Dammam',
      country: 'Saudi Arabia',
      latitude: 26.4207,
      longitude: 50.0888,
    ),
    WorldCity(
      name: 'Dubai',
      country: 'United Arab Emirates',
      latitude: 25.2048,
      longitude: 55.2708,
    ),
    WorldCity(
      name: 'Abu Dhabi',
      country: 'United Arab Emirates',
      latitude: 24.4539,
      longitude: 54.3773,
    ),
    WorldCity(
      name: 'Doha',
      country: 'Qatar',
      latitude: 25.2854,
      longitude: 51.5310,
    ),
    WorldCity(
      name: 'Manama',
      country: 'Bahrain',
      latitude: 26.2285,
      longitude: 50.5860,
    ),
    WorldCity(
      name: 'Kuwait City',
      country: 'Kuwait',
      latitude: 29.3759,
      longitude: 47.9774,
    ),
    WorldCity(
      name: 'Muscat',
      country: 'Oman',
      latitude: 23.5880,
      longitude: 58.3829,
    ),
    WorldCity(
      name: "Sana'a",
      country: 'Yemen',
      latitude: 15.3694,
      longitude: 44.1910,
    ),
    WorldCity(
      name: 'Aden',
      country: 'Yemen',
      latitude: 12.7855,
      longitude: 45.0187,
    ),
    WorldCity(
      name: 'Amman',
      country: 'Jordan',
      latitude: 31.9454,
      longitude: 35.9284,
    ),
    WorldCity(
      name: 'Baghdad',
      country: 'Iraq',
      latitude: 33.3152,
      longitude: 44.3661,
    ),
    WorldCity(
      name: 'Damascus',
      country: 'Syria',
      latitude: 33.5138,
      longitude: 36.2765,
    ),
    WorldCity(
      name: 'Beirut',
      country: 'Lebanon',
      latitude: 33.8938,
      longitude: 35.5018,
    ),
    WorldCity(
      name: 'Jerusalem',
      country: 'Palestine',
      latitude: 31.7683,
      longitude: 35.2137,
    ),
    WorldCity(
      name: 'Tehran',
      country: 'Iran',
      latitude: 35.6892,
      longitude: 51.3890,
    ),
    WorldCity(
      name: 'Ankara',
      country: 'Turkey',
      latitude: 39.9334,
      longitude: 32.8597,
    ),
    WorldCity(
      name: 'Istanbul',
      country: 'Turkey',
      latitude: 41.0082,
      longitude: 28.9784,
    ),

    // ---- South & Central Asia ----
    WorldCity(
      name: 'Karachi',
      country: 'Pakistan',
      latitude: 24.8607,
      longitude: 67.0011,
    ),
    WorldCity(
      name: 'Lahore',
      country: 'Pakistan',
      latitude: 31.5497,
      longitude: 74.3436,
    ),
    WorldCity(
      name: 'Islamabad',
      country: 'Pakistan',
      latitude: 33.6844,
      longitude: 73.0479,
    ),
    WorldCity(
      name: 'Kabul',
      country: 'Afghanistan',
      latitude: 34.5553,
      longitude: 69.2075,
    ),
    WorldCity(
      name: 'New Delhi',
      country: 'India',
      latitude: 28.6139,
      longitude: 77.2090,
    ),
    WorldCity(
      name: 'Mumbai',
      country: 'India',
      latitude: 19.0760,
      longitude: 72.8777,
    ),
    WorldCity(
      name: 'Hyderabad',
      country: 'India',
      latitude: 17.3850,
      longitude: 78.4867,
    ),
    WorldCity(
      name: 'Bengaluru',
      country: 'India',
      latitude: 12.9716,
      longitude: 77.5946,
    ),
    WorldCity(
      name: 'Chennai',
      country: 'India',
      latitude: 13.0827,
      longitude: 80.2707,
    ),
    WorldCity(
      name: 'Kolkata',
      country: 'India',
      latitude: 22.5726,
      longitude: 88.3639,
    ),
    WorldCity(
      name: 'Dhaka',
      country: 'Bangladesh',
      latitude: 23.8103,
      longitude: 90.4125,
    ),
    WorldCity(
      name: 'Chittagong',
      country: 'Bangladesh',
      latitude: 22.3569,
      longitude: 91.7832,
    ),
    WorldCity(
      name: 'Colombo',
      country: 'Sri Lanka',
      latitude: 6.9271,
      longitude: 79.8612,
    ),
    WorldCity(
      name: 'Malé',
      country: 'Maldives',
      latitude: 4.1755,
      longitude: 73.5093,
    ),
    WorldCity(
      name: 'Kathmandu',
      country: 'Nepal',
      latitude: 27.7172,
      longitude: 85.3240,
    ),
    WorldCity(
      name: 'Tashkent',
      country: 'Uzbekistan',
      latitude: 41.2995,
      longitude: 69.2401,
    ),
    WorldCity(
      name: 'Almaty',
      country: 'Kazakhstan',
      latitude: 43.2220,
      longitude: 76.8512,
    ),
    WorldCity(
      name: 'Astana',
      country: 'Kazakhstan',
      latitude: 51.1694,
      longitude: 71.4491,
    ),
    WorldCity(
      name: 'Dushanbe',
      country: 'Tajikistan',
      latitude: 38.5598,
      longitude: 68.7870,
    ),
    WorldCity(
      name: 'Bishkek',
      country: 'Kyrgyzstan',
      latitude: 42.8746,
      longitude: 74.5698,
    ),

    // ---- Southeast & East Asia ----
    WorldCity(
      name: 'Jakarta',
      country: 'Indonesia',
      latitude: -6.2088,
      longitude: 106.8456,
    ),
    WorldCity(
      name: 'Surabaya',
      country: 'Indonesia',
      latitude: -7.2575,
      longitude: 112.7521,
    ),
    WorldCity(
      name: 'Kuala Lumpur',
      country: 'Malaysia',
      latitude: 3.1390,
      longitude: 101.6869,
    ),
    WorldCity(
      name: 'Singapore',
      country: 'Singapore',
      latitude: 1.3521,
      longitude: 103.8198,
    ),
    WorldCity(
      name: 'Manila',
      country: 'Philippines',
      latitude: 14.5995,
      longitude: 120.9842,
    ),
    WorldCity(
      name: 'Bangkok',
      country: 'Thailand',
      latitude: 13.7563,
      longitude: 100.5018,
    ),
    WorldCity(
      name: 'Hanoi',
      country: 'Vietnam',
      latitude: 21.0278,
      longitude: 105.8342,
    ),
    WorldCity(
      name: 'Ho Chi Minh City',
      country: 'Vietnam',
      latitude: 10.8231,
      longitude: 106.6297,
    ),
    WorldCity(
      name: 'Phnom Penh',
      country: 'Cambodia',
      latitude: 11.5564,
      longitude: 104.9282,
    ),
    WorldCity(
      name: 'Yangon',
      country: 'Myanmar',
      latitude: 16.8409,
      longitude: 96.1735,
    ),
    WorldCity(
      name: 'Beijing',
      country: 'China',
      latitude: 39.9042,
      longitude: 116.4074,
    ),
    WorldCity(
      name: 'Shanghai',
      country: 'China',
      latitude: 31.2304,
      longitude: 121.4737,
    ),
    WorldCity(
      name: 'Guangzhou',
      country: 'China',
      latitude: 23.1291,
      longitude: 113.2644,
    ),
    WorldCity(
      name: 'Ürümqi',
      country: 'China',
      latitude: 43.8256,
      longitude: 87.6168,
    ),
    WorldCity(
      name: 'Hong Kong',
      country: 'China',
      latitude: 22.3193,
      longitude: 114.1694,
    ),
    WorldCity(
      name: 'Tokyo',
      country: 'Japan',
      latitude: 35.6762,
      longitude: 139.6503,
    ),
    WorldCity(
      name: 'Osaka',
      country: 'Japan',
      latitude: 34.6937,
      longitude: 135.5023,
    ),
    WorldCity(
      name: 'Seoul',
      country: 'South Korea',
      latitude: 37.5665,
      longitude: 126.9780,
    ),
    WorldCity(
      name: 'Taipei',
      country: 'Taiwan',
      latitude: 25.0330,
      longitude: 121.5654,
    ),

    // ---- Europe ----
    WorldCity(
      name: 'London',
      country: 'United Kingdom',
      latitude: 51.5074,
      longitude: -0.1278,
    ),
    WorldCity(
      name: 'Birmingham',
      country: 'United Kingdom',
      latitude: 52.4862,
      longitude: -1.8904,
    ),
    WorldCity(
      name: 'Paris',
      country: 'France',
      latitude: 48.8566,
      longitude: 2.3522,
    ),
    WorldCity(
      name: 'Berlin',
      country: 'Germany',
      latitude: 52.5200,
      longitude: 13.4050,
    ),
    WorldCity(
      name: 'Frankfurt',
      country: 'Germany',
      latitude: 50.1109,
      longitude: 8.6821,
    ),
    WorldCity(
      name: 'Madrid',
      country: 'Spain',
      latitude: 40.4168,
      longitude: -3.7038,
    ),
    WorldCity(
      name: 'Rome',
      country: 'Italy',
      latitude: 41.9028,
      longitude: 12.4964,
    ),
    WorldCity(
      name: 'Amsterdam',
      country: 'Netherlands',
      latitude: 52.3676,
      longitude: 4.9041,
    ),
    WorldCity(
      name: 'Brussels',
      country: 'Belgium',
      latitude: 50.8503,
      longitude: 4.3517,
    ),
    WorldCity(
      name: 'Vienna',
      country: 'Austria',
      latitude: 48.2082,
      longitude: 16.3738,
    ),
    WorldCity(
      name: 'Stockholm',
      country: 'Sweden',
      latitude: 59.3293,
      longitude: 18.0686,
    ),
    WorldCity(
      name: 'Oslo',
      country: 'Norway',
      latitude: 59.9139,
      longitude: 10.7522,
    ),
    WorldCity(
      name: 'Copenhagen',
      country: 'Denmark',
      latitude: 55.6761,
      longitude: 12.5683,
    ),
    WorldCity(
      name: 'Helsinki',
      country: 'Finland',
      latitude: 60.1699,
      longitude: 24.9384,
    ),
    WorldCity(
      name: 'Warsaw',
      country: 'Poland',
      latitude: 52.2297,
      longitude: 21.0122,
    ),
    WorldCity(
      name: 'Moscow',
      country: 'Russia',
      latitude: 55.7558,
      longitude: 37.6173,
    ),
    WorldCity(
      name: 'Athens',
      country: 'Greece',
      latitude: 37.9838,
      longitude: 23.7275,
    ),
    WorldCity(
      name: 'Lisbon',
      country: 'Portugal',
      latitude: 38.7223,
      longitude: -9.1393,
    ),
    WorldCity(
      name: 'Zurich',
      country: 'Switzerland',
      latitude: 47.3769,
      longitude: 8.5417,
    ),
    WorldCity(
      name: 'Sarajevo',
      country: 'Bosnia and Herzegovina',
      latitude: 43.8563,
      longitude: 18.4131,
    ),
    WorldCity(
      name: 'Tirana',
      country: 'Albania',
      latitude: 41.3275,
      longitude: 19.8187,
    ),

    // ---- North America ----
    WorldCity(
      name: 'New York',
      country: 'United States',
      latitude: 40.7128,
      longitude: -74.0060,
    ),
    WorldCity(
      name: 'Los Angeles',
      country: 'United States',
      latitude: 34.0522,
      longitude: -118.2437,
    ),
    WorldCity(
      name: 'Chicago',
      country: 'United States',
      latitude: 41.8781,
      longitude: -87.6298,
    ),
    WorldCity(
      name: 'Houston',
      country: 'United States',
      latitude: 29.7604,
      longitude: -95.3698,
    ),
    WorldCity(
      name: 'Minneapolis',
      country: 'United States',
      latitude: 44.9778,
      longitude: -93.2650,
    ),
    WorldCity(
      name: 'Columbus',
      country: 'United States',
      latitude: 39.9612,
      longitude: -82.9988,
    ),
    WorldCity(
      name: 'Seattle',
      country: 'United States',
      latitude: 47.6062,
      longitude: -122.3321,
    ),
    WorldCity(
      name: 'Washington, D.C.',
      country: 'United States',
      latitude: 38.9072,
      longitude: -77.0369,
    ),
    WorldCity(
      name: 'Miami',
      country: 'United States',
      latitude: 25.7617,
      longitude: -80.1918,
    ),
    WorldCity(
      name: 'Dallas',
      country: 'United States',
      latitude: 32.7767,
      longitude: -96.7970,
    ),
    WorldCity(
      name: 'Denver',
      country: 'United States',
      latitude: 39.7392,
      longitude: -104.9903,
    ),
    WorldCity(
      name: 'Toronto',
      country: 'Canada',
      latitude: 43.6532,
      longitude: -79.3832,
    ),
    WorldCity(
      name: 'Vancouver',
      country: 'Canada',
      latitude: 49.2827,
      longitude: -123.1207,
    ),
    WorldCity(
      name: 'Montreal',
      country: 'Canada',
      latitude: 45.5019,
      longitude: -73.5674,
    ),
    WorldCity(
      name: 'Mexico City',
      country: 'Mexico',
      latitude: 19.4326,
      longitude: -99.1332,
    ),

    // ---- South America ----
    WorldCity(
      name: 'São Paulo',
      country: 'Brazil',
      latitude: -23.5505,
      longitude: -46.6333,
    ),
    WorldCity(
      name: 'Rio de Janeiro',
      country: 'Brazil',
      latitude: -22.9068,
      longitude: -43.1729,
    ),
    WorldCity(
      name: 'Buenos Aires',
      country: 'Argentina',
      latitude: -34.6037,
      longitude: -58.3816,
    ),
    WorldCity(
      name: 'Santiago',
      country: 'Chile',
      latitude: -33.4489,
      longitude: -70.6693,
    ),
    WorldCity(
      name: 'Lima',
      country: 'Peru',
      latitude: -12.0464,
      longitude: -77.0428,
    ),
    WorldCity(
      name: 'Bogotá',
      country: 'Colombia',
      latitude: 4.7110,
      longitude: -74.0721,
    ),
    WorldCity(
      name: 'Caracas',
      country: 'Venezuela',
      latitude: 10.4806,
      longitude: -66.9036,
    ),
    WorldCity(
      name: 'Quito',
      country: 'Ecuador',
      latitude: -0.1807,
      longitude: -78.4678,
    ),

    // ---- Oceania ----
    WorldCity(
      name: 'Sydney',
      country: 'Australia',
      latitude: -33.8688,
      longitude: 151.2093,
    ),
    WorldCity(
      name: 'Melbourne',
      country: 'Australia',
      latitude: -37.8136,
      longitude: 144.9631,
    ),
    WorldCity(
      name: 'Perth',
      country: 'Australia',
      latitude: -31.9505,
      longitude: 115.8605,
    ),
    WorldCity(
      name: 'Auckland',
      country: 'New Zealand',
      latitude: -36.8485,
      longitude: 174.7633,
    ),
  ];
}
