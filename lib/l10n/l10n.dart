import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' show Bidi;

import 'app_localizations.dart';

export 'app_localizations.dart';

/// English, resolved once — what [AppLocalizationsContext.l10n] falls back to.
final AppLocalizations _english = lookupAppLocalizations(const Locale('en'));

extension AppLocalizationsContext on BuildContext {
  /// The app's UI strings in the language the reader chose (see
  /// `LocaleProvider`).
  ///
  /// Falls back to English where no [AppLocalizations] is in scope — a widget
  /// pumped on its own in a test, say — rather than throwing: English is what
  /// every screen showed before the app had other languages, so it is the
  /// honest default for a tree that was never given one.
  AppLocalizations get l10n => AppLocalizations.of(this) ?? _english;

  /// The direction the *interface language itself* reads in — right-to-left
  /// for Arabic, left-to-right for Somali and English.
  ///
  /// Deliberately not [Directionality.of]: a few screens (the Hadith
  /// collections, always right-to-left for their Arabic text) set their own
  /// fixed [Directionality] regardless of the interface language, and a
  /// shared piece of chrome drawn inside one of them — [ReaderBottomNav] is
  /// the case this exists for — needs the *language's* direction, not
  /// whatever direction happens to be ambient at that point in the tree, or
  /// it reads differently depending on which screen it was drawn on.
  TextDirection get interfaceDirection =>
      interfaceDirectionOf(Localizations.localeOf(this));
}

/// The direction [locale] — one of the interface languages under Settings —
/// reads in. Only Arabic is right-to-left; Somali and English are not.
TextDirection interfaceDirectionOf(Locale locale) =>
    locale.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr;

/// The direction [text] itself reads in — right-to-left when it is mostly
/// Arabic, left-to-right otherwise. For a slot that can hold either Arabic
/// content or a localized label (a Hadith index card titled with a Baab
/// name, or with "Before the first chapter"), so each reads correctly
/// whatever the interface language is.
TextDirection contentDirectionOf(String text) =>
    Bidi.detectRtlDirectionality(text) ? TextDirection.rtl : TextDirection.ltr;

/// Lays [child] out in the interface language's own direction
/// ([AppLocalizationsContext.interfaceDirection]).
///
/// For the localized chrome — empty states, search fields, hints — drawn
/// inside a body pinned right-to-left for its Arabic text (the Hadith
/// screens). Without it, a Somali or English label there would be laid out
/// right-to-left, its punctuation and brackets mirrored. A no-op in Arabic.
class InterfaceDirectionality extends StatelessWidget {
  final Widget child;

  const InterfaceDirectionality({super.key, required this.child});

  @override
  Widget build(BuildContext context) =>
      Directionality(textDirection: context.interfaceDirection, child: child);
}

/// The interface language for a device whose languages, in order of
/// preference, are [preferred] — used whenever the reader hasn't picked one
/// under Settings.
///
/// The first of the device's languages the app is translated into, matched
/// on language alone (an `ar_EG` phone gets Arabic); English when there is
/// none, as it was before the app had other languages.
Locale resolveAppLocale(List<Locale>? preferred) {
  for (final locale in preferred ?? const <Locale>[]) {
    for (final supported in AppLocalizations.supportedLocales) {
      if (supported.languageCode == locale.languageCode) return supported;
    }
  }
  return const Locale('en');
}
