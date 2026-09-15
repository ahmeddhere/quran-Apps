import 'package:flutter/foundation.dart';

import '../../audio/domain/ayah_position.dart';

/// The default range a Subac session runs over, chosen in Settings and
/// resolved against the reader's current page when the Subac icon is tapped.
/// [SubacSetup] itself only carries the resolved
/// [SubacSetup.start]/[SubacSetup.end].
///
/// - [page] — just the ayahs printed on the current page.
/// - [surah] — the whole Surah the current page belongs to.
/// - [juz] — the whole Juz' the current page belongs to.
enum SubacRangeMode { page, surah, juz }

extension SubacRangeModeLabel on SubacRangeMode {
  /// Full name, for the Settings row and its picker.
  String get label => switch (this) {
    SubacRangeMode.page => 'Page',
    SubacRangeMode.surah => 'Surah',
    SubacRangeMode.juz => 'Juz',
  };
}

/// Where a Subac session begins, chosen in Settings ("Subac Options" → "Start
/// from"). Only affects the start position — [SubacRangeMode] still decides
/// where a session ends.
///
/// - [currentPage] — always the current page's first ayah, in every range mode.
/// - [selectedRange] — the true opening of the selected range: the Surah's ayah
///   1 in Surah mode, the Juz's first ayah in Juz' mode, the current page's
///   first ayah in Page mode. A Surah/Juz' that starts partway down an earlier
///   page begins exactly at that verse.
enum SubacStartFrom { currentPage, selectedRange }

extension SubacStartFromLabel on SubacStartFrom {
  /// Full name, for the Settings row and its picker.
  String get label => switch (this) {
    SubacStartFrom.currentPage => 'Current page',
    SubacStartFrom.selectedRange => 'Selected range',
  };
}

/// What happens right after the user finishes their turn on an ayah, before
/// the session moves on — chosen in Settings ("Subac Options" → "Review after
/// your turn"). The user's ayah stays hidden for their turn either way; this
/// only decides whether they then get a moment to check it.
///
/// - [reviewFiveSeconds] — reveal the ayah and hold the session paused for
///   five fixed seconds so the reader can check what they recited from memory,
///   then continue automatically.
/// - [skip] — no pause; continue to the next ayah at once. (The ayah is still
///   revealed as the session moves on — there is just no dedicated wait.)
enum SubacReviewMode { reviewFiveSeconds, skip }

extension SubacReviewModeLabel on SubacReviewMode {
  /// Full name, for the Settings picker's options.
  String get label => switch (this) {
    SubacReviewMode.reviewFiveSeconds => 'Review for 5 seconds',
    SubacReviewMode.skip => 'Skip review',
  };

  /// Compact form, for the Settings row's trailing value.
  String get shortLabel => switch (this) {
    SubacReviewMode.reviewFiveSeconds => 'Review 5s',
    SubacReviewMode.skip => 'Skip',
  };
}

/// Everything one Subac session needs, as chosen in the setup sheet: the
/// inclusive ayah range to alternate over, and who takes the first ayah.
@immutable
class SubacSetup {
  /// First ayah of the session — always the reciter's if [reciterStarts],
  /// otherwise the user's.
  final AyahPosition start;

  /// Last ayah of the session, inclusive.
  final AyahPosition end;

  /// Whether the reciter recites [start] (and every other ayah from it),
  /// leaving the user the ones in between. False hands [start] to the user.
  final bool reciterStarts;

  /// What happens after each of the user's turns — a five-second review
  /// window, or straight on to the next ayah.
  final SubacReviewMode reviewMode;

  const SubacSetup({
    required this.start,
    required this.end,
    required this.reciterStarts,
    required this.reviewMode,
  });

  @override
  bool operator ==(Object other) =>
      other is SubacSetup &&
      other.start == start &&
      other.end == end &&
      other.reciterStarts == reciterStarts &&
      other.reviewMode == reviewMode;

  @override
  int get hashCode => Object.hash(start, end, reciterStarts, reviewMode);

  @override
  String toString() =>
      'SubacSetup($start → $end, reciterStarts: $reciterStarts, '
      'reviewMode: ${reviewMode.name})';
}
