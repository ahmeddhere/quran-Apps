import '../../../audio/data/playback_state_repository.dart';
import '../../../audio/domain/playback_state.dart';
import '../../../subac/domain/subac_view.dart';
import '../../domain/quran_metadata_repository.dart';
import 'ayah_tracker_item.dart';

/// The stateless relay between "which ayah is in focus" and "bring it into
/// view".
///
/// It subscribes to the two things that move the focus onto an ayah — the
/// app-scoped [PlaybackStateRepository] (real recitation) and the reader-scoped
/// [SubacView] (a solo or group Subac, whose silent phases move the focus
/// with no audio to hear)
/// — works out which Mushaf page that ayah is on, and hands the job to whichever
/// bound [AyahTrackerItem] can currently act on that page.
///
/// It holds no highlight state of its own. [PlaybackStateRepository] already
/// remembers the last ayah, so a view that has just changed shape or identity
/// (a rotation, a switch between the paginated and continuous views) is caught
/// up by [redispatch], not by anything replayed from here. Each item does its
/// own guarding against the several playback ticks a second that carry the same
/// ayah — see `SinglePageAyahTrackerItem` — so this simply fans every tick out.
///
/// The one piece of memory it keeps is [_pending]: an item that returns `false`
/// from [AyahTrackerItem.reveal] — its scrollable not attached yet — has its
/// reveal stashed and replayed the moment a view is bound again or
/// [retryPending] is called. This is the doc's `pendingHighlightInfo`, and it is
/// why a rotation lands straight on the recited verse.
class AyahTrackerPresenter {
  /// The recitation state and the Subac session this relays into view. Assigned
  /// in the constructor body rather than as initializing formals: the fields are
  /// private and the parameters share their names, which an initializing formal
  /// cannot express (Dart has no private named parameters).
  late final PlaybackStateRepository _playbackState;
  late final SubacView _subac;
  late final QuranMetadataRepository _metadata;

  List<AyahTrackerItem> _items = const [NoOpAyahTrackerItem()];

  /// A reveal that no bound item could act on yet — replayed by [retryPending]
  /// and by [bind].
  (int, int)? _pending;

  /// Whether a Subac session was active as of the last change seen — so the
  /// very first ayah of a fresh session can be told apart from an ordinary
  /// turn-taking step within one already running. See [_onSubacChanged].
  bool _subacWasActive = false;

  AyahTrackerPresenter({
    required PlaybackStateRepository playbackState,
    required SubacView subac,
    required QuranMetadataRepository metadata,
  }) {
    _playbackState = playbackState;
    _subac = subac;
    _metadata = metadata;
    _playbackState.addListener(_onPlaybackChanged);
    _subac.addListener(_onSubacChanged);
  }

  /// Swaps in the items for the currently mounted view(s), then replays any
  /// pending reveal against them. Binding once with every view's item is enough
  /// — each item's own readiness check decides which one actually acts — so this
  /// is normally called just once, after the items are first built.
  void bind(List<AyahTrackerItem> items) {
    _items = items.isEmpty ? const [NoOpAyahTrackerItem()] : items;
    _replayPending();
  }

  /// Drops back to a no-op item — call when the view is being torn down and
  /// there is briefly nothing to track against.
  void unbind() {
    _items = const [NoOpAyahTrackerItem()];
  }

  /// Replay a stashed pending reveal — call from a post-frame callback after a
  /// relayout that may have just attached a scrollable.
  void retryPending() => _replayPending();

  /// Re-reveal the ayah currently in focus, as an instant
  /// [AyahRevealIntent.resync] — for a rotation, the page-shape index landing,
  /// or a switch between the paginated and continuous views, none of which
  /// change the ayah but all of which move where it sits. A no-op when nothing
  /// is playing and no Subac session is running.
  void redispatch() {
    final focus = _currentFocus();
    if (focus == null) return;
    _dispatch(focus.$1, focus.$2, AyahRevealIntent.resync);
  }

  void dispose() {
    _playbackState.removeListener(_onPlaybackChanged);
    _subac.removeListener(_onSubacChanged);
  }

  // ---- sources ----------------------------------------------------------

  /// True only while recitation is actually sounding (or the brief hop between
  /// two ayahs' files) — the same window `AyahHighlightLayer` paints the
  /// playing wash in. `AudioPlaybackService` keeps reporting the last ayah it
  /// played after a pause or stop, but there is no highlight on it then and
  /// nothing for the tracker to follow: a rotation while paused should relayout
  /// where the reader is, not jump to a verse that is no longer marked.
  bool get _audioActive {
    final state = _playbackState.value.state;
    return state == PlaybackState.playing || state == PlaybackState.preparing;
  }

  void _onPlaybackChanged() {
    if (!_audioActive) return;
    final ayah = _playbackState.value.currentAyah;
    if (ayah == null) return;
    _dispatch(ayah.surah, ayah.ayah, AyahRevealIntent.follow);
  }

  /// The first ayah of a freshly started session is dispatched as a
  /// [AyahRevealIntent.resync], never a [AyahRevealIntent.follow]: a Surah or
  /// Juz' selection is a boundary the session jumps straight to — however far
  /// back that lands, and however far down its own page the verse sits — not
  /// a step on from wherever the reader already was. Every ayah after that
  /// first one is an ordinary [AyahRevealIntent.follow], exactly as before,
  /// so turn-taking within a running session is unchanged.
  void _onSubacChanged() {
    if (!_subac.isActive) {
      _subacWasActive = false;
      return;
    }
    final ayah = _subac.currentAyah;
    if (ayah == null) return;
    final justStarted = !_subacWasActive;
    _subacWasActive = true;
    _dispatch(
      ayah.surah,
      ayah.ayah,
      justStarted ? AyahRevealIntent.resync : AyahRevealIntent.follow,
    );
  }

  /// The ayah currently in focus — the recited one while recitation is
  /// sounding, otherwise Subac's current ayah while one is running. Null once
  /// playback pauses or stops, so a rotation then leaves the reader put.
  (int, int)? _currentFocus() {
    if (_audioActive) {
      final ayah = _playbackState.value.currentAyah;
      if (ayah != null) return (ayah.surah, ayah.ayah);
    }
    if (_subac.isActive && _subac.currentAyah != null) {
      return (_subac.currentAyah!.surah, _subac.currentAyah!.ayah);
    }
    return null;
  }

  // ---- dispatch -------------------------------------------------------

  void _dispatch(int surah, int ayah, AyahRevealIntent intent) {
    final page = _metadata.pageForAyah(surah, ayah);
    for (final item in _items) {
      if (!item.handles(page)) continue;
      final handled = item.reveal(
        page: page,
        surah: surah,
        ayah: ayah,
        intent: intent,
      );
      if (handled) {
        _pending = null;
        return;
      }
    }
    _pending = (surah, ayah);
  }

  void _replayPending() {
    final pending = _pending;
    if (pending == null) return;
    _dispatch(pending.$1, pending.$2, AyahRevealIntent.resync);
  }
}
