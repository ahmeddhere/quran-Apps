import 'reciter.dart';

/// The reciters available for ayah-by-ayah playback.
///
/// Backed by a hardcoded catalog rather than a database or network call —
/// see [EveryAyahReciters] — so every method here is synchronous.
abstract class ReciterRepository {
  /// Every available reciter, in display order.
  List<Reciter> getReciters();

  /// The reciter with [id], or null if there is no such reciter.
  Reciter? getReciterById(int id);

  /// The reciter saved as [lastReciterKey] — see
  /// `AppSettings.getLastReciterKey`/`setLastReciterKey`, which store a
  /// reciter's own [Reciter.id] as a string — or [getReciters]'s first entry
  /// when [lastReciterKey] is empty, unparsable, or no longer names a
  /// reciter in the catalog (e.g. one dropped from a future catalog update).
  ///
  /// This is what a fresh launch's default reciter comes from, so that
  /// device only ever falls back to the catalog's first entry when nothing
  /// has been chosen yet — never overriding a choice already made.
  Reciter resolveActiveReciter(String lastReciterKey);
}
