/// Short, glanceable ages for timestamps shown in a list.
///
/// Pure Dart, and abbreviated on purpose: a saved-at time is context for a row,
/// not its subject, so it has to fit on the same line as the rest of the
/// caption without pushing it out.
class RelativeTime {
  const RelativeTime._();

  /// e.g. "just now", "5m ago", "3h ago", "2d ago", "6w ago", "1y ago".
  ///
  /// [now] is injectable so the formatting can be tested without waiting.
  static String format(DateTime time, {DateTime? now}) {
    final elapsed = (now ?? DateTime.now()).difference(time);

    // A clock that has gone backwards (timezone change, a device whose date was
    // corrected) must not read "-3h ago".
    if (elapsed.isNegative) return 'just now';

    if (elapsed.inMinutes < 1) return 'just now';
    if (elapsed.inMinutes < 60) return '${elapsed.inMinutes}m ago';
    if (elapsed.inHours < 24) return '${elapsed.inHours}h ago';
    if (elapsed.inDays < 7) return '${elapsed.inDays}d ago';
    if (elapsed.inDays < 365) return '${elapsed.inDays ~/ 7}w ago';
    return '${elapsed.inDays ~/ 365}y ago';
  }
}
