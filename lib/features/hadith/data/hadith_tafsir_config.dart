/// Where the app reaches the recorded lessons that explain Sahih al-Bukhari:
/// `<base>/<lesson>.opus`, about 18 MB each, named as `HadithTafsirTimings`
/// names them.
///
/// On the server they are in `/var/www/html/Tafsiir_hadith/1`. HTTPS passes
/// only the folders named in Apache's config through to the document root (the
/// rest goes to the page renderer), so `/Tafsiir_hadith/` must be one of them.
///
/// To point somewhere else, pass the base URL at build time:
///
/// ```
/// flutter run --dart-define=HADITH_TAFSIR_URL=https://example.org/Tafsiir_hadith/1
/// ```
class HadithTafsirConfig {
  /// Base URL of the lessons' folder, no trailing slash.
  final Uri baseUrl;

  const HadithTafsirConfig({required this.baseUrl});

  static const String _urlFromEnvironment = String.fromEnvironment(
    'HADITH_TAFSIR_URL',
    defaultValue: 'https://212.47.78.160/Tafsiir_hadith/1',
  );

  static final HadithTafsirConfig dev = HadithTafsirConfig(
    baseUrl: Uri.parse(_urlFromEnvironment),
  );

  static String fileNameFor(String lesson) => '$lesson.opus';

  Uri urlFor(String fileName) =>
      baseUrl.replace(pathSegments: [...baseUrl.pathSegments, fileName]);
}
