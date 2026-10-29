/// Where the app reaches the recorded hadith audio.
///
/// Files live on the project's own server, one folder per book (see
/// [sourceFor]), each named by `Hadith.hadithNumber`: Sahih al-Bukhari 1 is
/// `Hadith_audio/bukhari/0001.mp3`, Musnad Ahmad 1 is
/// `Hadith_audio/musnad-ahmad/r00001.ogg`. The folder is `Hadith_audio` with
/// a capital H — the server is case-sensitive, and `hadith_audio` is a 404.
/// The app stores no audio URLs: it builds one from the book's slug and the
/// hadith number, so moving the server never touches the catalog.
///
/// Served by the same Apache vhost as the tafsir audio (see
/// `TafsirAudioConfig`), from its document root over HTTPS.
///
/// To point somewhere else, pass the base URL at build time:
///
/// ```
/// flutter run --dart-define=HADITH_AUDIO_URL=https://my-server.example/Hadith_audio
/// flutter run --dart-define-from-file=config/dev.json
/// ```
class HadithAudioConfig {
  /// Base URL of the audio folder, no trailing slash needed.
  final Uri baseUrl;

  const HadithAudioConfig({required this.baseUrl});

  static const String _defaultUrl = 'https://212.47.78.160/Hadith_audio';

  /// Compile-time override — see the class doc.
  static const String _urlFromEnvironment = String.fromEnvironment(
    'HADITH_AUDIO_URL',
    defaultValue: _defaultUrl,
  );

  static final HadithAudioConfig dev = HadithAudioConfig(
    baseUrl: Uri.parse(_urlFromEnvironment),
  );

  /// The books with recordings on the server, by `HadithBook.slug`.
  ///
  /// Only books whose file numbers were checked to be `Hadith.hadithNumber`
  /// — file size against the length of the hadith's text, across the whole
  /// folder. Left out, so no Play button shows: Sunan ad-Darimi (no folder),
  /// and Sahih Muslim and Muwatta Malik, whose files are numbered by another
  /// count (Muslim's by narration, every 421a/b/c apart; Malik's straight
  /// through the book, where `hadithNumber` restarts at each kitab) and would
  /// play the wrong hadith.
  static const Map<String, HadithAudioSource> sources = {
    'bukhari': HadithAudioSource('bukhari'),
    'abudawud': HadithAudioSource('abudawud'),
    'tirmidhi': HadithAudioSource('tirmidhi'),
    'nasai': HadithAudioSource('nasai'),
    'ibnmajah': HadithAudioSource('ibnmajah'),
    'ahmad': HadithAudioSource(
      'musnad-ahmad',
      prefix: 'r',
      digits: 5,
      extension: 'ogg',
    ),
  };

  /// Where book [bookSlug]'s recordings are, or null for a book with none.
  static HadithAudioSource? sourceFor(String bookSlug) => sources[bookSlug];

  /// The file name hadith [number] is stored under in the usual layout: four
  /// digits, zero-padded (`1` -> `0001.mp3`). A number past 9999 keeps all
  /// its digits. Books laid out differently say so in [sources].
  static String fileNameFor(int number) =>
      const HadithAudioSource('').fileNameFor(number);

  /// The URL of hadith [number] of the book [bookSlug] —
  /// `("bukhari", 1)` -> `$baseUrl/bukhari/0001.mp3`, `("ahmad", 1)` ->
  /// `$baseUrl/musnad-ahmad/r00001.ogg`. A book missing from [sources] is
  /// assumed to follow the usual layout under its own slug.
  Uri urlFor(String bookSlug, int number) {
    final source = sourceFor(bookSlug) ?? HadithAudioSource(bookSlug);
    return urlForFile(source.folder, source.fileNameFor(number));
  }

  /// The URL of [fileName] inside the server folder [folder], appended under
  /// the base path rather than resolved against it, so a base carrying a path
  /// prefix keeps it.
  Uri urlForFile(String folder, String fileName) => baseUrl.replace(
    pathSegments: [
      ...baseUrl.pathSegments.where((segment) => segment.isNotEmpty),
      folder,
      fileName,
    ],
  );
}

/// One book's folder on the server and how its files are named.
class HadithAudioSource {
  /// The folder under the base URL — usually the book's slug.
  final String folder;

  /// What comes before the zero-padded number (`r` for Musnad Ahmad).
  final String prefix;

  /// How many digits the number is padded to.
  final int digits;

  final String extension;

  const HadithAudioSource(
    this.folder, {
    this.prefix = '',
    this.digits = 4,
    this.extension = 'mp3',
  });

  /// `(1)` -> `0001.mp3`, or `r00001.ogg` for Musnad Ahmad.
  String fileNameFor(int number) =>
      '$prefix${number.toString().padLeft(digits, '0')}.$extension';
}
