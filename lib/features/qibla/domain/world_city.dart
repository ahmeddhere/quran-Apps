/// One entry in [WorldCities.all] — a major city's name, country and
/// coordinates, used to give the reader's GPS fix a place name rather than
/// bare digits.
class WorldCity {
  final String name;
  final String country;
  final double latitude;
  final double longitude;

  const WorldCity({
    required this.name,
    required this.country,
    required this.latitude,
    required this.longitude,
  });
}
