import '../../../l10n/l10n.dart';
import '../domain/download_amount.dart';
import '../domain/mushaf_page_type.dart';
import '../domain/scrolling_mode.dart';

/// What Settings' pickers — and the reader's "Next …" button — call each
/// [ScrollingMode], in the interface language.
extension ScrollingModeText on ScrollingMode {
  /// Name shown in the picker.
  String label(AppLocalizations l10n) => switch (this) {
    ScrollingMode.continuous => l10n.scrollingModeContinuous,
    ScrollingMode.thuluth => l10n.scrollingModeThuluth,
    ScrollingMode.jalad => l10n.scrollingModeJalad,
    ScrollingMode.sedexJuz => l10n.scrollingModeSedexJuz,
    ScrollingMode.labaJuz => l10n.scrollingModeLabaJuz,
    ScrollingMode.juz => l10n.scrollingModeJuz,
    ScrollingMode.xisbi => l10n.scrollingModeXisbi,
  };

  /// What the unit is, for the picker row's second line.
  String description(AppLocalizations l10n) => switch (this) {
    ScrollingMode.continuous => l10n.scrollingModeContinuousDescription,
    ScrollingMode.thuluth => l10n.scrollingModeThuluthDescription,
    ScrollingMode.jalad => l10n.scrollingModeJaladDescription,
    ScrollingMode.sedexJuz => l10n.scrollingModeSedexJuzDescription,
    ScrollingMode.labaJuz => l10n.scrollingModeLabaJuzDescription,
    ScrollingMode.juz => l10n.scrollingModeJuzDescription,
    ScrollingMode.xisbi => l10n.scrollingModeXisbiDescription,
  };

  /// The button that carries the reader out of the unit Auto Scroll has just
  /// finished and into the next one — see `QuranReaderScreen`.
  String nextLabel(AppLocalizations l10n) =>
      l10n.scrollingModeNext(label(l10n));
}

extension DownloadAmountText on DownloadAmount {
  /// Label shown in the download-amount picker.
  String label(AppLocalizations l10n) => switch (this) {
    DownloadAmount.page => l10n.downloadAmountPage,
    DownloadAmount.surahs => l10n.downloadAmountSurahs,
    DownloadAmount.juz => l10n.downloadAmountJuz,
  };
}

extension MushafPageTypeText on MushafPageType {
  /// The Mushaf's name, in settings and on its card.
  String label(AppLocalizations l10n) => switch (this) {
    MushafPageType.classic => l10n.mushafPageTypeClassic,
    MushafPageType.madani => l10n.mushafPageTypeMadani,
  };

  /// One line under the name: what this Mushaf is.
  String detail(AppLocalizations l10n) => switch (this) {
    MushafPageType.classic => l10n.mushafPageTypeClassicDetail,
    MushafPageType.madani => l10n.mushafPageTypeMadaniDetail,
  };
}
