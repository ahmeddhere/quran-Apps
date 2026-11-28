import '../../../l10n/l10n.dart';
import '../domain/surah.dart';

extension RevelationTypeText on RevelationType {
  /// Label as used in the Mushaf.
  String label(AppLocalizations l10n) => switch (this) {
    RevelationType.meccan => l10n.commonMakki,
    RevelationType.medinan => l10n.commonMadani,
  };
}

/// [text] with its digits in the interface language's numerals: Arabic-Indic
/// (٠-٩) for an Arabic interface, untouched for Somali and English.
String localizeDigits(String text, AppLocalizations l10n) {
  if (l10n.localeName != 'ar') return text;
  return text.replaceAllMapped(
    RegExp('[0-9]'),
    (m) => String.fromCharCode(0x0660 + m[0]!.codeUnitAt(0) - 0x30),
  );
}

extension SurahText on Surah {
  /// Display title used in lists, e.g. "Surah Al-Faatiha" — the transliterated
  /// name itself is data and stays as stored.
  String displayTitle(AppLocalizations l10n) =>
      l10n.commonSurahTitle(transliteration);

  /// The bare name in the interface language — the Arabic name (الفاتحة)
  /// for an Arabic interface, the transliteration ("Al-Faatiha") otherwise,
  /// since Somali and English both read the Latin-script name.
  String localizedName(AppLocalizations l10n) =>
      l10n.localeName == 'ar' ? arabicName : transliteration;
}
