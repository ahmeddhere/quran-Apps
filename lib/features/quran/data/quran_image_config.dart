/// Where the app reaches the `quran-image` page-rendering server.
///
/// The app ships no page images and no glyph database: every Mushaf page is
/// rendered by that server on request and cached locally (see `MushafPageStore`
/// / `PageAssetCache` / `MushafDownloadController`). Without a reachable server
/// on a first run there is no Mushaf at all, so the default here has to be a
/// host that actually answers — see [_defaultUrl].
///
/// To point somewhere else, pass the URL at build time:
///
/// ```
/// flutter run --dart-define=QURAN_IMAGE_URL=http://192.168.1.42:8080
/// flutter run --dart-define-from-file=config/dev.json
/// ```
///
/// Useful values when running a server on the development machine:
///   * `http://127.0.0.1:8080` — desktop builds and the iOS simulator (the
///     host's own loopback), or a physical Android device after
///     `adb reverse tcp:8080 tcp:8080`;
///   * `http://10.0.2.2:8080` — an Android emulator talking to the host;
///   * `http://<LAN IP>:8080` — a physical device on the same Wi‑Fi.
///
/// A base URL may carry a path prefix (`https://host/api`); `QuranImageClient`
/// appends `/v1/...` **underneath** it rather than resolving from the root.
class QuranImageConfig {
  /// The image format every page is fetched and cached in.
  ///
  /// PNG, not WebP: the server offers both (`formats` in its manifest), and
  /// PNG is the one the app asks for. It costs roughly half again as many
  /// bytes per page, which is paid once on the first-run download and never
  /// afterwards — the reader serves the cache offline from then on.
  ///
  /// [QuranImageClient] sends it as the `fmt` query parameter and
  /// [PageAssetCache] uses it as the cached file's extension, so the two can
  /// never drift apart and name a file something it isn't.
  static const String imageFormat = 'png';

  /// Base URL of the server, no trailing slash needed. `/v1/...` is appended by
  /// [QuranImageClient].
  final Uri baseUrl;

  const QuranImageConfig({required this.baseUrl});

  /// The deployed page server, used when nothing is passed at build time.
  ///
  /// This is deliberately *not* `127.0.0.1`: on a physical phone that is the
  /// phone's own loopback, so a build launched from an IDE's run button — which
  /// passes no `--dart-define` — could never reach a server and sat on the
  /// first-run download screen retrying forever.
  ///
  /// HTTPS, not `http://.../api`: the server used to be plain HTTP behind an
  /// `/api` path prefix, which needed a `networkSecurityConfig` cleartext
  /// exception to reach from a release build (Android blocks cleartext by
  /// default since API 28). It now terminates TLS directly on the bare IP
  /// (Let's Encrypt issues short-lived certs for bare IPs), so no prefix and
  /// no cleartext exception are needed anywhere.
  static const String _defaultUrl = 'https://212.47.78.160';

  /// Compile-time override — see the class doc.
  static const String _urlFromEnvironment = String.fromEnvironment(
    'QURAN_IMAGE_URL',
    defaultValue: _defaultUrl,
  );

  static final QuranImageConfig dev = QuranImageConfig(
    baseUrl: Uri.parse(_urlFromEnvironment),
  );
}
