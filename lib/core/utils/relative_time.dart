import '../../l10n/l10n.dart';

/// Short, glanceable ages for timestamps shown in a list.
///
/// Abbreviated on purpose: a saved-at time is context for a row,
/// not its subject, so it has to fit on the same line as the rest of the
/// caption without pushing it out.
class RelativeTime {
  const RelativeTime._();

  /// e.g. "just now", "5m ago", "3h ago", "2d ago", "6w ago", "1y ago".
  ///
  /// [now] is injectable so the formatting can be tested without waiting.
  static String format(AppLocalizations l10n, DateTime time, {DateTime? now}) {
    final elapsed = (now ?? DateTime.now()).difference(time);

    // A clock that has gone backwards (timezone change, a device whose date was
    // corrected) must not read "-3h ago".
    if (elapsed.isNegative) return l10n.commonJustNow;

    if (elapsed.inMinutes < 1) return l10n.commonJustNow;
    if (elapsed.inMinutes < 60) return l10n.commonMinutesAgo(elapsed.inMinutes);
    if (elapsed.inHours < 24) return l10n.commonHoursAgo(elapsed.inHours);
    if (elapsed.inDays < 7) return l10n.commonDaysAgo(elapsed.inDays);
    if (elapsed.inDays < 365) return l10n.commonWeeksAgo(elapsed.inDays ~/ 7);
    return l10n.commonYearsAgo(elapsed.inDays ~/ 365);
  }
}
