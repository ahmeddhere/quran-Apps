/// Where the app reaches Adkar's recitation audio.
///
/// The database stores only a bare filename per dua (e.g. `"75"`, from
/// `AdkarDhikr.audioFilename`) — never a full URL — so the server this
/// resolves against can be swapped without touching the catalog. Audio
/// streams on demand, the same way the Mushaf's own recitation streams
/// from EveryAyah rather than shipping in the app.
///
/// To point somewhere else (e.g. a self-hosted mirror of the archive at
/// `/opt/Hisnul_Muslim/audio/`), pass the base URL at build time:
///
/// ```
/// flutter run --dart-define=ADKAR_AUDIO_URL=https://my-server.example/adkar/audio
/// ```
///
/// Modelled directly on `QuranImageConfig`, which does the same for the
/// page-image server.
class AdkarAudioConfig {
  /// Base URL of the audio host, no trailing slash needed.
  final Uri baseUrl;

  const AdkarAudioConfig({required this.baseUrl});

  /// hisnmuslim.com's own archive — reachable today with no server of our
  /// own to stand up, and the same host the catalog's filenames were
  /// numbered against (see `tool/import_hisnmuslim.py`).
  static const String _defaultUrl = 'https://www.hisnmuslim.com/audio/ar';

  /// Compile-time override — see the class doc.
  static const String _urlFromEnvironment = String.fromEnvironment(
    'ADKAR_AUDIO_URL',
    defaultValue: _defaultUrl,
  );

  static final AdkarAudioConfig dev = AdkarAudioConfig(
    baseUrl: Uri.parse(_urlFromEnvironment),
  );

  /// The streamable URL for a dua archived under [filename] (no path, no
  /// extension) — e.g. `"75"` -> `$baseUrl/75.mp3`.
  Uri urlFor(String filename) {
    final basePath = baseUrl.path;
    final prefix = basePath.endsWith('/')
        ? basePath.substring(0, basePath.length - 1)
        : basePath;
    return baseUrl.replace(path: '$prefix/$filename.mp3');
  }
}
