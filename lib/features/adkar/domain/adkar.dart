/// One dua within an [AdkarCategory] — [id] is only unique within its own
/// category, not across the whole book, so callers needing a globally
/// unique handle should pair it with the category's id (see
/// `AdkarProvider.keyFor`). Both ids are hisnmuslim.com's own, not
/// generated locally — see `tool/import_hisnmuslim.py` — so they stay
/// stable across a re-import rather than shifting with insertion order.
class AdkarDhikr {
  final int id;
  final String text;

  /// How many times this dua is meant to be repeated, e.g. 3 for "three
  /// times" duas — what the reader's tap counter counts up to. Null when
  /// hisnmuslim.com itself specifies no repeat count for this dua; the
  /// import script never invents one (see `tool/import_hisnmuslim.py`), so
  /// the reader has to handle both a fixed and an unspecified target.
  final int? count;

  /// English translation, straight from hisnmuslim.com's own translation
  /// API — null where hisnmuslim.com itself has none, not fabricated.
  final String? translation;

  /// Latin-script transliteration of [text], where hisnmuslim.com
  /// provides one.
  final String? transliteration;

  /// A source/reference note for this dua (e.g. which hadith collection),
  /// where hisnmuslim.com provides one. Always null today — its API
  /// carries no such field for any dua — kept as a real field rather than
  /// dropped so a future richer source can populate it without another
  /// migration.
  final String? reference;

  /// The numbered filename this dua's recitation is archived under, with
  /// no path or extension — e.g. `"75"` for `.../75.mp3`. Resolved against
  /// [AdkarAudioConfig] to build a playable URL; null for a dua with no
  /// recorded audio (hisnmuslim.com itself is missing one, out of 267).
  final String? audioFilename;

  const AdkarDhikr({
    required this.id,
    required this.text,
    this.count,
    this.translation,
    this.transliteration,
    this.reference,
    this.audioFilename,
  });
}

/// One Hisnul Muslim topic — e.g. "أذكار الاستيقاظ من النوم" (supplications
/// for waking up) — and the duas listed under it, in hisnmuslim.com's own
/// order. [id] is hisnmuslim.com's own category id, not generated locally.
class AdkarCategory {
  final int id;
  final String name;
  final List<AdkarDhikr> items;

  const AdkarCategory({
    required this.id,
    required this.name,
    required this.items,
  });
}
