import 'translated_ayah.dart';
import 'translation_edition.dart';

/// Number of surahs in the Quran — an edition's download is complete once
/// this many of its surahs are cached, matching `translation_suras`' own
/// `sura BETWEEN 1 AND 114` constraint.
const int kTranslationSurahCount = 114;

/// Raised when a translation could not be produced — neither from the local
/// cache nor from the QuranEnc API.
///
/// Translation Mode catches this and shows a graceful "unavailable" state; it
/// never breaks ordinary Quran reading.
class TranslationUnavailable implements Exception {
  final String message;
  final Object? cause;

  const TranslationUnavailable(this.message, [this.cause]);

  @override
  String toString() => 'TranslationUnavailable: $message';
}

/// Provides the list of available translations and the translated text of a
/// surah, transparently backed by an on-device cache so a surah read once is
/// available offline afterward.
abstract class TranslationRepository {
  /// Every translation edition QuranEnc offers, cached with a time-to-live and
  /// falling back to a stale cache when the network is unreachable. Throws
  /// [TranslationUnavailable] only when there is no cache at all and the fetch
  /// fails.
  Future<List<TranslationEdition>> listEditions();

  /// Every verse of [surah] for [editionKey], from the cache if present,
  /// otherwise fetched from QuranEnc and cached. Throws [TranslationUnavailable]
  /// when it is neither cached nor fetchable.
  Future<List<TranslatedAyah>> getSurah(String editionKey, int surah);

  /// Number of surahs cached on-device for every edition that has at least
  /// one, keyed by edition key — the source of truth behind each edition's
  /// download status. An edition absent from the map has zero cached; one
  /// present with [kTranslationSurahCount] entries is fully downloaded.
  Future<Map<String, int>> cachedSuraCounts();

  /// Downloads and caches every surah of [editionKey] not already cached —
  /// surahs already present are left as-is, so a retry after a failure
  /// resumes rather than starting over. Calls [onProgress] after each surah
  /// (including ones already cached) with how many of
  /// [kTranslationSurahCount] are done. Throws [TranslationUnavailable] on the
  /// first surah that can neither be read from cache nor fetched.
  Future<void> downloadEdition(
    String editionKey, {
    void Function(int done, int total)? onProgress,
  });
}
