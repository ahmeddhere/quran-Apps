import '../../../l10n/l10n.dart';
import '../domain/reading_session.dart';

/// How each kind of session is named on screen — the main section it belongs
/// to — so the Sessions screens and the new-session dialog can say which
/// session the reader is in.
extension SessionKindLabels on SessionKind {
  /// "Quran", "Fiqh" or "Hadith", in the interface language.
  String label(AppLocalizations l10n) => switch (this) {
    SessionKind.mushaf => l10n.appTitle,
    SessionKind.fiqh => l10n.fiqhNavLabel,
    SessionKind.hadith => l10n.commonHadith,
  };

  /// The Sessions screen's title, e.g. "Hadith sessions".
  String screenTitle(AppLocalizations l10n) =>
      l10n.sessionsKindTitle(label(l10n));

  /// The new-session dialog's title, e.g. "New Fiqh session".
  String newSessionTitle(AppLocalizations l10n) =>
      l10n.sessionsNewKindSession(label(l10n));
}
