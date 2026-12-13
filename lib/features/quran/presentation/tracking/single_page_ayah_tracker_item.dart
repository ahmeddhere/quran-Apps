import 'ayah_tracker_item.dart';

/// The [AyahTrackerItem] for the ordinary paginated reader — one leaf turned at
/// a time. A thin adapter over the reader screen's own [PageController] and
/// per-page `MushafPagePosition`s: it owns no widgets, only closures back into
/// the screen, so the leaf-turn machinery stays where the rest of it already is.
///
/// [isReady] is what makes binding both this and the scrollable item at once
/// work — it returns false while the continuous (Auto Scroll) view is showing,
/// so the presenter falls through to that item instead.
class SinglePageAyahTrackerItem extends AyahTrackerItem {
  /// True only when the paginated view is the one on screen and its
  /// [PageController] is attached.
  final bool Function() isReady;

  /// The page the paginated view currently has on screen.
  final int Function() currentPage;

  /// Turn the leaf to `page` — animated for a [AyahRevealIntent.follow], instant
  /// for a [AyahRevealIntent.resync] (a rotation is already a jump).
  final void Function(int page, {required bool animate}) turnToPage;

  /// Ask `page`'s own surface to scroll the given verse into view once it has
  /// laid out — the landscape within-page reveal, a no-op when the whole page
  /// already fits (portrait). Called on every reveal: a rotation
  /// ([AyahRevealIntent.resync]) lands there at once (`animate: false`), an
  /// ordinary verse-to-verse follow on the page already showing glides there
  /// (`animate: true`). Returns false when the verse's place on the page is
  /// not known yet (its layout not in hand), so the next tick tries again.
  final bool Function(int page, int surah, int ayah, {required bool animate})
  requestRevealOnPage;

  SinglePageAyahTrackerItem({
    required this.isReady,
    required this.currentPage,
    required this.turnToPage,
    required this.requestRevealOnPage,
  });

  /// The page an animated turn is currently heading toward, or null. Real
  /// playback emits several position ticks a second; without this guard each
  /// would re-issue the turn and the leaf would never settle. Cleared by
  /// [onPageSettled] when any page lands — the turn arriving, or the reader
  /// swiping elsewhere by hand (after which the next tick re-follows).
  int? _turnTarget;

  /// The (surah, ayah) the last within-page reveal was aimed at — so the
  /// several position ticks a second carrying the same verse don't each
  /// re-issue the glide. Cleared by [onPageSettled] so a manual swipe away
  /// and back re-reveals.
  (int, int)? _revealed;

  /// Told by the reader screen whenever the paginated view settles on a page.
  void onPageSettled() {
    _turnTarget = null;
    _revealed = null;
  }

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
    final onThisPage = page == currentPage();
    // Bring the verse into view within the page (landscape; a no-op in
    // portrait). A rotation re-sync always re-aims; an ordinary follow only on
    // a genuine verse change, not on every playback tick. A same-page follow
    // glides there; a rotation, or a reveal queued against a page a leaf turn
    // is about to bring in, lands at once so the page opens already positioned.
    // Marked as revealed only once the request actually went out: with no
    // layout in hand yet the guard stays open, and the next playback tick
    // (several a second) tries again — rather than the page never moving
    // for this whole ayah, which in a Tafsiir lesson is minutes.
    if (intent == AyahRevealIntent.resync || _revealed != (surah, ayah)) {
      final sent = requestRevealOnPage(
        page,
        surah,
        ayah,
        animate: intent == AyahRevealIntent.follow && onThisPage,
      );
      if (sent) _revealed = (surah, ayah);
    }
    if (!onThisPage && page != _turnTarget) {
      final animate = intent == AyahRevealIntent.follow;
      _turnTarget = animate ? page : null;
      turnToPage(page, animate: animate);
    }
    return true;
  }
}
