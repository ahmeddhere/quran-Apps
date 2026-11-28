import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../../../l10n/l10n.dart';
import '../../domain/tasbih_dhikr.dart';
import '../../domain/tasbih_period.dart';

/// A count in the interface language's digits and grouping. intl ships no
/// Somali number data (`NumberFormat('so')` throws), so a language it lacks
/// groups as English.
String tasbihFmt(BuildContext context, int n) {
  final locale = Localizations.localeOf(context).toString();
  return NumberFormat.decimalPattern(
    NumberFormat.localeExists(locale) ? locale : 'en',
  ).format(n);
}

extension TasbihDhikrName on TasbihDhikr {
  /// The name this dhikr goes by in the interface language: its Arabic
  /// script in Arabic (falling back to the typed phrase for a custom dhikr
  /// saved without Arabic), the transliteration in Somali and English.
  String nameIn(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'ar' &&
          arabicText.isNotEmpty
      ? arabicText
      : transliteration;
}

extension TasbihPeriodLabel on TasbihPeriod {
  /// When this schedule starts the count over, in a short sentence.
  String hint(BuildContext context) {
    final l10n = context.l10n;
    switch (this) {
      case TasbihPeriod.none:
        return l10n.tasbihPeriodNoneHint;
      case TasbihPeriod.daily:
        return l10n.tasbihPeriodDailyHint;
      case TasbihPeriod.weekly:
        return l10n.tasbihPeriodWeeklyHint;
      case TasbihPeriod.monthly:
        return l10n.tasbihPeriodMonthlyHint;
    }
  }

  String label(BuildContext context) {
    final l10n = context.l10n;
    switch (this) {
      case TasbihPeriod.none:
        return l10n.tasbihPeriodNone;
      case TasbihPeriod.daily:
        return l10n.tasbihPeriodDaily;
      case TasbihPeriod.weekly:
        return l10n.tasbihPeriodWeekly;
      case TasbihPeriod.monthly:
        return l10n.tasbihPeriodMonthly;
    }
  }
}

/// "Resets tonight" / "Resets in 3 days" for a progress that resets at
/// [resetsAt], or null for one that never does.
String? tasbihResetsLabel(
  BuildContext context,
  DateTime? resetsAt,
  DateTime now,
) {
  if (resetsAt == null) return null;
  final today = TasbihPeriod.dateOnly(now);
  // The reset happens at the midnight that *starts* resetsAt, i.e. at the
  // end of the day before it.
  final lastDay = DateTime(resetsAt.year, resetsAt.month, resetsAt.day - 1);
  // Rounded, so a daylight-saving shift (a 23- or 25-hour day) never
  // knocks a whole day off.
  final days = (lastDay.difference(today).inHours / 24).round();
  if (days <= 0) return context.l10n.tasbihResetsTonight;
  return context.l10n.tasbihResetsInDays(days);
}
