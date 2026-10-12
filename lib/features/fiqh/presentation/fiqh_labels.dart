import '../../../l10n/l10n.dart';
import '../domain/fiqh_level.dart';

extension FiqhLevelLabels on FiqhLevel {
  /// "Heerka 1", "Level 2" — the level's place in the curriculum.
  String numberLabel(AppLocalizations l10n) => l10n.fiqhLevelNumber(number);

  /// What the level covers, e.g. "Marxaladda Dhexe (Sharaxyada Matnada)".
  String name(AppLocalizations l10n) => switch (number) {
    1 => l10n.fiqhLevel1Name,
    2 => l10n.fiqhLevel2Name,
    3 => l10n.fiqhLevel3Name,
    4 => l10n.fiqhLevel4Name,
    _ => throw StateError('No name for Fiqh level $number'),
  };
}
