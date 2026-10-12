import 'package:flutter/material.dart';

/// Type for *content* — the Arabic of an ayah or a hadith, a translation
/// beneath it — as opposed to the interface's own [TextTheme].
///
/// Interface text is sized for scanning; reading text is sized for minutes of
/// continuous reading, and Arabic needs far more leading than Latin script
/// for its stacked diacritics to clear the line above. Keeping both scales in
/// one place is what lets an ayah in the translation view, a hadith and a
/// dhikr all read at the same size and rhythm instead of each screen picking
/// its own.
///
/// Sizes and leading only; colour comes from the caller (the Mushaf's
/// `pageInk`, the Hadith reader's `onSurface`, …). Every style here scales
/// with the system text size like any other.
class ReadingType {
  const ReadingType._();

  /// Arabic scripture set as running text — an ayah under its translation,
  /// a hadith's matn and isnad, a dhikr.
  static const TextStyle arabic = TextStyle(
    fontSize: 22,
    height: 2,
    fontWeight: FontWeight.w500,
  );

  /// [arabic] a weight heavier, for a hadith body, where the narrators in the
  /// chain are already set apart by colour and need the base text to hold
  /// its own beside them.
  static const TextStyle arabicStrong = TextStyle(
    fontSize: 22,
    height: 2,
    fontWeight: FontWeight.w600,
  );

  /// A Surah's Arabic name at the head of its first ayah.
  static const TextStyle arabicTitle = TextStyle(
    fontSize: 24,
    height: 1.4,
    fontWeight: FontWeight.w600,
  );

  /// The ornamental brackets ﴾ ﴿ around [arabicTitle] — a step larger, so
  /// they frame the name rather than sit level with it.
  static const TextStyle ornament = TextStyle(fontSize: 26, height: 1.2);

  /// The basmala opening a Surah: quieter than the ayahs it introduces.
  static const TextStyle basmala = TextStyle(
    fontSize: 17,
    height: 1.8,
    fontWeight: FontWeight.w500,
  );

  /// A translation in any script. 16 with generous leading — the size of
  /// `bodyLarge`, but set looser because it is read, not scanned.
  static const TextStyle translation = TextStyle(fontSize: 16, height: 1.6);

  /// An ayah's number inside its verse marker.
  static const TextStyle marker = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w700,
  );
}
