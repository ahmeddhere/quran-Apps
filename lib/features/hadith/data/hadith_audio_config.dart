import '../../audio/data/audio_catalog.dart';
import '../domain/hadith.dart';
import 'hadith_audio_file_numbers.dart';

/// Where the app reaches the recorded hadith audio.
///
/// Files live on the project's own server, one folder per book (see
/// [sourceFor]), most named by `Hadith.hadithNumber`: Sahih al-Bukhari 1 is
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
  /// Most books' files are named by `Hadith.hadithNumber` — checked by file
  /// size against the length of each hadith's text, across the whole folder.
  /// Sahih Muslim and Muwatta Malik are numbered by al-Maktaba al-Shamela's
  /// count instead (Muslim's one file per chain, 93–7563), so they look their
  /// files up by `Hadith.hadithKey` in a generated table
  /// ([HadithAudioSource.fileNumbers]); a hadith the table leaves out had no
  /// confident match and gets no Play button. Sunan ad-Darimi has no folder.
  ///
  /// [bundledSources], plus any book the server's audio catalog adds (see
  /// `AudioCatalog`).
  static Map<String, HadithAudioSource> get sources =>
      AudioCatalog.current.hadithSources;

  /// The books this build ships with, in catalog order (id 1 is Bukhari) —
  /// the catalog's offline fallback.
  static const Map<String, HadithAudioSource> bundledSources = {
    'bukhari': HadithAudioSource('bukhari'),
    'muslim': HadithAudioSource('muslim', fileNumbers: muslimAudioFileNumbers),
    'abudawud': HadithAudioSource('abudawud'),
    'tirmidhi': HadithAudioSource('tirmidhi'),
    'nasai': HadithAudioSource('nasai'),
    'ibnmajah': HadithAudioSource('ibnmajah'),
    'malik': HadithAudioSource('malik', fileNumbers: malikAudioFileNumbers),
    'ahmad': HadithAudioSource(
      'musnad-ahmad',
      prefix: 'r',
      digits: 5,
      extension: 'ogg',
    ),
  };

  /// Where book [bookSlug]'s recordings are, or null for a book with none.
  static HadithAudioSource? sourceFor(String bookSlug) => sources[bookSlug];

  /// The number [hadith]'s recording is stored under in book [bookSlug]'s
  /// folder, or null when it has none.
  static int? fileNumberOf(String bookSlug, Hadith hadith) =>
      sourceFor(bookSlug)?.fileNumberFor(hadith);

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

  /// For a book numbered by another edition's count: each hadith's file
  /// number by `Hadith.hadithKey`. Null when files are named by
  /// `Hadith.hadithNumber`.
  final Map<String, int>? fileNumbers;

  const HadithAudioSource(
    this.folder, {
    this.prefix = '',
    this.digits = 4,
    this.extension = 'mp3',
    this.fileNumbers,
  });

  /// The number [hadith]'s file is stored under, or null when it has none.
  int? fileNumberFor(Hadith hadith) {
    final table = fileNumbers;
    if (table == null) return hadith.hadithNumber;
    final key = hadith.hadithKey;
    return key == null ? null : table[key];
  }

  /// `(1)` -> `0001.mp3`, or `r00001.ogg` for Musnad Ahmad.
  String fileNameFor(int number) =>
      '$prefix${number.toString().padLeft(digits, '0')}.$extension';
}
