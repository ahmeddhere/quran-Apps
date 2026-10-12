import '../../../l10n/l10n.dart';
import '../domain/subac_setup.dart';

extension SubacRangeModeText on SubacRangeMode {
  /// Full name, for the Settings row and its picker.
  String label(AppLocalizations l10n) => switch (this) {
    SubacRangeMode.page => l10n.subacRangePage,
    SubacRangeMode.surah => l10n.subacRangeSurah,
    SubacRangeMode.juz => l10n.subacRangeJuz,
  };
}

extension SubacStartFromText on SubacStartFrom {
  /// Full name, for the Settings row and its picker.
  String label(AppLocalizations l10n) => switch (this) {
    SubacStartFrom.currentPage => l10n.subacStartCurrentPage,
    SubacStartFrom.selectedRange => l10n.subacStartSelectedRange,
  };
}

extension SubacReviewModeText on SubacReviewMode {
  /// Full name, for the Settings picker's options.
  String label(AppLocalizations l10n) => switch (this) {
    SubacReviewMode.reviewFiveSeconds => l10n.subacReviewFiveSeconds,
    SubacReviewMode.skip => l10n.subacReviewSkip,
  };

  /// Compact form, for the Settings row's trailing value.
  String shortLabel(AppLocalizations l10n) => switch (this) {
    SubacReviewMode.reviewFiveSeconds => l10n.subacReviewFiveSecondsShort,
    SubacReviewMode.skip => l10n.subacReviewSkipShort,
  };
}
