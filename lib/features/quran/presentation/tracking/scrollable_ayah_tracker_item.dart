import 'ayah_tracker_item.dart';

/// The [AyahTrackerItem] for Auto Scroll's continuous view — the whole Mushaf in
/// one vertical list. A thin adapter over the reader screen's continuous
/// [ScrollController] and its playback-follow glide: the ticker machinery that
/// paces the list stays in the screen, this only routes "reveal this ayah" to
/// it through the tracking layer.
///
/// [isReady] returns false while the paginated view is showing, so the presenter
/// falls through to [SinglePageAyahTrackerItem] instead when both are bound.
class ScrollableAyahTrackerItem extends AyahTrackerItem {
  /// True only when the continuous view is on screen and its [ScrollController]
  /// is attached.
  final bool Function() isReady;

  /// Glide the list so the recited verse is comfortably in view. [fresh] drops
  /// the screen's own "already followed this ayah" glide guard first, for a
  /// re-sync where the same verse now sits at a different offset (a rotation,
  /// the page-shape index landing).
  final void Function(int surah, int ayah, {required bool fresh}) revealInList;

  const ScrollableAyahTrackerItem({
    required this.isReady,
    required this.revealInList,
  });

  @override
  bool handles(int page) => true;

  @override
  bool reveal({
    required int page,
    required int surah,
    required int ayah,
    required AyahRevealIntent intent,
  }) {
    if (!isReady()) return false;
    revealInList(surah, ayah, fresh: intent == AyahRevealIntent.resync);
    return true;
  }
}
