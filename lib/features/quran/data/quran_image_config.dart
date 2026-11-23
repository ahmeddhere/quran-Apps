/// Where the app downloads the Mushaf from.
///
/// The app ships no page images. The first run downloads one zip of line images
/// for this device's width and one small database of word positions, exactly
/// as Quran Android does for its line-by-line Mushaf, from any static web host
/// laid out like this:
///
/// ```
/// <base>/1441/zips/lines_<W>.zip                     lines_<W>/<page>/<1..15>.png, .v<N>
/// <base>/1441/databases/lineinfo/lineinfo_<W>.zip    lineinfo_<W>.db
/// <base>/1441/patches/v<N>/patch_lines_<W>_v<N>.zip  lines that changed in version N
/// <base>/1441/lines_<W>/<page>/<1..15>.png           one line (the repair path)
///
/// <base>/1439/zips/images_<W>.zip                    the Madani set (PageImageSet)
/// <base>/1439/databases/ayahinfo/ayahinfo_<W>.zip
/// <base>/1439/<W>/pageNNN.png                        one page (the repair path)
/// ```
///
/// Line `W` is one of `MushafWidth.buckets` (378, 483, 546, 735, 903, 1092,
/// 1449); Madani `W` is one of `PageImageSet.widths`.
///
/// Both sets update themselves: a device compares the host's `Last-Modified`
/// for its zip with the date of the set it holds, and fetches a newer one in
/// the background. So a fixed set is published by uploading it over the same
/// paths — and touching a file needlessly makes every device download it.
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
