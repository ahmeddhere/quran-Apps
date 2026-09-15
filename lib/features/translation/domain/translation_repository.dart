import 'translated_ayah.dart';
import 'translation_edition.dart';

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
}
