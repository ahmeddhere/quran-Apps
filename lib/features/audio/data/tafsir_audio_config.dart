/// Where the app reaches Sheekh Abdiqani Cayni's tafsir audio.
///
/// The timing table stores only a bare `file_name` per ayah (e.g.
/// `"Tafsiirka Xisbiga 1-aad.mp3"`) — never a full URL — so the host these
/// resolve against can be swapped without touching the imported timings, the
/// same split [AdkarAudioConfig] keeps for the Adkar archive.
///
/// Every sheikh's folder on the server is his id: Sheekh Abdiqani (id 1) is
/// `/var/www/html/Tafsiir/1/<file_name>`, the per-ayah sheikhs `/Tafsiir/2/`
/// … `/Tafsiir/7/` (see `PerAyahTafsirReciters`), Sheekh Ali Mohamed Salah
/// `/Tafsiir/8/` (see `TimedTafsirReciters`), served by Apache
/// from its document root over HTTPS, port 443 (the same Apache vhost proxies
/// everything else to the `quran-image` page renderer, see [QuranImageConfig],
/// but passes `/Tafsiir/` through to the document root). Cleartext HTTP is no
/// longer permitted for this host.
///
/// To point somewhere else, pass the base URL at build time:
///
/// ```
/// flutter run --dart-define=TAFSIR_AUDIO_URL=https://example.org/Tafsiir/1
/// ```
class TafsirAudioConfig {
  /// Base URL of the tafsir audio directory, no trailing slash needed.
  final Uri baseUrl;

  const TafsirAudioConfig({required this.baseUrl});

  static const String _defaultUrl = 'https://212.47.78.160/Tafsiir/1';

  // No name table: every `file_name` in `assets/Quran_timing.json` is the name
  // its file has on the server (all 60 checked). An earlier timing set used
  // different spellings from the uploads and needed a lookup here; if the two
  // ever diverge again, the fix belongs in the data rather than in a table.

  /// Compile-time override — see the class doc.
  static const String _urlFromEnvironment = String.fromEnvironment(
    'TAFSIR_AUDIO_URL',
    defaultValue: _defaultUrl,
  );

  static final TafsirAudioConfig dev = TafsirAudioConfig(
    baseUrl: Uri.parse(_urlFromEnvironment),
  );

  /// Where to look for [fileName], in the order to try: its own name first,
  /// then — for a name with spaces — the same name with underscores.
  ///
  /// The files are named with spaces (`Tafsiirka Xisbiga 1-aad.mp3`), which
  /// travel as `%20`. Some mobile networks pass plain-HTTP traffic through a
  /// proxy that rewrites that as `+` or encodes it a second time, and the
  /// server then answers 404 for a file it has. The underscore name is an
  /// alias on the server for the same file (see `tool/tafsir_server_aliases.sh`)
  /// with nothing in it for a proxy to rewrite, so a phone behind one still
  /// gets the audio, while every other phone keeps using the real name.
  List<Uri> urlsFor(String fileName) => [
    urlFor(fileName),
    if (fileName.contains(' ')) urlFor(fileName.replaceAll(' ', '_')),
  ];

  /// The URL of the complete audio file named [fileName] — always a whole
  /// file, never a byte range for one ayah's segment, because the segment is
  /// something playback seeks *within* a downloaded file.
  ///
  /// Appended as a path segment rather than spliced into the string: several of
  /// these names carry spaces (`Tafsiirka Xisbiga 14- aad.mp3`), which have to
  /// reach the server percent-encoded.
  Uri urlFor(String fileName) {
    final basePath = baseUrl.path;
    final prefix = basePath.endsWith('/')
        ? basePath.substring(0, basePath.length - 1)
        : basePath;
    return baseUrl.replace(
      pathSegments: [
        ...Uri(path: prefix).pathSegments,
        fileName,
      ],
    );
  }
}
