/// Where the app downloads the Mushaf from.
///
/// The app ships no page images. The first run downloads one zip of line images
/// for this device's width and one small database of word positions, exactly
/// as Quran Android does for its line-by-line Mushaf, from any static web host
/// laid out like this:
///
/// ```
/// <base>/zips/lines_<W>.zip                      lines_<W>/<page>/<1..15>.png, .v<N>
/// <base>/databases/lineinfo/lineinfo_<W>.zip     lineinfo_<W>.db
/// <base>/patches/v<N>/patch_lines_<W>_v<N>.zip   lines that changed in version N
/// <base>/lines_<W>/<page>/<1..15>.png            one line (the repair path)
/// ```
///
/// `W` is one of [MushafWidth.buckets] (378, 483, 546, 735, 903, 1092, 1449).
/// The `dist/` folder
/// written by the page server's `scripts/build_line_sets.py` is that layout;
/// upload `zips/` and `databases/lineinfo/` (and `lines_<W>/` if you want the
/// repair path) as they are. Anything else in `dist/` (`images_*.zip`,
/// `databases/ayahinfo/`, `width_*/`) is from an earlier whole-page design the
/// app no longer reads.
///
/// To point somewhere else, pass the URL at build time:
///
/// ```
/// flutter run --dart-define=QURAN_IMAGE_URL=http://192.168.1.42:8000
/// flutter run --dart-define-from-file=config/dev.json
/// ```
///
/// Useful values when serving `dist/` from the development machine
/// (`python -m http.server 8000 --directory dist`):
///   * `http://127.0.0.1:8000` — desktop builds, or a physical Android device
///     after `adb reverse tcp:8000 tcp:8000`;
///   * `http://10.0.2.2:8000` — an Android emulator talking to the host;
///   * `http://<LAN IP>:8000` — a physical device on the same Wi‑Fi.
///
/// A base URL may carry a path prefix (`https://host/data`); files are resolved
/// **underneath** it.
class QuranImageConfig {
  /// The version of the page images this build expects, stamped into every set
  /// as an empty `.v<N>` file — Quran Android's `getImageVersion()`.
  ///
  /// Raise it when the published pages change. A device that has every page
  /// but not this marker downloads the patch for it (or, when none is
  /// published, the whole set again) and then finds it.
  static const int imageVersion = 1;

  /// Base URL of the host, no trailing slash needed.
  final Uri baseUrl;

  const QuranImageConfig({required this.baseUrl});

  /// The deployed host, used when nothing is passed at build time. Deliberately
  /// not `127.0.0.1`: on a physical phone that is the phone's own loopback, so
  /// a build launched from an IDE's run button — which passes no
  /// `--dart-define` — could never reach it.
  static const String _defaultUrl = 'https://212.47.78.160/data';

  /// Compile-time override — see the class doc.
  static const String _urlFromEnvironment = String.fromEnvironment(
    'QURAN_IMAGE_URL',
    defaultValue: _defaultUrl,
  );

  static final QuranImageConfig dev = QuranImageConfig(
    baseUrl: Uri.parse(_urlFromEnvironment),
  );
}
