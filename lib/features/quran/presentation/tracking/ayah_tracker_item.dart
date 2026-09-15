/// The tracking layer's one abstraction: "a place on a page that a recited (or
/// otherwise focused) ayah can be brought into view", with no knowledge of how
/// that page is actually presented — a leaf turned one at a time, a continuous
/// list, or (later) a split Arabic/translation view.
///
/// Painting the highlight itself is not this layer's concern: `AyahHighlightLayer`
/// already does that reactively, straight off `PlaybackStateRepository` and
/// `SubacController`, from fractional word boxes that mean the same thing in any
/// window. What was missing — and is what this layer adds — is the *scroll-to*:
/// turning the leaf, or gliding the list, so the ayah being recited is actually
/// on screen wherever the reader currently is.
library;

/// How far a [AyahTrackerItem.reveal] should go.
enum AyahRevealIntent {
  /// An ordinary follow — a new ayah started, keep pace with it. Animated: an
  /// eased leaf turn, a gentle list glide.
  follow,

  /// A re-sync after the view itself changed shape or identity — a rotation, the
  /// page-shape index landing, switching between the paginated and continuous
  /// views. Instant: the relayout is already a jump, and an animation racing it
  /// reads worse than simply being there.
  resync,
}

/// One presentable location the tracker can act on. Implementations are thin
/// adapters over whichever view is mounted — see [NoOpAyahTrackerItem] and the
/// screen-owned `SinglePageAyahTrackerItem` / `ScrollableAyahTrackerItem`.
abstract class AyahTrackerItem {
  const AyahTrackerItem();

  /// Whether this item can bring [page] into view. The single-page and
  /// scrollable items handle every page (each owns the one controller that can
  /// reach all 604); a future split-consolidation item would handle only its
  /// own pair; [NoOpAyahTrackerItem] handles none.
  bool handles(int page);

  /// Try to bring [surah]/[ayah], which sits on [page], into view.
  ///
  /// Returns `true` if it could be acted on now, `false` if the item is not
  /// ready yet — its scrollable is not attached, which happens for a frame or
  /// two after a rotation or a view switch. The presenter keeps a `false`
  /// result as pending and replays it once the view has settled.
  bool reveal({
    required int page,
    required int surah,
    required int ayah,
    required AyahRevealIntent intent,
  });
}

/// The item bound when nothing is mounted to track against — under test, or in
/// the gap between one view being torn down and the next being built. Handles no
/// page, so the presenter always falls through it to stash a pending reveal
/// rather than believing the ayah has been shown.
class NoOpAyahTrackerItem extends AyahTrackerItem {
  const NoOpAyahTrackerItem();

  @override
  bool handles(int page) => false;

  @override
  bool reveal({
    required int page,
    required int surah,
    required int ayah,
    required AyahRevealIntent intent,
  }) => true;
}
