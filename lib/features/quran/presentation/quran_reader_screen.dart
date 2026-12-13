import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/mushaf.dart';
import '../../../core/notifications/notification_router.dart';
import '../../../core/platform/phone_call_state.dart';
import '../../../core/platform/turn_cue_player.dart';
import '../../../core/platform/volume_key_navigation.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_transitions.dart';
import '../../../core/theme/mushaf_colors.dart';
import '../../../core/theme/reader_chrome_tokens.dart';
import '../../../core/widgets/app_menu_sheet.dart';
import '../../../core/widgets/draggable_player.dart';
import '../../../core/widgets/speed_dial.dart';
import '../../../l10n/l10n.dart';
import '../../activity/presentation/activity_provider.dart';
import '../../audio/data/audio_download_controller.dart';
import '../../audio/data/playback_state_repository.dart';
import '../../audio/data/quran_audio_handler.dart';
import '../../audio/data/tafsir_playback_controller.dart';
import '../../audio/domain/ayah_position.dart';
import '../../audio/domain/playback_state.dart';
import '../../audio/presentation/audio_download_error_message.dart';
import '../../audio/presentation/widgets/audio_mini_player_bar.dart';
import '../../audio/presentation/widgets/now_playing_top_bar.dart';
import '../../audio/presentation/widgets/reciter_picker_sheet.dart';
import '../../bookmarks/domain/page_bookmark_factory.dart';
import '../../bookmarks/presentation/bookmark_provider.dart';
import '../../hadith/presentation/hadith_screen.dart';
import '../../help/presentation/help_screen.dart';
import '../../hifz/data/hifz_block_repository.dart';
import '../../hifz/data/hifz_controller.dart';
import '../../hifz/data/hifz_ear.dart';
import '../../hifz/data/hifz_model_store.dart';
import '../../hifz/data/hifz_teacher.dart';
import '../../hifz/presentation/widgets/macalin_card.dart';
import '../../notes/presentation/widgets/word_notes_layer.dart';
import '../../prayer_times/presentation/prayer_times_screen.dart';
import '../../reading_progress/presentation/reading_progress_provider.dart';
import '../../sessions/presentation/reading_session_provider.dart';
import '../../sessions/presentation/reading_sessions_screen.dart';
import '../../settings/data/app_settings.dart';
import '../../settings/domain/mushaf_page_type.dart';
import '../../settings/domain/scrolling_mode.dart';
import '../../settings/presentation/reading_preferences_provider.dart';
import '../../settings/presentation/settings_labels.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../settings/presentation/theme_provider.dart';
import '../../subac/data/subac_controller.dart';
import '../../subac/domain/subac_phase.dart';
import '../../subac/domain/subac_range_resolver.dart';
import '../../subac/domain/subac_setup.dart';
import '../../subac/domain/subac_view.dart';
import '../../subac/group/group_subac_controller.dart';
import '../../subac/group/group_subac_reciter.dart';
import '../../subac/group/presentation/group_subac_reader_card.dart';
import '../../subac/presentation/subac_range_download.dart';
import '../../subac/presentation/widgets/subac_turn_banner.dart';
import '../../tasmee/data/tasmee_controller.dart';
import '../../tasmee/presentation/widgets/tasmee_card.dart';
import '../../tools/presentation/adawaat_screen.dart';
import '../../tools/presentation/tools_screen.dart';
import '../../translation/domain/reader_content_mode.dart';
import '../../translation/presentation/translation_provider.dart';
import '../../translation/presentation/translation_view.dart';
import '../data/mushaf_page_store.dart';
import '../domain/ayah.dart';
import '../domain/page_layout.dart';
import '../domain/quran_metadata_repository.dart';
import '../domain/quran_section.dart';
import '../domain/reading_segments.dart';
import 'quran_labels.dart';
import 'tracking/ayah_tracker_item.dart';
import 'tracking/ayah_tracker_presenter.dart';
import 'tracking/scrollable_ayah_tracker_item.dart';
import 'tracking/single_page_ayah_tracker_item.dart';
import 'widgets/ayah_highlight_layer.dart';
import 'widgets/go_to_page_dialog.dart';
import 'widgets/immersive_quick_actions.dart';
import 'widgets/mushaf_page_surface.dart';
import 'widgets/quran_page_image.dart';
import 'widgets/quran_page_metadata.dart';
import 'widgets/quran_search_results.dart';
import 'widgets/reader_bottom_nav.dart';
import 'widgets/reader_chrome_controller.dart';
import 'widgets/reader_index_sheet.dart';
import 'widgets/reader_section_badge.dart';
import 'widgets/reader_top_bar.dart';

/// Full-screen Mushaf reader with right-to-left page turning.
///
/// The page *sequence* is never reversed — index `i` always renders page
/// `i + 1`, so the Mushaf still runs 1 → 604. Only the reading direction is
/// flipped (`reverse: true`), placing page 1 at the right edge so dragging
/// right advances, as when turning the leaf of a physical Mushaf.
///
/// ### Rotation
/// Nothing here is re-derived when the device turns. Every piece of the reader's
/// place is already held in a form that does not depend on the shape of the
/// window it was measured in:
///
///  * the page, as an index the [PageController] itself carries across a
///    viewport change;
///  * the position within that page, as a fraction of the page rather than a
///    pixel offset — see [MushafPagePosition];
///  * the zoom, as a multiple of the window's width rather than an absolute size.
///
/// So a rotation is a plain relayout: this [State] survives it, and the first
/// frame in the new orientation is already correct. There is no post-rotation
/// correction to be seen happening, which is what would read as a jump.
class QuranReaderScreen extends StatefulWidget {
  final int initialPage;

  /// When set, a Subac session over this range starts the moment the reader
  /// is ready — how the standalone Subac tool's setup wizard
  /// (`SubacSetupScreen`) hands off into a fresh reading session, rather than
  /// the reader resolving one itself against wherever it already was (see
  /// `_toggleSubacFromNav`). Null for every ordinary reader launch.
  final SubacSetup? initialSubacSetup;

  /// When set, the page follows this group Subac instead of a solo one: its
  /// curtain, its words and its turn card, with this phone's ear listening
  /// on its turns (see [GroupSubacReciter]). Owned by the session screen
  /// that opened the reader, which outlives it.
  final GroupSubacController? groupSubac;

  const QuranReaderScreen({
    super.key,
    required this.initialPage,
    this.initialSubacSetup,
    this.groupSubac,
  });

  @override
  State<QuranReaderScreen> createState() => _QuranReaderScreenState();
}

/// The speed multipliers Auto Scroll's pace can be at, picked via the edge
/// double tap (see [_increaseAutoScrollSpeed] / [_decreaseAutoScrollSpeed]).
/// Independent of recitation's own speed (see
/// `PlaybackStateRepository.setSpeed`) — this only paces how fast the page
/// travels, not the voice reading it, so a reader can slow the page down to
/// keep up without pitching-down the recitation, or race ahead of it to
/// skim. [x1] is the original baseline pace Auto Scroll always travelled at
/// before speed was ever adjustable — 90 seconds to cross one page — so a
/// session opened without touching the speed control reads exactly as it
/// always did; every other stop crosses the same page in
/// `90 / multiplier` seconds.
enum _AutoScrollSpeed {
  x0_5(0.5),
  x0_75(0.75),
  x1(1.0),
  x1_25(1.25),
  x1_5(1.5),
  x2(2.0);

  /// This stop's own multiplier of Auto Scroll's baseline pace — also what
  /// is persisted (see `ReadingPreferencesRepository.setAutoScrollSpeed`) and
  /// matched back against on the way in, via [fromMultiplier].
  final double multiplier;

  const _AutoScrollSpeed(this.multiplier);

  /// How long Auto Scroll takes to cross the height of one page (its margin
  /// and the gap after it) at this speed.
  Duration get secondsPerPage =>
      Duration(milliseconds: (90000 / multiplier).round());

  /// One stop up, clamped at [x2] rather than wrapping past it: a control
  /// asked to speed up further than the fastest stop has nowhere sensible to
  /// go but stay there, not around to the slowest one.
  _AutoScrollSpeed get faster {
    final index = values.indexOf(this);
    return index == values.length - 1 ? this : values[index + 1];
  }

  /// One stop down, clamped at [x0_5] rather than wrapping past it — the
  /// mirror of [faster].
  _AutoScrollSpeed get slower {
    final index = values.indexOf(this);
    return index == 0 ? this : values[index - 1];
  }

  /// The stop closest to a persisted or otherwise arbitrary [multiplier] —
  /// so a value saved by one build reads sensibly even if the set of stops
  /// changes under it later, rather than always falling back to [x1].
  static _AutoScrollSpeed fromMultiplier(double multiplier) {
    var closest = x1;
    var closestDistance = (x1.multiplier - multiplier).abs();
    for (final speed in values) {
      final distance = (speed.multiplier - multiplier).abs();
      if (distance < closestDistance) {
        closest = speed;
        closestDistance = distance;
      }
    }
    return closest;
  }
}

/// The direction a double tap on one of Auto Scroll's edge strips was read
/// as — shown back to the reader as a brief arrow so an otherwise invisible
/// tap zone (see [QuranReaderScreen._tapZoneWidth]) still confirms which side
/// it landed on. Purely a display concern: the speed change itself already
/// happened by the time this is set — see
/// [_QuranReaderScreenState._flashDoubleTapArrow].
enum _DoubleTapDirection { left, right }

/// Why an Auto Scroll session stopped moving — what [_pauseAutoScroll] is
/// being told, and what the reader is shown for it.
///
/// [reader] is a pause the reader asked for (a tap on the middle of the page,
/// a hold on the list) and says nothing; the other two are the session running
/// out of Mushaf to travel, and are worth saying — a session that simply stops
/// looks like a fault, where one that says why is an ending.
enum _AutoScrollStop { reader, endOfSegment, endOfMushaf }

/// The ticker feeds Auto Scroll's own drive, and a second controller — see
/// [_QuranReaderScreenState._doubleTapArrowController] — animates the
/// double-tap direction arrow, so this needs more than one ticker to vend.
class _QuranReaderScreenState extends State<QuranReaderScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  /// Width of the invisible edge zones that advance/rewind on tap.
  static const double _tapZoneWidth = 72;

  /// Recreated, not just moved, at the start and end of every Auto Scroll
  /// session — see [_beginAutoScrollSession] and [_endAutoScrollSession] —
  /// so the paginated view it drives is always laid out on its very first
  /// frame at the exact page the reader left it on, with no jump-after-mount
  /// to be seen correcting it.
  late PageController _pageController;
  late int _currentPage;

  /// Whether the audio mini player is showing, above the nav bar — toggled
  /// by the headphone quick action. Pure UI state: the reciter it names and
  /// whether it's playing both come straight from watching
  /// [PlaybackStateRepository] inside [AudioMiniPlayerBar] itself, so there
  /// is nothing to duplicate here.
  ///
  /// Also follows the session itself — see [_syncPlayerWithSession]: up
  /// whenever audio is playing or paused (however it was started, and when
  /// the reader is rebuilt with a session already running), put away when it
  /// stops.
  bool _isPlayerVisible = false;

  /// [_isSessionLive] as of the last [_syncPlayerWithSession], so the player
  /// is only shown or hidden as a session starts or ends — never against a
  /// reader who closed it, or opened it ahead of a download.
  bool _wasSessionLive = false;

  /// The Tafsiir session, watched for its end — between two ayahs it reads
  /// stopped on [_playbackState] while it carries on.
  TafsirPlaybackController? _tafsirListenedTo;

  /// Recitation playing, preparing or paused, or a Tafsiir session running.
  bool get _isSessionLive =>
      _playbackState.value.state != PlaybackState.stopped ||
      (_tafsirListenedTo?.isActive ?? false);

  void _syncPlayerWithSession() {
    if (!mounted) return;
    final live = _isSessionLive;
    if (live == _wasSessionLive) return;
    _wasSessionLive = live;
    if (live != _isPlayerVisible) setState(() => _isPlayerVisible = live);
  }

  /// What the headphone quick action calls: show the mini player and start
  /// the page on screen right away, from its own first ayah — downloading
  /// it first (for whichever reciter is currently selected) if it isn't on
  /// disk yet, or playing at once if it already is. Shares
  /// [AudioDownloadController.playCurrentPage] with the mini player's own
  /// Play button, so both ever download and gate playback the same way, and
  /// [AudioDownloadController.progress] already shows on that Play button
  /// as a loading indicator while this runs.
  Future<void> _startPlayingCurrentPage() async {
    // Not on the phone yet: pick the reciter first, then download only his.
    if (context.read<AudioDownloadController>().needsDownloadForPage(
      _currentPage,
    )) {
      if (!await ReciterPickerSheet.pickBeforeDownload(context)) return;
      if (!mounted) return;
    }
    setState(() => _isPlayerVisible = true);
    try {
      await context.read<AudioDownloadController>().playCurrentPage(
        _currentPage,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(audioDownloadErrorMessage(context.l10n, error))),
      );
    }
  }

  /// What the headphone quick action calls: one menu for every way to listen
  /// or recite. Tilawa is the headphone's own old tap
  /// ([_startPlayingCurrentPage]); the rest are the ayah action sheet's
  /// tiles, run by this page's [AyahHighlightLayer] from its first ayah — see
  /// [AyahHighlightLayerState.runPageAction] — so each opens and works just
  /// as it does from a held ayah.
  void _openListenMenu() {
    final l10n = context.l10n;
    void run(AyahPageAction action) =>
        _ayahLayerKeys[_currentPage]?.currentState?.runPageAction(action);
    unawaited(
      showAppMenu(
        context,
        sectionsBuilder: (_) => [
          AppMenuSection(
            entries: [
              AppMenuEntry(
                icon: FlutterRemix.play_circle_line,
                svgGlyph: 'assets/ayah-actions/tilawa',
                label: l10n.ayahActionTilawa,
                onSelected: () => unawaited(_startPlayingCurrentPage()),
              ),
              AppMenuEntry(
                icon: FlutterRemix.book_open_line,
                svgGlyph: 'assets/ayah-actions/tafsir',
                label: l10n.ayahActionTafsir,
                onSelected: () => run(AyahPageAction.tafsir),
              ),
              AppMenuEntry(
                icon: FlutterRemix.translate_2,
                svgGlyph: 'assets/ayah-actions/tarjuma',
                label: l10n.ayahActionTarjuma,
                onSelected: () => run(AyahPageAction.tarjuma),
              ),
            ],
          ),
          AppMenuSection(
            entries: [
              AppMenuEntry(
                icon: FlutterRemix.swap_line,
                svgGlyph: 'assets/ayah-actions/subac',
                label: l10n.subacName,
                onSelected: () => run(AyahPageAction.subac),
              ),
              AppMenuEntry(
                icon: FlutterRemix.voice_recognition_line,
                svgGlyph: 'assets/ayah-actions/macalin',
                label: l10n.ayahActionHifz,
                onSelected: () => run(AyahPageAction.macalin),
              ),
              AppMenuEntry(
                icon: FlutterRemix.user_voice_line,
                svgGlyph: 'assets/ayah-actions/memorization',
                label: l10n.tasmeeName,
                onSelected: () => run(AyahPageAction.memorization),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// What the ayah action sheet's Listen button calls, the moment it is
  /// pressed — see [AyahHighlightLayer.onAyahPlayRequested]. Surfaces
  /// [AudioMiniPlayerBar] exactly like the headphone quick action does
  /// ([_startPlayingCurrentPage]), so playing one held ayah looks the same as
  /// starting playback from anywhere else in the reader, rather than
  /// toggling playback state with no visible player to show for it. Never
  /// hides it — only [AudioMiniPlayerBar.onClose] does that.
  void _showPlayerForAyahAction() {
    // Up now, on the tap itself — the player rides the chrome, and waiting for
    // playback to bring the chrome up would leave nothing on screen for as
    // long as a Tafsiir download takes.
    _chrome.show();
    if (_isPlayerVisible) return;
    setState(() => _isPlayerVisible = true);
  }

  /// The counterpart to [_showPlayerForAyahAction], for when the audio that
  /// surfaced the player could not start — see
  /// [AyahHighlightLayer.onAyahPlayFailed]. Puts the player away unless
  /// something is actually playing, so a failed Tafsiir leaves only its
  /// message on screen, not controls with nothing to control.
  void _hidePlayerAfterFailedStart() {
    if (!mounted || !_isPlayerVisible || _isAudioActivelyPlaying) return;
    setState(() => _isPlayerVisible = false);
  }

  // ---- Auto Scroll -----------------------------------------------------
  //
  // One feature, entered only through the Auto Scroll button: a vertical list
  // of all 604 pages, driven automatically at a set pace, in place of the
  // leaf turned one at a time. There is no way into this view other than the
  // button, and no independent "continuous scrolling" switch — starting a
  // session and showing the list are the same act, and so is ending one and
  // returning to the paginated view. Reader-local rather than persisted:
  // defaulting off, so a reader who never touches the button sees exactly the
  // reading experience this screen always had.

  /// The session's own list controller. Recreated at the start of every
  /// session — see [_beginAutoScrollSession] — seeded at the exact page the
  /// reader was already reading, so the list is laid out there on its very
  /// first frame rather than mounting somewhere stale and being jumped from
  /// after. [_pageController] is the paginated view's own equivalent, and
  /// the two are never both attached to a mounted Scrollable at once.
  late ScrollController _continuousScrollController;

  /// Whether Auto Scroll's own view — the continuous list — is on screen at
  /// all, in place of the paginated leaf-by-leaf view. True for the whole of
  /// a session, including while [_isAutoScrolling] is false because the
  /// reader has paused it: pausing is a tap on the middle of the page, not a
  /// way out of the view, so this only ever flips with the Auto Scroll
  /// button itself. See [_toggleAutoScroll].
  bool _autoScrollViewActive = false;

  /// How far into [_currentPage] the continuous list is sitting, 0 -> 1, held
  /// independently of pixels for the same reason [MushafPagePosition] is: a
  /// rotation changes what a pixel means, not what a fraction means, so the
  /// fraction is what a refit is computed from.
  double _continuousPageFraction = 0;

  /// The height one item was last laid out at. Null until the first layout;
  /// compared against on every later one so a genuine change of shape — a
  /// rotation — can be told apart from a rebuild that changed nothing.
  double? _continuousItemExtent;

  /// Drives Auto Scroll's travel through the list.
  ///
  /// There is no paginated equivalent — the list itself is the one thing an
  /// automatic session can travel along without anywhere to stop, so a
  /// session here never dwells on a page and never turns a leaf, it simply
  /// keeps the list moving until the reader pauses it, or it runs out of
  /// Mushaf.
  ///
  /// Unbounded, and its value *is* the continuous list's target scroll
  /// offset in pixels — [_onAutoScrollTick] mirrors it onto
  /// [_continuousScrollController] every frame it moves. Driving a second
  /// controller like this, rather than calling `animateTo` on the
  /// [ScrollController] the reader can also drag, is what keeps starting,
  /// pausing and holding for a manual drag a matter of one synchronous
  /// `stop()`/`animateTo()` call each: a real drag takes over the
  /// [ScrollController] on its own the instant it begins, but it never
  /// touches this ticker, so nothing here has to race a `Future` to notice
  /// that a leg was interrupted the way driving the real controller's own
  /// animation directly would.
  late final AnimationController _autoScrollTicker;

  /// Drives the double-tap direction arrow's fade in and out — see
  /// [_flashDoubleTapArrow]. A separate controller from [_autoScrollTicker]
  /// rather than reusing it: the two animate unrelated things on unrelated
  /// schedules, and the ticker's own value is read as a scroll offset
  /// elsewhere, which a shared controller would corrupt.
  late final AnimationController _doubleTapArrowController;

  /// Whether the ticker is actively moving right now, as against
  /// [_autoScrollViewActive] simply being on screen: a session the reader has
  /// paused (a tap on the middle of the page) has this false while that stays
  /// true, so the list sits still but ready to resume from exactly where it
  /// was left.
  bool _isAutoScrolling = false;

  /// The speed Auto Scroll travels at — see [_AutoScrollSpeed] — set by a
  /// double tap on either side of the page, through
  /// [_increaseAutoScrollSpeed] and [_decreaseAutoScrollSpeed]. Persisted
  /// through `ReadingPreferencesRepository.setAutoScrollSpeed` (see
  /// [_setAutoScrollSpeed]) and seeded back from it in
  /// [didChangeDependencies], so a session opens at whatever pace the reader
  /// last left it on rather than a fixed baseline.
  _AutoScrollSpeed _autoScrollSpeed = _AutoScrollSpeed.x1;

  /// The side a double tap was last read as landing on, and how long ago —
  /// see [_flashDoubleTapArrow]. Null once the arrow has finished fading and
  /// between sessions.
  _DoubleTapDirection? _doubleTapArrowSide;

  Timer? _doubleTapArrowHideTimer;

  /// True while the reader's own hand is on the continuous list — the same
  /// thing a finger on a paginated page always did: their drag owns the
  /// position until they let go, and Auto Scroll waits rather than fighting
  /// them for it.
  bool _autoScrollHeld = false;

  /// The page a touch-and-hold most recently selected an ayah on, inside
  /// Auto Scroll's continuous view — null while nothing is selected there.
  ///
  /// Tracked here, unlike the paginated view (where a plain tap always
  /// lands on the same page a selection was made on, so [_ayahLayerKeyFor]
  /// alone is enough), because Auto Scroll's whole Mushaf sits in one
  /// shared scrollable: a tap anywhere in it has to know *which* page's
  /// selection to clear before it can fall back to its own job of
  /// pausing or resuming the session. Always re-checked against
  /// [AyahHighlightLayerState.hasSelection] before being trusted — see
  /// [_onContinuousTapUp] — since a toolbar action (bookmarking) can clear
  /// the selection out from under this without going through here.
  int? _continuousSelectedPage;

  /// The one thing every piece of the reader's chrome reads: is it in frame?
  ///
  /// Top bar, bottom navigation bar and reciter bar are three widgets at two
  /// edges of the screen, and they are one piece of furniture — a full-bleed
  /// page with the chrome sliding over it, brought back by a tap or by
  /// scrolling back up the Mushaf, and taken away again by the next tap, or
  /// by scrolling on down. No longer on its own after a countdown: once
  /// brought back, the chrome stays up until the reader explicitly puts it
  /// away, the same tap that revealed it. Owning the scroll-direction
  /// threshold itself is what keeps the three in step; see
  /// [_toggleImmersiveBars] and [_holdChromeOpenIfBusy].
  final ReaderChromeController _chrome = ReaderChromeController();

  // ---- inline search --------------------------------------------------

  /// True while the top bar's search pill is a focused field rather than a
  /// label — see [_activateSearch].
  bool _searchActive = false;
  final TextEditingController _searchField = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  Timer? _searchDebounce;

  /// Guards against a slow query for an old string landing after a fast one
  /// for the string the reader has since typed.
  int _searchToken = 0;
  List<Ayah> _searchResults = const [];
  bool _isSearching = false;

  /// Read-only view of [_chrome] for the many call sites that only ask.
  bool get _isTopBarVisible => _chrome.visible;

  /// The reader's place inside each page that is currently mounted, kept here
  /// rather than inside the page so that a rotation cannot lose it.
  ///
  /// Only the page on screen ever holds a position other than its top: the
  /// others are returned to it once the Mushaf has settled, so a leaf turned in
  /// either direction always opens at the beginning of the page and no page can
  /// be part-skipped. See [_settleIdlePages].
  final Map<int, MushafPagePosition> _positions = <int, MushafPagePosition>{};

  /// One key per mounted page, reaching into its own [AyahHighlightLayer] so
  /// a long press — [MushafPageSurface]'s in the paginated view,
  /// [_handleContinuousLongPressAt]'s own detector in Auto Scroll's — can be
  /// handed straight to the page it landed on. See [_ayahLayerKeyFor].
  /// Selection itself lives in that layer, not here; this map exists only to
  /// address it.
  final Map<int, GlobalKey<AyahHighlightLayerState>> _ayahLayerKeys =
      <int, GlobalKey<AyahHighlightLayerState>>{};

  /// Whether an ayah is selected in the paginated view, its floating action
  /// toolbar showing over the page. The toolbar can sit over the left edge
  /// strip, so the edge tap zones (and the true-edge gap catchers) stand
  /// down for as long as this holds — otherwise a tap on the toolbar's Play
  /// button would turn the page as well. Set from
  /// [AyahHighlightLayer.onSelectionChanged] on the paginated view's own
  /// pages; Auto Scroll's continuous view tracks its selection separately
  /// (see [_syncAutoScrollHold]) and has no edge zones of this kind at all.
  bool _ayahSelectionActive = false;

  /// The zoom the reader has pinched to, shared by every page so the Mushaf is
  /// read at one size throughout. Null until they pinch: until then each shape
  /// of window takes its own default — see [MushafPageSurface].
  final ValueNotifier<double?> _zoom = ValueNotifier<double?>(null);

  /// Whether the window is currently wider than it is tall. Tracked so a
  /// rotation can be told apart from a rebuild that changed nothing — see
  /// [didChangeDependencies].
  bool _isLandscape = false;

  /// Captured while the element is still active: looking an ancestor up from
  /// dispose() is unsafe, so the reference is saved ahead of time.
  ReadingProgressProvider? _readingProgress;

  /// Same reason as [_readingProgress] — also used by every place the page
  /// number changes, not only [dispose], so it saves a `context.read` there
  /// too.
  ReadingSessionProvider? _readingSessions;

  /// Resolves [_currentPage] to a Surah/Ayah for the active session's
  /// position — cached for the same reason as [_readingProgress].
  QuranMetadataRepository? _quranMetadata;

  /// Where a page's shape comes from, and where its render comes from.
  ///
  /// Read here rather than at each use because the geometry below is worked
  /// out in places that have no [BuildContext] to hand — a scroll callback, a
  /// ticker — and because a page's shape is asked for once per built item.
  late MushafPageStore _pageStore;

  /// Whether the very first prefetch — around the page the reader opened the
  /// Mushaf on — has already been kicked off. Every later one rides
  /// [_onPageChanged] or [_onContinuousScrollChanged] instead, which is why
  /// this only ever needs to fire once, from [didChangeDependencies].
  bool _initialPrefetchScheduled = false;

  /// How many pages on each side of the current one [_prefetchAround] keeps
  /// pre-rendered — far enough that a reader flipping steadily forward or
  /// back always finds the next several leaves already decoded rather than
  /// mid-render. `MushafPageStore._memoryCacheSize` is sized to hold this
  /// whole window (plus the current page) at once, so prefetching a neighbour
  /// never evicts another page still inside it.
  static const int _prefetchRadius = 5;

  /// Renders every page up to [_prefetchRadius] pages either side of
  /// [pageNumber] into [MushafPageStore]'s cache, nearest first — fire and
  /// forget, from wherever the reader's current page just became
  /// [pageNumber]. [MushafPageStore.render] already shares an in-flight
  /// render and skips a page already in memory, so calling this on every
  /// page change costs nothing beyond whatever neighbours are still
  /// genuinely missing.
  ///
  /// A prefetch failure is silently dropped — nothing is on screen waiting on
  /// it yet — rather than surfaced anywhere: [QuranPageImage] repeats this
  /// exact same request, with its own error state and Retry action, the
  /// moment the reader actually turns to that page.
  void _prefetchAround(int pageNumber) {
    for (var distance = 1; distance <= _prefetchRadius; distance++) {
      for (final neighbor in [pageNumber - distance, pageNumber + distance]) {
        if (neighbor < Mushaf.firstPage || neighbor > Mushaf.lastPage) {
          continue;
        }
        _pageStore.render(neighbor).ignore();
      }
    }
  }

  /// Where the currently-playing ayah comes from — see [_onPlaybackChanged].
  /// Tracked so a `Provider` handing out a different instance across rebuilds
  /// does not leave this reader listening to a stale one.
  PlaybackStateRepository? _playbackStateListenedTo;

  // ---- scrolling mode --------------------------------------------------

  /// The reader's own copy of [ReadingPreferencesProvider.scrollingMode], held
  /// so [_onReadingPreferencesChanged] can tell a real change of unit apart
  /// from any other preference on the same provider firing.
  ScrollingMode? _scrollingMode;

  /// The provider the mode is being watched on — re-pointed rather than
  /// re-subscribed blindly, the same as [_playbackStateListenedTo].
  ReadingPreferencesProvider? _readingPreferencesListenedTo;

  /// The Mushaf cut into [_scrollingMode]'s own unit — rebuilt only when the
  /// mode itself changes, since the cut is a pure function of the mode and the
  /// metadata, and Auto Scroll would otherwise rebuild 240 Maqra' every time
  /// it re-aimed its ticker.
  ReadingSegments _segments = ReadingSegments.none;

  /// The unit an Auto Scroll session is currently travelling through, and so
  /// the one whose last page it will stop on.
  ///
  /// Pinned rather than re-derived from [_currentPage] on every tick, because
  /// neighbouring units of some kinds *share* a page — Jalad Jumca ends on
  /// page 88 and Jalad Sabti opens on it — and on that shared page
  /// [ReadingSegments.containing] answers with the unit that opens there. A
  /// session reading out the end of Jumca would then be handed Sabti's far
  /// end as its limit and sail straight past the boundary it exists to stop
  /// at. Re-resolved (see [_resolveAutoScrollSegment]) only once the reader
  /// is genuinely outside it.
  ReadingSegment? _autoScrollSegment;

  /// The unit Auto Scroll has just read to the end of — non-null only while
  /// the "Next …" button is standing on screen offering the one after it.
  /// Cleared the moment the session moves again, however it was moved.
  ReadingSegment? _finishedSegment;

  /// A unit whose end the reader has unlocked with the "Next …" button: its
  /// last page no longer holds a swipe, so the reader carries on into the
  /// next unit with their own swipe rather than being moved there.
  ReadingSegment? _unlockedSegment;

  /// Whether the standing "Next …" offer in Auto Scroll's view was raised by
  /// the reader's own drag reaching the unit's end while the session was
  /// paused, rather than by the ticker reading it out. Tapping it then
  /// carries them into the next unit without restarting a session they had
  /// themselves stopped.
  bool _offerRaisedByHand = false;

  /// Where the reader has dragged the "Next …" button to, top-left in the
  /// body's own coordinates — null until they first move it, when it floats
  /// bottom-centre. Kept for as long as the reader is open.
  Offset? _nextButtonPosition;

  late PlaybackStateRepository _playbackState;

  /// The reader's own Subac (alternating recitation) session controller —
  /// created here rather than app-wide because Subac is a reading activity
  /// that ends when the reader is closed. Provided to this screen's subtree
  /// (see [build]) so [AyahHighlightLayer] can watch it — and the reciter
  /// bar, temporarily out of the tree (see the TODO on `_body`'s Stack).
  /// Created once, on the first [didChangeDependencies].
  SubacController? _subac;

  /// This phone's ear in [QuranReaderScreen.groupSubac], when there is one.
  GroupSubacReciter? _groupReciter;

  /// The Subac the page shows: the group one when there is one.
  SubacView get _subacView => widget.groupSubac ?? _subac!;

  /// The reader's own Hifz (teacher-led recite-and-check) lesson — like
  /// [_subac], a reading activity that lives and ends with this screen, and
  /// is provided to its subtree so [AyahHighlightLayer] can mark words.
  HifzController? _hifz;

  /// The reader's own Tasmee' (recite-from-memory) session — like [_hifz],
  /// it runs on the page and is provided to its subtree for the curtain and
  /// the word marks.
  TasmeeController? _tasmee;

  /// Where [_onTasmeeChanged] last followed the session to.
  AyahPosition? _tasmeeFollowed;

  /// The mic and speech model Subac, Macalin and Tasmee' share; disposed
  /// after all three.
  HifzEar? _ear;

  /// The deferred speech-model warm-up and download — see where each is set.
  Timer? _earWarmUpTimer;
  Timer? _modelPrefetchTimer;

  /// Routes the ayah in focus — recited, or moved to by a Subac silent phase —
  /// onto the page that shows it, in whichever view (paginated leaf, continuous
  /// list) is up. Created once alongside [_subac], and rebuilt if the app ever
  /// hands this screen a different [PlaybackStateRepository]. See
  /// [AyahTrackerPresenter].
  AyahTrackerPresenter? _tracker;

  /// The paginated view's own tracker item, held so [_onPageChanged] can tell
  /// it a leaf has settled — see [SinglePageAyahTrackerItem.onPageSettled].
  SinglePageAyahTrackerItem? _singlePageItem;

  /// So the "Subac complete" toast and auto-exit fire exactly once per
  /// session, not on every rebuild while the completed session lingers.
  bool _subacCompletionHandled = false;

  /// Set once [widget.initialSubacSetup] has been handed to [_subac] — a
  /// screen launched by [SubacSetupScreen] only ever wants that session
  /// started the one time it opens, never re-started on a later rebuild.
  bool _initialSubacStarted = false;

  // ---- phone-call interruption -------------------------------------------
  //
  // A phone call arriving mid-session must freeze exactly what is on screen —
  // recitation audio, Auto Scroll's travel, a running Subac turn. Plain
  // recitation and tafsir are resumed by `QuranAudioHandler` when the call
  // ends; a Subac session, a lesson and Auto Scroll stay frozen until the
  // reader deliberately resumes them.

  /// Fires on an incoming call (or any other app taking audio focus). The
  /// focus is held from the first ayah played until the app exits — pausing
  /// does not give it back — so a silent Subac countdown between two recited
  /// turns is interrupted too. Plain recitation and tafsir are also paused by
  /// `QuranAudioHandler`, which hears the same event with no screen open.
  StreamSubscription<AudioInterruptionEvent>? _callInterruptionSub;

  Future<void> _listenForCallInterruptions() async {
    try {
      final session = await AudioSession.instance;
      _callInterruptionSub = PhoneCallState.interruptions(session).listen((
        event,
      ) {
        if (event.begin) _pauseForPhoneCall();
      });
    } catch (_) {
      // Best-effort — `QuranAudioHandler` still pauses the audio itself.
    }
  }

  /// Freezes every reading activity this screen drives, exactly where it
  /// stands, and leaves it to the reader to resume by hand — see the section
  /// doc above. Safe to call more than once: every branch is already a no-op
  /// once its activity is paused (or was never running).
  void _pauseForPhoneCall() {
    if (!mounted) return;
    final subac = _subac;
    if (subac != null && subac.isActive) {
      // Subac owns pausing its own audio/timer phases correctly — going
      // through it, rather than pausing [_playbackState] directly, is what
      // keeps its `isPaused` flag (and so its own resume button) in sync.
      // Not when the "call" is Subac's own mic taking audio focus.
      // A Subac session stays paused after the call — its own resume button
      // picks it up — so the handler must not resume the audio under it.
      if (!subac.ownsMic) {
        QuranAudioHandler.keepPausedAfterInterruption();
        unawaited(subac.pause());
      }
    } else {
      unawaited(_playbackState.pause());
    }
    // A lesson cannot sensibly pause mid-turn (the mic would hear the call):
    // it stops, and the reader starts it again when they are ready. Not when
    // the "call" is the lesson's own microphone taking audio focus, which
    // reaches here as an interruption too.
    final hifz = _hifz;
    if (hifz != null && hifz.isActive && !hifz.ownsMic) {
      QuranAudioHandler.keepPausedAfterInterruption();
      unawaited(hifz.stop());
    }
    // Tasmee' too stops rather than pauses mid-try; not over its own mic.
    final tasmee = _tasmee;
    if (tasmee != null && tasmee.isActive && !tasmee.ownsMic) {
      QuranAudioHandler.keepPausedAfterInterruption();
      unawaited(tasmee.stop());
    }
    if (_isAutoScrolling) _pauseAutoScroll();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Not [AppLifecycleState.inactive]: that is only a lost window focus —
    // the quick-settings panel pulled down (to switch on auto-rotate, say),
    // a system dialog, the rotation prompt — with the reader still on
    // screen, and it must not cut off recitation or tafsir.
    //
    // Nor paused/hidden: leaving the app, locking the phone or switching to
    // another app is exactly when recitation and tafsir are meant to keep
    // going — they live in the app-wide `QuranAudioHandler`, behind the
    // system media notification, not in this screen. A real call is still
    // caught: it takes audio focus, which the interruption stream above (and
    // the handler itself) pause on. All that stops here is Auto Scroll's
    // constant-pace travel, a purely visual activity with no one watching —
    // and only when recitation is not what is driving it.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (_isAutoScrolling && !_isAudioActivelyPlaying) _pauseAutoScroll();
    }
    // Back from the notification (or any other way in): the page may have
    // fallen behind while no frames were drawn, so bring the ayah actually
    // sounding back on screen at once rather than on the next position tick.
    if (state == AppLifecycleState.resumed) _tracker?.redispatch();
  }

  /// The platform's own low-memory signal — `onTrimMemory`/`onLowMemory` on
  /// Android, `didReceiveMemoryWarning` on iOS — arriving with nothing this
  /// screen asked for. [MushafPageStore.trimMemory] drops every rendered
  /// page bitmap it is holding for a *future* build; whatever leaf is on
  /// screen right now keeps painting from its own already-held image
  /// regardless (see that method's doc), so this cannot blank the page the
  /// reader is looking at — it only gives back the rest of the prefetch
  /// window, which [_prefetchAround] simply refills as the reader keeps
  /// turning pages.
  @override
  void didHaveMemoryPressure() {
    _pageStore.trimMemory();
  }

  // ---- Translation Mode ------------------------------------------------
  //
  // A reader-local view mode, mutually exclusive with Auto Scroll and Subac:
  // the rasterized Mushaf is swapped for a continuous verse-by-verse
  // Arabic + translation list (see [TranslationView]). Toggled by the app
  // bar's translate / Quran icons, and seeded once from the persisted
  // [TranslationProvider.mode] so reopening the reader lands in the same mode.

  bool _translationViewActive = false;

  /// So the persisted mode is read exactly once, on the first
  /// [didChangeDependencies].
  bool _translationModeSeeded = false;

  /// EveryAyah playback moved to a different ayah — turns to its page if the
  /// reader is not already on it. Gapped audio makes this exact rather than
  /// inferred: [PlaybackStateRepository.value.currentAyah] only ever changes
  /// the moment `AudioPlaybackService` actually starts that ayah's own file,
  /// never from an estimated position within one — so there is nothing here
  /// to calculate, only to turn to. The highlight itself is
  /// [AyahHighlightLayer]'s own concern, painted straight from the same
  /// value this reads.
  ///
  /// Ignored once playback is [PlaybackState.stopped]: `AudioPlaybackService`
  /// keeps reporting the last ayah it played even after stopping, and a
  /// reader who has since turned elsewhere by hand and then pressed stop
  /// should not be snapped back to it.
  ///
  /// Otherwise this follows the recited ayah unconditionally, in both views
  /// and however the session started (the reciter bar's continuous playback
  /// or a single ayah pressed from its own action toolbar): wherever the
  /// reader is — this page, another page, landscape, Auto Scroll — the view
  /// tracks the one ayah actually sounding, so audio and highlight are never
  /// on different pages. A reader who swipes away by hand mid-ayah is brought
  /// straight back on the next position tick. [PlaybackStatus.followPage] is
  /// still carried on the status for the reciter bar and Subac to read, but
  /// the reader screen no longer gates page-following on it.
  void _onPlaybackChanged() {
    if (!mounted) return;
    final status = _playbackState.value;
    _syncReciterBarWithPlayback(status.state);
    _syncPlayerWithSession();
    // The page-edge zones' own `onDoubleTap` (see
    // [_increaseReadingSpeed]/[_decreaseReadingSpeed]) only exists while
    // [_isAudioActivelyPlaying], read fresh at build time — but nothing
    // else here necessarily rebuilds this widget the moment recitation
    // starts or stops (e.g. the reciter bar was already visible, so
    // [_syncReciterBarWithPlayback] had no `setState` of its own to make).
    // Without this, starting playback would leave the zones evaluated at
    // their stale, pre-playback build and never actually gain the gesture.
    final activelyPlaying = _isAudioActivelyPlaying;
    if (activelyPlaying != _wasAudioActivelyPlaying) {
      _wasAudioActivelyPlaying = activelyPlaying;
      if (_autoScrollViewActive) {
        if (activelyPlaying) {
          // Recitation just started (or resumed from a pause): it is now
          // this scroll's own clock — see [_followPlaybackInAutoScroll] —
          // so the constant-pace ticker stands down rather than continuing
          // to advance on a guessed pace nothing here is still trusting.
          _autoScrollTicker.stop(canceled: false);
        } else if (_continuousScrollController.hasClients) {
          // Recitation just paused or stopped: freeze any creep leg
          // [_followPlaybackInAutoScroll] had in flight exactly where it
          // stands — `jumpTo` its own current position cancels a running
          // `animateTo` the same way it would a ticker leg, so the page
          // does not keep gliding on its own borrowed time after the audio
          // driving it has gone quiet — then back to the ordinary
          // constant-pace ticker from there. A no-op if the reader had also
          // paused the scroll itself — [_resumeAutoScrollTicker] already
          // checks [_isAutoScrolling] on its own.
          _continuousScrollController.jumpTo(
            _continuousScrollController.offset,
          );
          _autoScrollTicker.value = _continuousScrollController.offset;
          // The recitation that a hand-scroll was suspending the follow
          // against has gone quiet — the constant-pace ticker takes the list
          // on from here, so there is nothing left for the suspension to hold.
          _autoScrollFollowSuspended = false;
          _resumeAutoScrollTicker();
        }
      }
      setState(() {});
    }
    // Bringing the recited ayah's page into view — turning the leaf, or gliding
    // Auto Scroll's list — is [_tracker]'s job now: it subscribes to
    // [_playbackState] itself and routes each change to whichever view is up.
    // This handler keeps only the reciter-bar and Auto-Scroll-ticker concerns
    // above.
  }

  /// True while audio is actually sounding (or about to) — the one signal
  /// both [_syncReciterBarWithPlayback] and [_scheduleBarHide] key off of, so
  /// a reader listening to recitation gets the exact same "controls never
  /// fade out from under them" behaviour whether they're in Auto Scroll's
  /// view or the ordinary paginated one.
  bool get _isAudioActivelyPlaying {
    final state = _playbackState.value.state;
    return state == PlaybackState.playing || state == PlaybackState.preparing;
  }

  /// True while audio is downloading and nothing is playing yet — recitation,
  /// Tafsiir or a Subac range. The chrome may not idle out then (see
  /// [initState]): the reader must see the download running. A background
  /// fetch while audio already plays does not count, so playback still hides
  /// the bars as usual.
  bool get _isAudioDownloadPending {
    if (_playbackState.value.state == PlaybackState.playing) return false;
    return context.read<AudioDownloadController>().progress != null ||
        _tafsirListenedTo?.downloadProgress != null ||
        _subacPreparing;
  }

  /// True while a Subac (alternating recitation) session is running. Manual
  /// page navigation stands down for its duration — the edge-tap page turns
  /// and the [PageView]'s own swipe are both locked (see [build]) — because
  /// the session drives the page itself, following its own current ayah
  /// (see [_onSubacChanged]). A hand turn (or a stray edge double tap for
  /// speed that half-registered as a single tap) pulling the page off that
  /// verse read as pages "swapping" on their own. The recitation-speed
  /// double tap on the edges still works. [_onSubacChanged] rebuilds on
  /// every start and stop, so reading this at build time tracks the session
  /// live.
  bool get _subacActive =>
      (_subac?.isActive ?? false) || (widget.groupSubac?.isActive ?? false);

  /// Running, or downloading its range ahead of starting — either way the
  /// Subac pill owns the bottom of the screen.
  bool get _subacBusy =>
      _subacActive ||
      (_subac?.isPreparing ?? false) ||
      widget.groupSubac != null;

  /// Manual page turning (swipe and edge taps) is locked while a Subac session
  /// owns the page — it turns leaves itself to follow the reciter, and a hand
  /// turn would pull the reader off the tracked verse. Programmatic turns are
  /// unaffected.
  bool get _pageTurnLocked => _subacActive || _hifzActive || _tasmeeActive;

  /// True while a Hifz lesson is on (running, paused or finished). The audio
  /// player bar is its controller, and its mic bubble floats above the bar.
  bool get _hifzActive => _hifz?.isActive ?? false;

  /// True while a Tasmee' session is on. Its card takes the player's slot.
  bool get _tasmeeActive => _tasmee?.isActive ?? false;

  /// [_isAudioActivelyPlaying] as of the last time [_onPlaybackChanged]
  /// checked it — compared against on every call so a rebuild is forced the
  /// moment it actually flips, not just whenever some other effect of the
  /// same change happens to call `setState` of its own accord.
  bool _wasAudioActivelyPlaying = false;

  /// Keeps the shared overlay bar on screen for as long as audio is actually
  /// playing — ordinary reading and Auto Scroll's own view alike, both now
  /// riding the one [_isTopBarVisible] flag (see [_bottomBar]) — so a reader
  /// listening to recitation never has its controls fade away out from under
  /// them the way idle reading's timer otherwise fades them. Resumes the
  /// normal timer-driven auto-hide the moment playback stops being
  /// [PlaybackState.playing]/[PlaybackState.preparing], so pausing or
  /// finishing a session still gets the usual behaviour back.
  void _syncReciterBarWithPlayback(PlaybackState state) {
    final keepVisible =
        state == PlaybackState.playing || state == PlaybackState.preparing;

    // Only flags playback now. Visibility is the idle timer's job: pressing
    // play is itself a touch, and this runs several times a second, so a
    // show() here would pin the bars up for the whole recitation.
    _chrome.holdOpen = keepVisible;
  }

  /// How long [_followPlaybackInAutoScroll]'s glide onto a newly-recited ayah
  /// takes — brief enough to feel like keeping pace with the reciter, not a
  /// leaf being turned. The same duration for every ayah, near or far: the
  /// distance is usually just a line or two (the next verse), occasionally a
  /// whole page (a toolbar jump elsewhere in the Mushaf), and a fixed, gentle
  /// glide reads right for both.
  static const Duration _followPlaybackDuration = Duration(milliseconds: 500);

  /// The last (surah, ayah) [_followPlaybackInAutoScroll] aimed the list at —
  /// so it re-aims on a genuine ayah change even when the list is already
  /// roughly right, but does *not* restart its glide on every one of the
  /// several position ticks a second that carry the same ayah.
  (int, int)? _lastFollowedAyah;

  /// True while [_followPlaybackInAutoScroll]'s own `animateTo` glide is in
  /// flight — so a position tick mid-glide does not keep restarting the same
  /// curve, while a *drift* (a rotation, a nudge) still gets corrected once
  /// the glide it is part of has landed.
  bool _autoScrollFollowGliding = false;

  /// True once the reader has scrolled the continuous list somewhere by hand
  /// *while audio is playing* — set on the release of a genuine drag (see
  /// [_onContinuousScrollNotification]), never on a programmatic nudge or a
  /// rotation's refit. While it holds, [_followPlaybackInAutoScroll] leaves
  /// the list exactly where the reader put it rather than gliding back onto
  /// the recited ayah: a reader who scrolls back to re-read, or ahead to
  /// read on, has said plainly where they want to be. It clears when the
  /// recitation catches up to roughly where they are, when they tap the
  /// middle to pause or resume in landscape ([_toggleAutoScrollPause]), when playback
  /// stops, or when the session ends.
  bool _autoScrollFollowSuspended = false;

  /// [_goToPage]'s counterpart for Auto Scroll's continuous list — and,
  /// while a session is actually playing, the *only* thing that moves it at
  /// all (see [_onPlaybackChanged]'s handling of
  /// [_isAudioActivelyPlaying]/[_wasAudioActivelyPlaying], which stands the
  /// constant-pace ticker down for exactly as long as this is the one
  /// driving position instead).
  ///
  /// Its one job is to keep the ayah now sounding *visible* — not to park
  /// every verse at the same spot. As long as that ayah's first line is on
  /// screen with a little reading room below it ([_playingAyahMaxVisible] of
  /// the viewport), the list is left exactly where it is, so an ayah change
  /// no longer jerks the page upward each time. Only when the verse has
  /// slipped too low, or off the top, does the list glide — bringing the
  /// line to rest [_playingAyahTopInset] below the top edge, read from the
  /// ayah's *real* position on its page ([_ayahTopFractionOnPage]) so the
  /// highlight and the scroll can never drift apart. Page geometry missing
  /// (no Mushaf renderer — e.g. under test) falls back to the page's own top.
  ///
  /// Called on every playback tick, not only ayah changes, so a verse that
  /// drifts off — a rotation reshaping its page, a stray nudge — is caught
  /// mid-recitation rather than only at the next ayah. A hand drag still
  /// wins: for its duration ([_autoScrollHeld]), and afterwards while
  /// [_autoScrollFollowSuspended] holds — see [_onContinuousScrollNotification].
  void _followPlaybackInAutoScroll(int surah, int ayah) {
    if (!_continuousScrollController.hasClients) return;
    if (_autoScrollHeld) return;

    final position = _continuousScrollController.position;
    final extent =
        _continuousItemExtent ??
        _continuousLayoutFor(MediaQuery.sizeOf(context)).extent;
    final maxExtent = position.maxScrollExtent;
    final viewport = position.viewportDimension;
    final offset = position.pixels;

    final page = context.read<QuranMetadataRepository>().pageForAyah(
      surah,
      ayah,
    );
    final fraction = _ayahTopFractionOnPage(page, surah, ayah);
    // Where the recited ayah's first line currently sits relative to the top
    // of the viewport, in pixels.
    final ayahTopPx = ((page - 1) * extent) + (fraction ?? 0.0) * extent;
    final relative = ayahTopPx - offset;

    final onScreen =
        relative >= 0 && relative <= viewport * _playingAyahMaxVisible;

    if (_autoScrollFollowSuspended) {
      // The reader has taken the list somewhere by hand mid-recitation. Hold
      // there — in both directions, whether they went back to re-read or
      // ahead to read on — until the recited ayah is comfortably back on
      // screen on its own, then hand control back to the follow.
      if (!onScreen) return;
      _autoScrollFollowSuspended = false;
    }

    final sameAyah = _lastFollowedAyah == (surah, ayah);
    _lastFollowedAyah = (surah, ayah);

    // A genuine ayah change always brings the new verse up near the top edge —
    // wherever it sits on the page, the reader wants to be looking at it. A
    // repeat tick carrying the *same* ayah only corrects a real drift off
    // screen (a rotation reshaping its page, a nudge) and otherwise leaves the
    // list still, so the constant-pace leg the ticker may be running (audio
    // paused) is not cut short.
    if (sameAyah && (onScreen || _autoScrollFollowGliding)) return;

    // Rest the ayah's first line [_playingAyahTopInset] of a page below the
    // top edge, clamped to its own page so a verse near the page top does not
    // aim back up into the previous one.
    final within = fraction == null
        ? 0.0
        : (fraction - _playingAyahTopInset).clamp(0.0, 1.0);
    final target = ((page - 1 + within) * extent).clamp(0.0, maxExtent);
    if ((target - offset).abs() < 0.5) {
      _autoScrollTicker.value = target;
      return;
    }

    _autoScrollFollowGliding = true;
    unawaited(
      _continuousScrollController
          .animateTo(
            target,
            duration: _followPlaybackDuration,
            curve: Curves.easeInOut,
          )
          .whenComplete(() {
            if (!mounted) return;
            _autoScrollFollowGliding = false;
            _autoScrollTicker.value = target;
          }),
    );
  }

  /// A slice of the viewport kept above the recited ayah when
  /// [_followPlaybackInAutoScroll] does re-aim onto it — so the line lands
  /// just inside the top edge rather than flush against it, and a word or two
  /// of the previous ayah stays visible for context.
  static const double _playingAyahTopInset = 0.06;

  /// How far down the viewport, as a 0..1 fraction, the recited ayah's first
  /// line may sit and still count as "visible enough" — inside this band
  /// [_followPlaybackInAutoScroll] leaves the list untouched, so a run of
  /// short verses scrolls once rather than nudging the page up on every one.
  /// Past it the verse is too close to the bottom to read on from, and the
  /// list glides to bring it back up to [_playingAyahTopInset].
  static const double _playingAyahMaxVisible = 0.7;

  /// How far down its page, as a 0..1 fraction of page height, [surah]/[ayah]
  /// begins — the top of its first word box, read straight from the layout
  /// the page image was rendered from. Null when no layout has been fetched
  /// for the page yet (e.g. under test), the layout carries no boxes for that
  /// ayah, or the page has no measured height yet — callers fall back to the
  /// page's own top in that case.
  double? _ayahTopFractionOnPage(int page, int surah, int ayah) {
    // The store's copy goes on memory pressure or out of its small cache
    // during a long session (a Tafsiir lesson runs minutes per ayah); the
    // page's own highlight layer keeps the one it is painting from.
    final PageLayout? layout =
        _pageStore.layoutOf(page) ??
        _ayahLayerKeys[Mushaf.clampPage(page)]?.currentState?.layout;
    if (layout == null || layout.height <= 0) return null;
    int? minY;
    for (final box in layout.wordBboxes) {
      if (box.suraNumber != surah || box.ayahNumber != ayah) continue;
      if (minY == null || box.minY < minY) minY = box.minY;
    }
    if (minY == null) return null;
    return (minY / layout.height).clamp(0.0, 1.0);
  }

  /// The paginated tracker item's within-page reveal: ask [page]'s own surface
  /// to scroll the recited verse into view once it has laid out. In landscape —
  /// where the page is fit to width and taller than the short viewport — this
  /// is what actually brings the highlighted ayah into view; in portrait the
  /// whole page is on screen and the request harmlessly drops itself.
  /// [animate] glides there (verse to verse) rather than jumping (a rotation).
  /// See [MushafPagePosition.requestReveal]. False when the verse's place on
  /// the page is not known yet (no layout in hand), so the tracker tries
  /// again on the next playback tick instead of giving up on this ayah.
  bool _requestRevealOnPage(
    int page,
    int surah,
    int ayah, {
    required bool animate,
  }) {
    final fraction = _ayahTopFractionOnPage(page, surah, ayah);
    if (fraction == null) return false;
    _positionFor(page).requestReveal(fraction, animate: animate);
    return true;
  }

  /// The paginated tracker item's leaf turn. Animated for an ordinary follow;
  /// for a re-sync (a rotation, already a full relayout) an instant
  /// [PageController.jumpToPage], deferred a frame so the new layout is in
  /// place first — an animation racing the relayout reads worse than simply
  /// being there.
  void _turnLeafForTracker(int page, {required bool animate}) {
    if (animate) {
      _goToPage(page);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _autoScrollViewActive || !_pageController.hasClients) {
        return;
      }
      _pageController.jumpToPage(Mushaf.clampPage(page) - 1);
    });
  }

  /// The continuous (Auto Scroll) tracker item's reveal: glide the list so the
  /// recited verse is comfortably in view. [fresh] drops the "already followed
  /// this ayah" glide guard first, for a re-sync where the same verse now sits
  /// at a different offset (a rotation, the page-shape index landing). The
  /// glide itself is [_followPlaybackInAutoScroll], unchanged.
  void _revealAyahInList(int surah, int ayah, {required bool fresh}) {
    if (fresh) _lastFollowedAyah = null;
    _followPlaybackInAutoScroll(surah, ayah);
  }

  /// The chrome moved itself — its countdown ran out, or a scroll crossed the
  /// direction threshold — so the bars need repainting at their new offset.
  ///
  /// The controller owns *when* the chrome moves; this screen owns the frame.
  /// Without this subscription the timer and the scroll threshold would flip
  /// the flag with nothing listening, and the bars would only ever move when
  /// some unrelated `setState` happened to rebuild them.
  void _onChromeChanged() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _chrome.addListener(_onChromeChanged);
    // A tapped notification opens its own section — see [NotificationRouter].
    // A cold-start tap is already pending by the time the reader exists.
    NotificationRouter.instance.pending.addListener(_openNotificationTarget);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _openNotificationTarget(),
    );
    // Bars fade after 5s idle; every touch shows them and restarts the
    // countdown. See [ReaderChromeController].
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // An open search field keeps its bar; everything else (audio, Auto
      // Scroll, Translation) hides on idle — a touch brings it all back.
      // A download on its way to playback keeps it all up too, so its
      // progress stays in sight; once audio plays the timer hides as before.
      _chrome.enableAutoHide(
        canHide: () => mounted && !_searchActive && !_isAudioDownloadPending,
      );
    });
    _currentPage = Mushaf.clampPage(widget.initialPage);
    _pageController = PageController(initialPage: _currentPage - 1);
    _continuousScrollController = ScrollController()
      ..addListener(_onContinuousScrollChanged);
    _autoScrollTicker = AnimationController.unbounded(vsync: this)
      ..addListener(_onAutoScrollTick);
    _doubleTapArrowController = AnimationController(
      vsync: this,
      duration: AppMotion.fast,
      reverseDuration: AppMotion.slow,
    )..addStatusListener(_onDoubleTapArrowStatusChanged);
    // The bars are shown at open — the same first-glance reveal a rotation
    // or a fresh page turn gets elsewhere — and then fade on the ordinary
    // countdown, rather than the reader opening the Mushaf to a screen that
    // gives no hint the controls exist at all. Deferred a frame: it reads
    // [_playbackState], which [didChangeDependencies] has not set yet this
    // early in the very first build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scheduleBarHide();
    });
    unawaited(_listenForCallInterruptions());
    // The speech model Hifz, Subac and Tasmee' listen with: fetched now, in
    // the background, so none of them has to wait on 132 MB when first opened.
    // The reader only opens once the first-run page download is done, so the
    // two never share the connection. On a phone only (tests run on the host).
    // A few seconds in, so it never competes with the first page.
    if (Platform.isAndroid || Platform.isIOS) {
      _modelPrefetchTimer = Timer(const Duration(seconds: 6), () {
        if (mounted) unawaited(HifzModelStore().prefetch());
      });
    }
  }

  /// The reader never hides the system bars: the Mushaf page paints edge to
  /// edge *under* them (the mode `main` sets for the whole app), so Back,
  /// Home and Recent Apps stay reachable while reading. Only this screen's
  /// own overlay chrome — the top bar and bottom nav — comes and goes with
  /// [_isTopBarVisible]; the system's navigation bar is untouched by it.
  /// Drops the arrow from the tree once it has finished fading out, rather
  /// than leaving it mounted at zero opacity: otherwise it would still
  /// answer a hit test, and a screen reader would still find it, for a
  /// widget nothing on screen shows any trace of.
  void _onDoubleTapArrowStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && mounted) {
      setState(() => _doubleTapArrowSide = null);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _readingProgress = context.read<ReadingProgressProvider>();
    _readingSessions = context.read<ReadingSessionProvider>();
    _quranMetadata = context.read<QuranMetadataRepository>();
    _pageStore = context.read<MushafPageStore>();
    if (!_initialPrefetchScheduled) {
      _initialPrefetchScheduled = true;
      // The page the reader opened on gets no [_onPageChanged] of its own —
      // that only fires on a later turn — so its neighbours are prefetched
      // here, once, instead — but only once the opening page itself is
      // decoded. Started together, the ten neighbours' 150 line images
      // queued ahead of it and held the first page back by seconds.
      final opening = _currentPage;
      // The Activity Report counts a page once it has been on screen for a
      // few seconds; the opening page gets no page change to start that.
      ActivityProvider.maybeOf(context)
        ?..quranVisible = (() =>
            mounted && (ModalRoute.of(context)?.isCurrent ?? true))
        ..quranPageShown(opening);
      _pageStore.render(opening).whenComplete(() {
        if (mounted) _prefetchAround(opening);
      }).ignore();
      // Likewise the active session's position: a reader who opens the
      // Mushaf and leaves immediately (to search, say) without ever turning
      // a page should still have that opening page recorded. Deferred a
      // frame — this runs during the first build, and [updatePosition]
      // notifies listeners, which the framework forbids mid-build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _updateActiveSessionPosition(_currentPage);
      });
    }
    final readingPreferences = context.read<ReadingPreferencesProvider>();
    if (!identical(_readingPreferencesListenedTo, readingPreferences)) {
      _readingPreferencesListenedTo?.removeListener(
        _onReadingPreferencesChanged,
      );
      _readingPreferencesListenedTo = readingPreferences
        ..addListener(_onReadingPreferencesChanged);
      // Seeded, not snapped: opening the reader is not a change of mode, and
      // a reader returning to their page should land exactly where they left
      // off rather than be pulled back to a boundary.
      _scrollingMode = readingPreferences.scrollingMode;
      _segments = ReadingSegments.forMode(
        context.read<QuranMetadataRepository>(),
        _scrollingMode!,
      );
      // Same seeding, for the pace a fresh Auto Scroll session opens at —
      // see [_autoScrollSpeed]'s own doc.
      _autoScrollSpeed = _AutoScrollSpeed.fromMultiplier(
        readingPreferences.autoScrollSpeed,
      );
      // Nothing has *changed* here, but the page being opened on can already
      // be the last of its unit — a reader returning to exactly where they
      // stopped — and the way on has to be on screen without waiting for a
      // turn that is barred. Deferred a frame: this runs during the first
      // build, which is no place for a setState.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncSegmentOffer();
      });
    }

    _playbackState = context.read<PlaybackStateRepository>();
    if (!identical(_playbackStateListenedTo, _playbackState)) {
      _playbackStateListenedTo?.removeListener(_onPlaybackChanged);
      _playbackStateListenedTo = _playbackState
        ..addListener(_onPlaybackChanged);
      // The tracker subscribes to this repository directly — rebuild it against
      // the new instance the same way the listener above is re-pointed.
      _tracker?.dispose();
      _tracker = null;
    }
    final tafsir = context.read<TafsirPlaybackController?>();
    if (!identical(_tafsirListenedTo, tafsir)) {
      _tafsirListenedTo?.removeListener(_syncPlayerWithSession);
      _tafsirListenedTo = tafsir?..addListener(_syncPlayerWithSession);
    }
    // A session already playing or paused when the reader is built — the app
    // reopened over it — brings its player straight up.
    if (_isSessionLive && !_wasSessionLive) {
      _wasSessionLive = true;
      _isPlayerVisible = true;
    }

    // Built once, from providers that sit above this screen. Subac is a
    // reading activity, so the reader owns it and provides it downward — see
    // [build] — rather than it living app-wide.
    // One ear — the mic and the speech model — for both Subac and Macalin:
    // only one of them runs at a time, and the model is too big to open
    // twice.
    final ear = _ear ??= OnDeviceEar();
    // Open the speech model in the background (only if it is already
    // downloaded), so Memorization, Subac AI and Macalin AI are ready by the
    // time one is started instead of making the reader wait. Not at once:
    // opening it reads a large file and holds a lot of memory, which on a
    // low-end phone held up the first Mushaf page at launch.
    _earWarmUpTimer ??= Timer(const Duration(seconds: 6), () {
      if (mounted) ear.warmUp();
    });
    final words = HifzBlockRepository(context.read<QuranMetadataRepository>());
    _subac ??= SubacController(
      playback: context.read<AudioDownloadController>().playback,
      playbackState: _playbackState,
      quranMetadata: context.read<QuranMetadataRepository>(),
      ear: ear,
      words: words,
    )..addListener(_onSubacChanged);

    final group = widget.groupSubac;
    if (group != null && _groupReciter == null) {
      _groupReciter = GroupSubacReciter(session: group, ear: ear, words: words);
      group.addListener(_onGroupSubacChanged);
    }

    _hifz ??= HifzController(
      teacher: AppReciterTeacher(
        context.read<AudioDownloadController>(),
        subac: _subac,
      ),
      ear: ear,
      source: words,
      ownsEar: false,
    )..addListener(_onHifzChanged);

    _tasmee ??= TasmeeController(ear: ear, source: words)
      ..addListener(_onTasmeeChanged);

    // The standalone Subac tool already resolved its range and downloaded
    // its audio before handing off here — see [SubacSetupScreen]. Start it
    // once the first frame is up, the same as any other post-launch action.
    final initialSetup = widget.initialSubacSetup;
    if (!_initialSubacStarted && initialSetup != null) {
      _initialSubacStarted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_subac!.start(initialSetup));
      });
    }

    // The ayah-in-focus → page router. Bound once with both views' items; each
    // item's own readiness check picks which one acts, so no rebinding is
    // needed when the reader switches between the paginated and continuous
    // views. See [AyahTrackerPresenter].
    if (_tracker == null) {
      _singlePageItem = SinglePageAyahTrackerItem(
        isReady: () => !_autoScrollViewActive && _pageController.hasClients,
        currentPage: () => _currentPage,
        turnToPage: _turnLeafForTracker,
        requestRevealOnPage: _requestRevealOnPage,
      );
      _tracker =
          AyahTrackerPresenter(
            playbackState: _playbackState,
            subac: _subacView,
            metadata: context.read<QuranMetadataRepository>(),
          )..bind(<AyahTrackerItem>[
            _singlePageItem!,
            ScrollableAyahTrackerItem(
              isReady: () =>
                  _autoScrollViewActive &&
                  _continuousScrollController.hasClients,
              revealInList: _revealAyahInList,
            ),
          ]);
    }

    // The persisted reader mode, read once: a reader who closed the app in
    // Translation Mode reopens straight into it.
    if (!_translationModeSeeded) {
      _translationModeSeeded = true;
      if (context.read<TranslationProvider>().mode ==
          ReaderContentMode.translation) {
        _translationViewActive = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          unawaited(context.read<TranslationProvider>().loadEditions());
        });
      }
    }

    // A rotation arrives here, MediaQuery being an inherited dependency of the
    // build below — early enough that the reader has already reacted before
    // the first frame in the new orientation is laid out.
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final rotated = isLandscape != _isLandscape;
    if (rotated) {
      setState(() => _isLandscape = isLandscape);
      if (_translationViewActive) {
        // Translation Mode keeps its chrome in every orientation — there are
        // no side strips or edge taps in that view to toggle it back with.
        _chrome.show();
      } else {
        // Every other mode, in either direction: a rotation is a moment to
        // get one's bearings in an otherwise-immersive reader, so the bars
        // come back the same way a tap would bring them and fade again on
        // their own after [_barHideDelay] — unless a running Auto Scroll
        // session or live recitation is already holding them open, which
        // [_scheduleBarHide] itself decides.
        _revealBar();
        _scheduleBarHide();
      }
      // The recited ayah has not moved, but the window it is being shown in
      // has — its page is now a different height, so the same verse sits at a
      // different scroll offset / on a different leaf. Drop both "already
      // followed this ayah" guards so the re-sync below treats this as a fresh
      // follow rather than "same ayah, nothing to do".
      _lastFollowedAyah = null;
      _singlePageItem?.onPageSettled();
    }

    _refitContinuousListIfNeeded(
      _continuousLayoutFor(MediaQuery.sizeOf(context)).extent,
    );

    // Neither view has a resize handler of its own, so a rotation is where the
    // tracker re-syncs to the ayah in focus — an instant jump onto its (now
    // differently-placed) page in whichever view is up.
    if (rotated) _tracker?.redispatch();
  }

  /// A group Subac moved on: the page lock and the card follow it, and this
  /// phone buzzes when its turn comes.
  void _onGroupSubacChanged() {
    if (!mounted) return;
    final mine = widget.groupSubac!.isMyTurn;
    if (mine && !_lastGroupMine) _notifyYourTurn();
    _lastGroupMine = mine;
    setState(() {});
  }

  bool _lastGroupMine = false;

  /// Subac's own notifications — ending a clashing Auto Scroll session, and a
  /// finished session's toast and tidy-up. Following the current ayah onto its
  /// page (including the silent [SubacPhase.userReading] phase, where no
  /// `currentAyah` change fires off real audio) is [_tracker]'s
  /// job: it subscribes to [SubacController] directly. Mutually exclusive with
  /// Auto Scroll.
  void _onSubacChanged() {
    if (!mounted) return;
    final subac = _subac!;

    if (subac.isActive && _autoScrollViewActive) {
      _endAutoScrollSession();
    }
    // Subac and Translation Mode are mutually exclusive too — a session
    // started from the app bar leaves the verse list for the Mushaf.
    if (subac.isActive && _translationViewActive) {
      _exitTranslationView();
    }

    final phase = subac.isActive ? subac.phase : null;
    if (phase != _lastSubacPhase) {
      if (phase == SubacPhase.userReading) {
        _notifyYourTurn();
      } else if (phase == SubacPhase.reciterPlaying &&
          _lastSubacPhase != null) {
        HapticFeedback.selectionClick();
      }
      _lastSubacPhase = phase;
    }

    // A listened try that ended with words to fix: the phone vibrates, as
    // in Macalin and Tasmee', so a mistake is felt as well as seen.
    final betweenTries = subac.isActive && subac.isBetweenTries;
    if (betweenTries && !_lastSubacBetweenTries) {
      HapticFeedback.vibrate();
    }
    _lastSubacBetweenTries = betweenTries;

    if (subac.phase == SubacPhase.completed && !_subacCompletionHandled) {
      _subacCompletionHandled = true;
      HapticFeedback.lightImpact();
      // A listened session stays up on its end pill — the score, the rings
      // on the page, ↻ for the weak ayahs — until the reader taps ✓.
      if (!(subac.aiActive && subac.recalledCount > 0)) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(context.l10n.readerSubacComplete)),
          );
        unawaited(subac.stop());
      }
    }

    if (!subac.isActive) {
      _subacCompletionHandled = false;
    }

    setState(() {});
  }

  /// The lesson phase last seen by [_onHifzChanged], so its one-off buzzes
  /// happen once per change.
  HifzPhase _lastHifzPhase = HifzPhase.idle;

  /// Whether [_onSubacChanged] last saw a try ended with words to fix, so a
  /// mistake vibrates once.
  bool _lastSubacBetweenTries = false;

  /// A Macalin lesson leaves Auto Scroll and Translation Mode for the
  /// Mushaf — its marks are drawn on the page — the same as a Subac session
  /// does. Its one card carries every control (see [MacalinCard]), so the
  /// reader only buzzes at the reader's turn and rebuilds.
  void _onHifzChanged() {
    if (!mounted) return;
    final hifz = _hifz!;
    final phase = hifz.phase;
    final was = _lastHifzPhase;
    _lastHifzPhase = phase;
    if (hifz.isActive && _autoScrollViewActive) _endAutoScrollSession();
    if (hifz.isActive && _translationViewActive) _exitTranslationView();

    if (phase != was && phase == HifzPhase.yourTurn) _notifyYourTurn();
    if (phase != was && phase == HifzPhase.done) {
      HapticFeedback.lightImpact();
    }
    // A try that fell short: the phone vibrates.
    if (phase != was &&
        phase == HifzPhase.feedback &&
        !(hifz.current?.passed ?? true)) {
      HapticFeedback.vibrate();
    }
    setState(() {});
  }

  /// The "du-du" that says it is the reader's turn to recite — Subac AI and
  /// Macalin AI only: Memorization goes straight through its ayahs. A sound,
  /// not a vibration: the phone vibrates for a mistake and nothing else.
  final TurnCuePlayer _turnCue = TurnCuePlayer();

  void _notifyYourTurn() => unawaited(_turnCue.play());

  /// The Tasmee' phase and mistake count last seen by [_onTasmeeChanged].
  TasmeePhase _lastTasmeePhase = TasmeePhase.idle;
  int _lastTasmeeMistakes = 0;

  /// A Tasmee' session leaves Auto Scroll and Translation Mode for the
  /// Mushaf, as Macalin does, and — with no recitation playing for the
  /// tracker to follow — turns to the page of the ayah being recited itself.
  void _onTasmeeChanged() {
    if (!mounted) return;
    final tasmee = _tasmee!;
    final phase = tasmee.phase;
    final was = _lastTasmeePhase;
    _lastTasmeePhase = phase;
    if (tasmee.isActive && _autoScrollViewActive) _endAutoScrollSession();
    if (tasmee.isActive && _translationViewActive) _exitTranslationView();

    final ayah = tasmee.isActive ? tasmee.current?.ayah : null;
    if (ayah != null && ayah != _tasmeeFollowed) {
      final page = context.read<QuranMetadataRepository>().pageForAyah(
        ayah.surah,
        ayah.ayah,
      );
      if (page != _currentPage) _navigateToPage(page);
    }
    _tasmeeFollowed = ayah;

    // A word not right, or not remembered: the phone vibrates; the mic
    // stays open for the reader to say it again.
    if (tasmee.mistakes > _lastTasmeeMistakes) HapticFeedback.vibrate();
    _lastTasmeeMistakes = tasmee.mistakes;
    if (phase != was && phase == TasmeePhase.done) {
      HapticFeedback.lightImpact();
    }
    setState(() {});
  }

  /// Clears every screen, sheet and dialog above the reader, then opens the
  /// tapped notification's section on top of it (or stays here, for the
  /// Quran itself) — whatever was open last plays no part.
  void _openNotificationTarget() {
    if (!mounted || NotificationRouter.instance.pending.value == null) return;
    final target = NotificationRouter.instance.take();
    final navigator = Navigator.of(context);
    navigator.popUntil((route) => route.isFirst);
    switch (target) {
      case NotificationTarget.prayerTimes:
        unawaited(PrayerTimesScreen.show(context));
      case NotificationTarget.quran:
      case null:
        break;
    }
  }

  @override
  void dispose() {
    NotificationRouter.instance.pending.removeListener(_openNotificationTarget);
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_callInterruptionSub?.cancel());
    _playbackStateListenedTo?.removeListener(_onPlaybackChanged);
    _tafsirListenedTo?.removeListener(_syncPlayerWithSession);
    _readingPreferencesListenedTo?.removeListener(_onReadingPreferencesChanged);
    // Before [_subac] is disposed — the tracker holds a listener on it.
    _tracker?.dispose();
    _subac
      ?..removeListener(_onSubacChanged)
      ..dispose();
    widget.groupSubac?.removeListener(_onGroupSubacChanged);
    _groupReciter?.dispose();
    _hifz
      ?..removeListener(_onHifzChanged)
      ..dispose();
    _tasmee
      ?..removeListener(_onTasmeeChanged)
      ..dispose();
    _turnCue.dispose();
    _earWarmUpTimer?.cancel();
    _modelPrefetchTimer?.cancel();
    _ear?.dispose();
    _readingProgress?.commitCurrentPage(_currentPage);
    if (_quranMetadata?.getPage(_currentPage) case final page?) {
      _readingSessions?.commitPosition(
        page: _currentPage,
        surah: page.startSurahId,
        ayah: page.startAyahNumber,
      );
    }
    _chrome
      ..removeListener(_onChromeChanged)
      ..dispose();
    _searchDebounce?.cancel();
    _searchField.dispose();
    _searchFocus.dispose();
    _doubleTapArrowHideTimer?.cancel();
    _autoScrollTicker
      ..removeListener(_onAutoScrollTick)
      ..dispose();
    _doubleTapArrowController.dispose();
    _pageController.dispose();
    _continuousScrollController
      ..removeListener(_onContinuousScrollChanged)
      ..dispose();
    for (final position in _positions.values) {
      position.dispose();
    }
    _zoom.dispose();
    super.dispose();
  }

  // ---- reading position ---------------------------------------------------

  /// The position object for a page, created the first time the page is built
  /// and then kept: it is the identity the page's own widget listens to, so
  /// handing out a fresh one on rebuild would drop the reader's place.
  MushafPagePosition _positionFor(int pageNumber) =>
      _positions.putIfAbsent(pageNumber, MushafPagePosition.new);

  /// The key that reaches [pageNumber]'s own [AyahHighlightLayer] — created
  /// the first time the page is built and then kept, the same as
  /// [_positionFor], so the identity a long press is routed through survives
  /// every rebuild in between.
  GlobalKey<AyahHighlightLayerState> _ayahLayerKeyFor(int pageNumber) =>
      _ayahLayerKeys.putIfAbsent(
        pageNumber,
        () => GlobalKey<AyahHighlightLayerState>(),
      );

  /// Returns every page but the one on screen to its top.
  ///
  /// Called when the Mushaf comes to rest, so that a leaf turned away from is
  /// reset only once it is out of sight — resetting it at the moment the page
  /// *number* changed would snap the outgoing page back to its top while half of
  /// it was still on screen. The point of resetting at all is that a page must
  /// never open part-read: whichever way the reader turns, and however the turn
  /// was made, the next page starts at its first line.
  void _settleIdlePages() {
    for (final entry in _positions.entries) {
      if (entry.key != _currentPage) entry.value.progress = 0;
    }
  }

  // ---- navigation ---------------------------------------------------------

  bool get _canGoNext => _currentPage < Mushaf.lastPage;

  bool get _canGoPrevious => _currentPage > Mushaf.firstPage;

  /// Lifted while [_goToPage] is carrying the reader somewhere they named —
  /// see the note there.
  bool _boundarySuspended = false;

  /// The last page of the unit the reader is reading by, past which a
  /// forward turn is not a page turn at all but a change of unit — or null
  /// when nothing bars the way: Auto Scroll's own view (which stops itself,
  /// see [_segmentTravelLimit]), Translation Mode, or a unit that runs to the
  /// end of the Mushaf and so has no next one to be held short of.
  ///
  /// This is the paginated view's half of what [_segmentTravelLimit] is to
  /// Auto Scroll — the same boundary, met by the hand instead of by the
  /// ticker. It is felt most in landscape, where the side strips are given
  /// over to the bars (see [_immersiveChrome]) and a swipe is the only
  /// way a leaf turns.
  int? get _segmentBoundaryPage {
    if (_boundarySuspended) return null;
    final mode = _scrollingMode;
    if (mode == null || !mode.snapsToBoundaries) return null;
    if (_autoScrollViewActive || _translationViewActive) return null;
    final segment = _resolveCurrentSegment();
    if (segment == null || _segments.after(segment) == null) return null;
    if (identical(segment, _unlockedSegment)) return null;
    return segment.endPage;
  }

  /// Keeps the "Next …" offer in step with where a turn has left the reader:
  /// raised the moment they reach the last page of their unit, so the way on
  /// is already on screen when the swipe past it goes nowhere, and taken back
  /// down as soon as they are anywhere else.
  void _syncSegmentOffer() {
    final boundary = _segmentBoundaryPage;
    final offer = boundary == _currentPage ? _autoScrollSegment : null;
    if (identical(offer, _finishedSegment)) return;
    setState(() => _finishedSegment = offer);
  }

  void _goToPage(int pageNumber) {
    final target = Mushaf.clampPage(pageNumber) - 1;
    final duration = AppMotion.duration(context, AppMotion.slow);

    // A unit's boundary is there to hold a *swipe* — see
    // [_SegmentBoundaryPhysics]. Every move that arrives here was asked for
    // by name (the "Next …" offer, search, Go To Page, the index, a
    // recitation's own follow) and is none of that swipe's business; since
    // boundary conditions bind a programmatic animation exactly as they bind
    // a drag, the limit has to be told to stand aside for its duration.
    _boundarySuspended = true;

    // Reduced motion has to take the jump itself: animateToPage asserts on a
    // zero duration rather than jumping, so passing the zero through would throw
    // on every navigation — edge tap, Go To Page and search hit alike — for
    // exactly the readers who asked for less movement.
    if (duration == Duration.zero) {
      _pageController.jumpToPage(target);
      _boundarySuspended = false;
      return;
    }

    _pageController
        .animateToPage(
          target,
          duration: duration,
          // A strong ease-out: the leaf starts moving on the frame the reader
          // tapped and settles into place, rather than easing away from the
          // touch.
          curve: AppMotion.enter,
        )
        .whenComplete(() => _boundarySuspended = false);
  }

  /// The reader's "Scrolling Mode" changed — or some other preference on the
  /// same provider did, and this is the one call that can tell.
  ///
  /// A change of unit leaves the reader exactly where they are — same page,
  /// same verse. It is a choice made in Settings, and coming back from
  /// Settings to a different page than the one left reads as losing one's
  /// place. Only the unit's boundary and its "Next …" offer move.
  void _onReadingPreferencesChanged() {
    final mode = _readingPreferencesListenedTo?.scrollingMode;
    if (mode == null || mode == _scrollingMode) return;
    _scrollingMode = mode;
    _readingSessions?.updateReadingMode(mode);
    _segments = ReadingSegments.forMode(
      context.read<QuranMetadataRepository>(),
      mode,
    );
    // All three belong to the unit the *old* mode was reading in, which no
    // longer exists as far as this reader is concerned.
    setState(() {
      _autoScrollSegment = null;
      _finishedSegment = null;
      _unlockedSegment = null;
    });
    // Translation Mode runs its own verse list, with no Mushaf page to seat
    // anywhere; the new mode is recorded above and takes effect when the
    // reader returns to the Mushaf.
    if (_translationViewActive) return;

    // Nowhere to move to, but a session that was stopped at the old mode's
    // edge still needs its travel limit re-aimed at the new unit's, and a
    // reader standing on the *end* of the new unit needs its offer.
    if (_isAutoScrolling) _resumeAutoScrollTicker();
    _syncSegmentOffer();
  }

  /// Carries the reader out of the unit Auto Scroll has just finished and into
  /// the one after it — the "Next …" button's whole job.
  ///
  /// What that means depends on where the tap came from. In the paginated
  /// reader it unlocks the unit's end (see [_unlockedSegment]) and turns to
  /// the next page. Inside Auto Scroll's view the reader plainly had a session
  /// going — this button only ever appears because one stopped — so it
  /// slides to the new unit's opening page and picks the pace back up.
  void _goToNextSegment() {
    final finished = _finishedSegment;
    if (finished == null) return;
    final next = _segments.after(finished);
    if (next == null) return;

    HapticFeedback.selectionClick();

    // The paginated reader lifts the unit's end and turns the leaf on to the
    // next page, the same as a swipe past it would.
    if (!_autoScrollViewActive) {
      setState(() {
        _finishedSegment = null;
        _unlockedSegment = finished;
      });
      if (_canGoNext) _goToPage(_currentPage + 1);
      return;
    }

    // No slide: the reader carries on scrolling through the old boundary
    // themselves (see [_limitingSegment]). A session the ticker was running
    // picks its pace back up from where it stands.
    final resume = !_offerRaisedByHand;
    setState(() {
      _finishedSegment = null;
      _offerRaisedByHand = false;
      _unlockedSegment = finished;
    });
    if (resume) _resumeAutoScroll();
  }

  /// A page turn is confirmed by the page itself moving, but the edge zones are
  /// invisible — without this the reader cannot tell a missed tap from a tap
  /// on the first or last page, which does nothing.
  void _turnPage(int target) {
    HapticFeedback.selectionClick();
    _goToPage(target);
  }

  /// Toward the right in RTL: the next page of the Mushaf — unless the unit
  /// being read by ends here, in which case the turn is refused and the
  /// "Next …" offer is what carries the reader on. Covers the edge zones and
  /// the volume keys; the swipe is held by [_SegmentBoundaryPhysics].
  void _goToNextPage() {
    if (_currentPage == _segmentBoundaryPage) {
      _syncSegmentOffer();
      return;
    }
    if (_canGoNext) _turnPage(_currentPage + 1);
  }

  /// Toward the left in RTL: the previous page of the Mushaf.
  void _goToPreviousPage() {
    if (_canGoPrevious) _turnPage(_currentPage - 1);
  }

  void _onPageChanged(int index) {
    final pageNumber = index + 1;
    // The page has landed — whether this was the tracker's follow turn
    // arriving or the reader swiping somewhere else by hand. Either way the
    // guard is spent: an arrival needs no more turns, and a manual swipe
    // should be re-followed onto the focused ayah's page on the very next
    // position tick rather than suppressed.
    _singlePageItem?.onPageSettled();
    setState(() => _currentPage = pageNumber);
    // A swipe/page turn must never touch chrome visibility — only a direct
    // tap (see [_toggleImmersiveBars]) does that. Whatever state the bars
    // were in before this page landed, they stay in it.
    _prefetchAround(pageNumber);
    // While audio is actively playing, [_syncReciterBarWithPlayback] already
    // owns keeping the bar open — scheduling a hide here would only be
    // cancelled again by the very next position tick.
    if (_playbackState.value.state != PlaybackState.playing) {
      _scheduleBarHide();
    }
    context.read<ReadingProgressProvider>().updateCurrentPage(pageNumber);
    _updateActiveSessionPosition(pageNumber);
    // After [_currentPage] has moved, so the offer is judged against the page
    // actually arrived at.
    _syncSegmentOffer();
  }

  /// Silently keeps the active reading session's saved position in step with
  /// the page actually being read — called from every place the page number
  /// itself changes (paginated swipe, Auto Scroll's continuous list). The
  /// verse recorded is the one [pageNumber] opens with, the same target
  /// [PageBookmarkFactory] resolves a bookmark against, since a scanned page
  /// has no finer position on screen to point at.
  void _updateActiveSessionPosition(int pageNumber) {
    final page = _quranMetadata?.getPage(pageNumber);
    if (page == null) return;
    _readingSessions?.updatePosition(
      page: pageNumber,
      surah: page.startSurahId,
      ayah: page.startAyahNumber,
    );
  }

  // ---- Auto Scroll's view ---------------------------------------------

  /// The gap left after each page in the continuous list, stated as a
  /// number of the Mushaf's own lines rather than a bare figure of dp — so
  /// it stays proportional to the page instead of reading as wider or
  /// narrower relative to it on a bigger screen. Half a line: the page's own
  /// header and folio bands already sit between two pages, and Auto Scroll
  /// is meant to read as one page flowing into the next rather than as a
  /// pause between two separate sheets.
  static const double _continuousGapLines = 0.5;

  static const double _continuousGapFraction =
      _continuousGapLines / Mushaf.linesPerPage;

  /// The height each item in the continuous list is given for its own
  /// [QuranPageMetadata] margin: the page at its width-fit size plus the
  /// margin's two bands, and nothing more.
  ///
  /// Not the window's height, which the paginated view centres a page in:
  /// on a tall phone that left a band of blank paper as tall as the window's
  /// slack above and below every page, so a scroll from one page to the next
  /// crossed most of a screen of nothing. [_beginAutoScrollSession] centres
  /// the opening page in the window instead, so starting a session still
  /// leaves the page where the reader was looking at it.
  ///
  /// The gap after it is stated in the Mushaf's own lines rather than a bare
  /// figure of dp, off the page's own width-fit height — so it stays
  /// proportional to the *script*, the thing a line count is actually
  /// describing. All of it a plain function of the window's width and of the
  /// Mushaf's own tallest page, which [MushafPageStore] knows before a page
  /// has been drawn: it lets the list (and a rotation's refit) be laid out on
  /// the very first frame, with nothing to wait for.
  ({double imageHeight, double metadataHeight, double gap, double extent})
  _continuousLayoutFor(Size windowSize) {
    // The *tallest* page in the Mushaf, not the page being drawn: the list
    // gives every leaf one extent, so that extent has to be the one which
    // fits them all. A shorter page is centred in it, exactly as the
    // paginated view centres a page in a window taller than it.
    final imageHeight = windowSize.width / _pageStore.narrowestAspectRatio;
    final metadataHeight = QuranPageMetadata.totalHeightFor(imageHeight);
    final gap = imageHeight * _continuousGapFraction;
    return (
      imageHeight: imageHeight,
      metadataHeight: metadataHeight,
      gap: gap,
      extent: metadataHeight + gap,
    );
  }

  /// How far below the top of the window the current page's own top sits in
  /// Auto Scroll's view: half the window's slack over one item, so the page
  /// is centred the way the paginated view centres it. Zero when an item is
  /// as tall as the window or taller (landscape, mostly).
  ///
  /// The one answer every offset <-> page conversion in the view uses —
  /// opening a session, snapping to a page, a rotation's refit, and working
  /// out which page is current — so they all agree on which page the reader
  /// is on. Measured against the window rather than the viewport because
  /// the list fills the window, and a session's opening offset has to be
  /// worked out before the viewport has been laid out to measure.
  double _continuousLeadFor(double extent) =>
      ((MediaQuery.sizeOf(context).height - extent) / 2).clamp(
        0.0,
        double.infinity,
      );

  /// The reader's one Auto Scroll control: starts a session from wherever the
  /// paginated view currently stands, or ends whichever one is running —
  /// paused or still travelling — and returns the paginated view to the same
  /// place. Pausing mid-session without leaving the view is a separate
  /// action, tied to a tap on the middle of the page — see
  /// [_toggleAutoScrollPause].
  void _toggleAutoScroll() {
    if (_autoScrollViewActive) {
      _endAutoScrollSession();
    } else {
      _beginAutoScrollSession();
    }
  }

  /// Switches into Auto Scroll's view from wherever the reader currently
  /// stands and starts it travelling onward from there, at the default
  /// [_AutoScrollSpeed.x1] pace regardless of where an earlier session's
  /// speed was left.
  ///
  /// The continuous list is given a fresh [ScrollController], seeded via
  /// [ScrollController.initialScrollOffset] at the very page the paginated
  /// view had on screen, rather than moving the persistent one after the
  /// list has already mounted somewhere stale: the list is then laid out at
  /// the reader's exact page on its first frame, with no jump to be seen
  /// correcting it.
  void _beginAutoScrollSession() {
    // Auto Scroll and Subac are mutually exclusive reading modes; entering
    // one ends the other.
    if (_subac?.isActive ?? false) unawaited(_subac!.stop());
    final targetPage = _currentPage;
    final extent =
        _continuousItemExtent ??
        _continuousLayoutFor(MediaQuery.sizeOf(context)).extent;
    _continuousItemExtent = extent;

    // Clamped against a *conservative* estimate of the list's eventual
    // maxScrollExtent, not the true one — the viewport isn't laid out yet to
    // measure it from — using the full window height as a stand-in, which
    // can only ever overstate how much of it the viewport actually takes.
    // Landing a hair short of the exact page on the very last few pages of a
    // short-extent window is a far smaller price than the alternative: an
    // out-of-range initial offset is corrected with a springy little
    // animation the instant the list's real dimensions land, which is
    // exactly the sort of jump this is all meant to avoid.
    final estimatedMaxOffset =
        (Mushaf.pageCount * extent - MediaQuery.sizeOf(context).height).clamp(
          0.0,
          double.infinity,
        );
    // Centred in the window, the way the paginated view shows it, rather
    // than pinned to the top: an item is only as tall as its page now (see
    // [_continuousLayoutFor]), so without this the page would jump up by half
    // the window's slack the moment the session started.
    final initialOffset =
        ((targetPage - 1) * extent - _continuousLeadFor(extent)).clamp(
          0.0,
          estimatedMaxOffset,
        );

    _continuousScrollController
      ..removeListener(_onContinuousScrollChanged)
      ..dispose();
    _continuousScrollController = ScrollController(
      initialScrollOffset: initialOffset,
    )..addListener(_onContinuousScrollChanged);

    _lastFollowedAyah = null;
    _autoScrollFollowGliding = false;
    _autoScrollFollowSuspended = false;
    setState(() {
      _autoScrollViewActive = true;
      // Resolved fresh from the page this session is opening on, rather than
      // inherited from wherever an earlier one happened to stop.
      _autoScrollSegment = null;
      _finishedSegment = null;
      // Left as it was — see [_autoScrollSpeed]'s own doc — rather than reset
      // to [_AutoScrollSpeed.x1]: it is a persisted preference now, not a
      // per-session default, so a session opens at whatever pace the reader
      // last chose.
      _continuousPageFraction = 0;
    });
    // Opens with the chrome showing — [_resumeAutoScroll], called on the
    // next frame below, is what then keeps it up for as long as the session
    // actually runs.
    _chrome.show();

    // Deferred a frame: the ticker needs the list actually attached — just
    // mounted by the setState above — before it can read an offset off it.
    // The list itself is already sitting at the right page from the moment
    // it mounts, so nothing about *that* is waiting on this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _resumeAutoScroll();
      // The continuous list is attached now — hand it any reveal the tracker
      // stashed while the paginated view was still up, and re-aim onto the
      // recited ayah in this view.
      _tracker?.redispatch();
      _tracker?.retryPending();
    });
  }

  /// Ends the session, wherever it currently stands, and returns the
  /// paginated view to the same page — the counterpart to
  /// [_beginAutoScrollSession].
  ///
  /// A fresh [PageController] again, seeded via
  /// [PageController.initialPage] at the page Auto Scroll leaves off on,
  /// for the same reason: the paginated view is then laid out there on its
  /// first frame instead of flashing through wherever it had last been left.
  void _endAutoScrollSession() {
    if (!_autoScrollViewActive) return;
    final targetPage = _currentPage;

    _pauseAutoScroll();
    _doubleTapArrowHideTimer?.cancel();
    _doubleTapArrowController.value = 0;

    _pageController.dispose();
    _pageController = PageController(initialPage: targetPage - 1);

    _lastFollowedAyah = null;
    _autoScrollFollowGliding = false;
    _autoScrollFollowSuspended = false;

    setState(() {
      _autoScrollViewActive = false;
      _continuousPageFraction = 0;
      _autoScrollSegment = null;
      _finishedSegment = null;
      _doubleTapArrowSide = null;
    });
    _chrome.show();
    _singlePageItem?.onPageSettled();

    // The paginated view is back and its fresh [PageController] attaches next
    // frame — re-sync it onto the ayah in focus, and replay anything the
    // tracker stashed while the continuous list was up.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _tracker?.redispatch();
      _tracker?.retryPending();
    });
  }

  /// A tap on the middle of Auto Scroll's view: pauses a running session
  /// exactly where it stands, or resumes one the reader had paused. The view
  /// itself never changes, only whether the ticker is moving — see
  /// [_toggleAutoScroll] for the button that starts and ends the session this
  /// pauses within.
  void _toggleAutoScrollPause() {
    if (!_autoScrollViewActive) return;
    // A deliberate pause/resume tap re-syncs the reader with the session, so
    // any hand-scroll suspension of the playback-follow is spent.
    _autoScrollFollowSuspended = false;
    if (_isAutoScrolling) {
      _pauseAutoScroll();
    } else {
      _resumeAutoScroll();
    }
  }

  /// True while [dx] falls inside either edge strip a double tap changes the
  /// pace from — the one thing [_onContinuousTapUp] and
  /// [_onContinuousDoubleTapDown] need to agree on, so a single tap in a
  /// strip stays a no-op (there is nothing there for one tap to do) and a
  /// double tap in the middle stays a no-op the other way (pausing is a
  /// single tap's job).
  bool _inSpeedZone(double dx, double windowWidth) =>
      dx < _tapZoneWidth || dx > windowWidth - _tapZoneWidth;

  /// The single tap [GestureDetector.onTapUp] resolves to once it is sure a
  /// second tap is not following — clearing whatever touch-and-hold
  /// selection is currently showing, if any (the same job a plain tap does
  /// in the paginated view — see [AyahHighlightLayer]'s own doc comment),
  /// otherwise toggling the bars (a side strip) or pausing and resuming (the
  /// middle, in every orientation).
  ///
  /// [_continuousSelectedPage] is only ever a hint of where to look, not
  /// trusted outright: a toolbar action can clear a selection without going
  /// through here (bookmarking does — see
  /// [AyahHighlightLayerState._toggleBookmark]), which would otherwise leave
  /// this pointed at a page with nothing left to clear and every tap in the
  /// view silently swallowed instead of reaching the pause it was aimed at.
  void _onContinuousTapUp(double dx, double windowWidth) {
    final page = _continuousSelectedPage;
    final state = page == null ? null : _ayahLayerKeys[page]?.currentState;
    if (state != null && state.hasSelection) {
      state.clearSelection();
      return;
    }
    _continuousSelectedPage = null;
    if (_inSpeedZone(dx, windowWidth)) {
      // A lone tap in a side strip has no page-turning job to compete with
      // here — this view has no leaf to turn — so it is free to toggle the
      // bars in every orientation.
      if (_immersiveChrome) _toggleImmersiveBars();
      return;
    }
    _toggleAutoScrollPause();
  }

  /// Routes a long press from one of Auto Scroll's continuous pages to its
  /// own [AyahHighlightLayer] — [_ayahLayerKeyFor]'s job in the paginated
  /// view, here also dropping whichever *other* page's selection was
  /// showing first, since only one selection (and its toolbar) is meant to
  /// be on screen in this view at a time.
  void _handleContinuousLongPressAt(int pageNumber, Offset fraction) {
    final previousPage = _continuousSelectedPage;
    if (previousPage != null && previousPage != pageNumber) {
      _ayahLayerKeys[previousPage]?.currentState?.clearSelection();
    }
    _ayahLayerKeyFor(pageNumber).currentState?.handleLongPressAt(fraction);
  }

  /// [AyahHighlightLayer.onSelectionChanged]'s handler for every page in
  /// Auto Scroll's continuous view: keeps [_continuousSelectedPage] in step,
  /// and holds the travel ticker off exactly the way an actual drag already
  /// does (see [_onContinuousScrollNotification]) while a selection is on
  /// screen, so the page a reader is looking at does not scroll out from
  /// under its own toolbar. Reusing [_autoScrollHeld] for this rather than a
  /// separate flag means a selection and a drag-hold resolve through the one
  /// same "resume from wherever the list actually sits" path either way.
  void _syncAutoScrollHold(int pageNumber, bool hasSelection) {
    if (hasSelection) {
      _continuousSelectedPage = pageNumber;
      if (!_autoScrollHeld) {
        _autoScrollHeld = true;
        if (_isAutoScrolling) _autoScrollTicker.stop(canceled: false);
      }
      return;
    }
    if (_continuousSelectedPage == pageNumber) _continuousSelectedPage = null;
    if (_autoScrollHeld) {
      _autoScrollHeld = false;
      if (_continuousScrollController.hasClients) {
        _autoScrollTicker.value = _continuousScrollController.offset;
      }
      _resumeAutoScrollTicker();
    }
  }

  /// The double tap [GestureDetector.onDoubleTapDown] resolves to — a speed
  /// change if it landed in one of the two edge strips, toward the right
  /// speeding up and toward the left slowing down, matching the paginated
  /// view's own right-is-forward, left-is-back RTL sense. A double tap
  /// anywhere else does nothing: pausing is a single tap's job, and doubling
  /// it is not a second, faster way to reach it.
  ///
  /// Either strip also flashes [_flashDoubleTapArrow] first, so the tap zone
  /// — otherwise invisible — confirms which side it read the double tap on,
  /// independently of whether that side had a faster or slower stop left to
  /// move to.
  void _onContinuousDoubleTapDown(double dx, double windowWidth) {
    if (dx < _tapZoneWidth) {
      _flashDoubleTapArrow(_DoubleTapDirection.left);
      _decreaseAutoScrollSpeed();
    } else if (dx > windowWidth - _tapZoneWidth) {
      _flashDoubleTapArrow(_DoubleTapDirection.right);
      _increaseAutoScrollSpeed();
    }
  }

  /// Shows [side]'s arrow, then fades it back out shortly after — a brief
  /// confirmation of which way a double tap was read, not a lasting
  /// indicator. A fresh double tap on either side restarts the hold, so it
  /// never disappears mid-glance at whichever side was just tapped.
  void _flashDoubleTapArrow(_DoubleTapDirection side) {
    _doubleTapArrowHideTimer?.cancel();
    setState(() => _doubleTapArrowSide = side);
    _doubleTapArrowController.forward(from: 0);
    _doubleTapArrowHideTimer = Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      _doubleTapArrowController.reverse();
    });
  }

  /// Resumes the ticker, whether this is the very start of a session or the
  /// reader picking back up after a pause. A no-op outside Auto Scroll's
  /// view, and while already moving.
  void _resumeAutoScroll() {
    if (_isAutoScrolling || !_autoScrollViewActive) return;
    if (!_continuousScrollController.hasClients) return;
    // The session is moving again, so the unit it had finished is behind it
    // and the offer to leave it is spent.
    if (_finishedSegment != null) setState(() => _finishedSegment = null);
    _chrome.show();
    setState(() => _isAutoScrolling = true);
    _holdChromeOpenIfBusy();
    _autoScrollTicker.value = _continuousScrollController.offset;
    _resumeAutoScrollTicker();
  }

  /// Pauses the ticker exactly where it stands. [endOfMushaf] says whether it
  /// stopped because there was nowhere further to go, which is worth telling
  /// the reader — a session that simply stops looks like a fault, where one
  /// that says why is an ending. Auto Scroll's view itself is left showing —
  /// pausing is never what ends a session, see [_endAutoScrollSession] — so
  /// the reader can keep scrolling by hand from right where it let go, or tap
  /// the middle of the page to pick the pace back up.
  void _pauseAutoScroll({_AutoScrollStop reason = _AutoScrollStop.reader}) {
    if (!_isAutoScrolling) return;
    setState(() => _isAutoScrolling = false);
    _autoScrollTicker.stop();
    // Back to the immersive schedule now that nothing needs the bar held
    // open for it.
    _scheduleBarHide();
    switch (reason) {
      case _AutoScrollStop.reader:
        return;
      case _AutoScrollStop.endOfSegment:
        // No snack bar: the "Next …" button this raises says the same thing
        // and does something about it, and a toast over the top of it would
        // only be one more thing covering the page it is offering to leave.
        HapticFeedback.lightImpact();
        setState(() {
          _finishedSegment = _autoScrollSegment;
          _offerRaisedByHand = false;
        });
      case _AutoScrollStop.endOfMushaf:
        HapticFeedback.lightImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.readerAutoScrollEnd)),
        );
    }
  }

  void _increaseAutoScrollSpeed() =>
      _setAutoScrollSpeed(_autoScrollSpeed.faster);

  void _decreaseAutoScrollSpeed() =>
      _setAutoScrollSpeed(_autoScrollSpeed.slower);

  /// Moves to a different speed on [_AutoScrollSpeed] — from the edge double
  /// tap. Re-aims the ticker immediately if a session is actively moving, so
  /// the new speed is felt at once rather than only on the next resume,
  /// without otherwise disturbing the list's current position. Recitation's
  /// own speed is untouched: this only paces the page.
  void _setAutoScrollSpeed(_AutoScrollSpeed speed) {
    if (speed == _autoScrollSpeed) return;
    HapticFeedback.selectionClick();
    setState(() => _autoScrollSpeed = speed);
    if (_isAutoScrolling) _resumeAutoScrollTicker();
    unawaited(
      context.read<ReadingPreferencesProvider>().setAutoScrollSpeed(
        speed.multiplier,
      ),
    );
  }

  /// The stops a double tap on either page edge steps recitation speed
  /// through in ordinary (non-Auto-Scroll) reading — recitation's own speed,
  /// independent of [_AutoScrollSpeed], which the same gesture steps through
  /// instead once a session is active (see [_increaseAutoScrollSpeed] /
  /// [_decreaseAutoScrollSpeed]). Clamped at either end rather than
  /// wrapping: there is nothing standing on screen here to show which stop
  /// wrapping just landed back on, so a silent wrap from 2x to 1x would read
  /// as the tap having done nothing at all.
  static const List<double> _readingSpeedStops = [1.0, 1.5, 2.0];

  void _increaseReadingSpeed() => _stepReadingSpeed(1);

  void _decreaseReadingSpeed() => _stepReadingSpeed(-1);

  /// Moves [direction] stops (+1 or -1) through [_readingSpeedStops] from
  /// wherever the session's actual speed currently sits — read off
  /// `PlaybackStateRepository` itself rather than a separate field kept in
  /// step with it, so this always continues from whatever Auto Scroll's own
  /// control last left it at, and vice versa.
  void _stepReadingSpeed(int direction) {
    final current = _playbackState.value.speed;
    final index = _readingSpeedStops.indexOf(current);
    final nextIndex = (index == -1 ? 0 : index + direction).clamp(
      0,
      _readingSpeedStops.length - 1,
    );
    final nextSpeed = _readingSpeedStops[nextIndex];
    if (nextSpeed == current) return;
    HapticFeedback.selectionClick();
    unawaited(_playbackState.setSpeed(nextSpeed));
  }

  /// Aims [_autoScrollTicker] at the end of the Mushaf from wherever it
  /// currently stands, at the constant pace.
  ///
  /// Called whenever the reason to be running again is freshly established
  /// — on start, once a hold on the reader's own drag lets go, and after a
  /// rotation's refit has settled the continuous list under its new extent
  /// — rather than the ticker being left to find its own way there, so a
  /// pace stated in "seconds per page" stays true to that even though the
  /// window's own shape, and so a page's own pixel height, can have just
  /// changed.
  /// The unit the reader is travelling through, re-resolved only when they
  /// have genuinely left the one it was pinned to — a hand drag out of it,
  /// the "Next …" button, a jump from search or the index.
  ///
  /// Serves both views: Auto Scroll measures its travel limit against this
  /// ([_segmentTravelLimit]), and the paginated view its page turns
  /// ([_segmentBoundaryPage]).
  ///
  /// Deliberately re-read from [_currentPage] on every call rather than being
  /// cached against a layout: a rotation reshapes every page in the list, and
  /// what the reader is looking at afterwards is whatever [_currentPage] now
  /// says — see [_onContinuousScrollChanged], which recomputes it from the
  /// list's own pixels under the new extent.
  ReadingSegment? _resolveCurrentSegment() {
    final mode = _scrollingMode;
    if (mode == null || !mode.snapsToBoundaries) return null;

    final pinned = _autoScrollSegment;
    if (pinned != null &&
        _currentPage >= pinned.startPage &&
        _currentPage <= pinned.endPage) {
      return pinned;
    }
    final resolved = _segments.containing(_currentPage);
    _autoScrollSegment = resolved;
    return resolved;
  }

  /// How far the ticker may travel before the session has read its unit out,
  /// or null when the reading mode hasn't resolved yet.
  ///
  /// Measured to the *foot* of the unit's last page reaching the foot of the
  /// viewport: the reader has then seen all of that page, which is what
  /// finishing a Juz' means — stopping at its last page's top would leave the
  /// page unread. Recomputed from the live [extent], [viewport] and
  /// [maxExtent] on every call, so a rotation's differently-shaped page is
  /// measured under its new shape rather than a remembered one.
  /// The unit whose end currently limits Auto Scroll's list: the one being
  /// read, or — once the reader has tapped "Next …" at its end — the one
  /// after it, so scrolling simply carries on through the old boundary.
  ReadingSegment? _limitingSegment() {
    final segment = _resolveCurrentSegment();
    if (segment != null && identical(segment, _unlockedSegment)) {
      return _segments.after(segment);
    }
    return segment;
  }

  double? _segmentTravelLimit({
    required double extent,
    required double viewport,
    required double maxExtent,
  }) {
    final segment = _limitingSegment();
    if (segment == null) return null;
    return ((segment.endPage * extent) - viewport).clamp(0.0, maxExtent);
  }

  /// How far down the reader's own hand may carry Auto Scroll's list — the
  /// same unit's end the ticker stops at ([_segmentTravelLimit]) — or null
  /// when nothing holds it: no drag in progress, free-scroll mode, or a unit
  /// that runs to the end of the Mushaf.
  ///
  /// Applied only while the reader is dragging or flinging
  /// ([_autoScrollHeld]): programmatic moves — the "Next …" slide, a
  /// recitation's follow, search and index jumps — were asked for by name
  /// and pass straight through, as in the paginated view's
  /// [_segmentBoundaryPage].
  double? _continuousDragLimit(ScrollMetrics position) {
    if (!_autoScrollHeld || !_autoScrollViewActive) return null;
    final extent = _continuousItemExtent;
    if (extent == null || extent <= 0) return null;
    final segment = _limitingSegment();
    if (segment == null || _segments.after(segment) == null) return null;
    return _segmentTravelLimit(
      extent: extent,
      viewport: position.viewportDimension,
      maxExtent: position.maxScrollExtent,
    );
  }

  /// The unit whose end Auto Scroll's list is resting on — its last page
  /// read to the foot of the window — or null when the list is anywhere
  /// else, or the unit has no next one to offer.
  ReadingSegment? _continuousSegmentAtEnd() {
    if (!_autoScrollViewActive || !_continuousScrollController.hasClients) {
      return null;
    }
    final extent = _continuousItemExtent;
    if (extent == null || extent <= 0) return null;
    final segment = _limitingSegment();
    if (segment == null || _segments.after(segment) == null) return null;
    final position = _continuousScrollController.position;
    final limit = _segmentTravelLimit(
      extent: extent,
      viewport: position.viewportDimension,
      maxExtent: position.maxScrollExtent,
    );
    if (limit == null || position.pixels < limit - 0.5) return null;
    return segment;
  }

  void _resumeAutoScrollTicker() {
    if (!_isAutoScrolling || !_continuousScrollController.hasClients) return;
    // Recitation is this scroll's own clock for as long as it is actually
    // playing — see [_followPlaybackInAutoScroll] and [_onPlaybackChanged]
    // — so every call site that would otherwise (re-)start the
    // constant-pace ticker here (a fresh session, a hold letting go, a
    // rotation's refit, a speed change) leaves it stood down instead,
    // rather than each having to know to check this on its own. The session
    // itself stays "running" ([_isAutoScrolling] untouched) — only the
    // ticker's own guessed pace is what stands aside.
    if (_isAudioActivelyPlaying) return;
    final position = _continuousScrollController.position;
    final maxExtent = position.maxScrollExtent;
    final extent =
        _continuousItemExtent ??
        _continuousLayoutFor(MediaQuery.sizeOf(context)).extent;

    // In a mode that reads by a unit, the session's own end is that unit's
    // last page, not the Mushaf's — see [_segmentTravelLimit]. A unit whose
    // end *is* the end of the Mushaf is still the end of the Mushaf: there is
    // no next one to offer, so it is reported as such.
    final segmentLimit = _segmentTravelLimit(
      extent: extent,
      viewport: position.viewportDimension,
      maxExtent: maxExtent,
    );
    final target = segmentLimit ?? maxExtent;
    final stop = (segmentLimit != null && segmentLimit < maxExtent - 0.5)
        ? _AutoScrollStop.endOfSegment
        : _AutoScrollStop.endOfMushaf;

    final remaining = target - _autoScrollTicker.value;
    if (remaining <= 0.5) {
      _pauseAutoScroll(reason: stop);
      return;
    }

    final pixelsPerSecond = extent / _autoScrollSpeed.secondsPerPage.inSeconds;
    final legDuration = Duration(
      milliseconds: (remaining / pixelsPerSecond * 1000).round(),
    );

    // whenCompleteOrCancel fires whether this leg arrived at [maxExtent] or
    // was cut short by a hold's stop() — the ticker's own value, compared
    // against the target this particular leg was aimed at, is what tells the
    // two apart. A leg cut short needs nothing further here: whatever
    // interrupted it (a hold letting go, a rotation's refit) already calls
    // this method again once it is ready to.
    _autoScrollTicker
        .animateTo(target, duration: legDuration)
        .whenCompleteOrCancel(() {
          if (!mounted || !_isAutoScrolling) return;
          if ((_autoScrollTicker.value - target).abs() < 0.5) {
            _pauseAutoScroll(reason: stop);
          }
        });
  }

  /// Mirrors [_autoScrollTicker]'s value onto the continuous list's own
  /// scroll position, every frame it moves — the one link between the two
  /// controllers, and the reason a manual drag (which only ever touches
  /// [_continuousScrollController] directly) does not have to fight this
  /// ticker for the list: nothing here claims it back on the ticker's
  /// behalf, [_onContinuousScrollNotification] does that explicitly, with a
  /// plain `stop()`.
  void _onAutoScrollTick() {
    if (!_continuousScrollController.hasClients) return;
    final maxExtent = _continuousScrollController.position.maxScrollExtent;
    _continuousScrollController.jumpTo(
      _autoScrollTicker.value.clamp(0.0, maxExtent),
    );
  }

  /// The continuous list settled at a new place — read off its own pixels
  /// into the page number and the fraction the rest of the reader (the title,
  /// the bookmark action, the progress hairline, a rotation's refit) works in.
  void _onContinuousScrollChanged() {
    if (!_autoScrollViewActive) return;
    final extent = _continuousItemExtent;
    if (extent == null ||
        extent <= 0 ||
        !_continuousScrollController.hasClients) {
      return;
    }
    final position = _continuousScrollController.position;

    // A ListView's max scroll extent is `pageCount * extent - viewportHeight`,
    // not `(pageCount - 1) * extent` — the two only agree when a page happens
    // to be exactly as tall as the viewport. Whenever the viewport is taller
    // (the common case: a Mushaf page's own shape is wider than it is tall
    // relative to most phone screens), the list runs out of room to scroll
    // before the last page's *top* ever reaches the viewport's top, and
    // `offset / extent` alone would call the reader one page short of where
    // they plainly are — at the very end of the Mushaf, with nothing left
    // below to scroll to. Being at that edge is itself the answer.
    //
    // The same half pixel of slack applies between pages: a page placed
    // exactly at its top (a rotation's refit, a jump) sits at an offset built
    // as `index * extent`, and float rounding can land that a hair short —
    // which `floor` alone would read as the page before it.
    final raw = (position.pixels + _continuousLeadFor(extent)) / extent;
    final page = position.pixels >= position.maxScrollExtent - 0.5
        ? Mushaf.lastPage
        : Mushaf.clampPage((raw + 0.5 / extent).floor() + 1);
    _continuousPageFraction = (raw - (page - 1)).clamp(0.0, 1.0);
    if (page == _currentPage) return;
    setState(() => _currentPage = page);
    _prefetchAround(page);
    context.read<ReadingProgressProvider>().updateCurrentPage(page);
    _updateActiveSessionPosition(page);
  }

  /// The reader's own hand on the list — a real drag, distinguished from a
  /// programmatic jump (Auto-Scroll's own ticks, a rotation's refit) by
  /// carrying drag details, which only an actual touch produces.
  bool _onContinuousScrollNotification(ScrollNotification notification) {
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _autoScrollHeld = true;
      // Stopped outright, not merely noted: left running, the ticker would
      // call jumpTo on its very next frame and rip the position out from
      // under the finger that just took hold of it.
      if (_isAutoScrolling) _autoScrollTicker.stop(canceled: false);
      // The "Next …" offer is left standing: a drag can no longer carry the
      // reader past the unit's end (see [_continuousDragLimit]), so the
      // button is still their only way on. Drag end re-decides it.
      // No [_revealBar] here: a drag is a swipe, and a swipe never brings
      // hidden chrome back — only a tap does.
    } else if (notification is ScrollEndNotification) {
      // Guarded on the hold rather than fired unconditionally: a
      // programmatic end (Auto-Scroll's own jumps included) never set the
      // hold in the first place, so there is nothing here for it to release.
      if (_autoScrollHeld) {
        _autoScrollHeld = false;
        // A drag that ends while the recitation is sounding is the reader
        // choosing where to be — to re-read, or to read on ahead. Suspend
        // the playback-follow so it does not glide the list straight back
        // onto the recited ayah; [_followPlaybackInAutoScroll] picks it up
        // again once the recitation is back near where they stopped.
        if (_isAudioActivelyPlaying) _autoScrollFollowSuspended = true;
        // Brings the ticker to wherever the reader actually let the list go
        // — which may not be where its own arithmetic would have placed it
        // — and picks the pace back up from there.
        if (_continuousScrollController.hasClients) {
          _autoScrollTicker.value = _continuousScrollController.offset;
        }
        // Held at the unit's end, the drag stops there and the offer goes
        // up, whether or not a session is running; let go anywhere else and
        // it comes down. A running session at the end pauses itself in
        // [_resumeAutoScrollTicker] and raises the same offer.
        final atEnd = _continuousSegmentAtEnd();
        if (!identical(atEnd, _finishedSegment)) {
          // A running session gives its own buzz as it pauses below.
          if (atEnd != null && !_isAutoScrolling) {
            HapticFeedback.lightImpact();
          }
          setState(() {
            _finishedSegment = atEnd;
            _offerRaisedByHand = atEnd != null && !_isAutoScrolling;
          });
        }
        _resumeAutoScrollTicker();
      }
      _scheduleBarHide();
    }
    // Only ever observed: nothing above claims the scroll for itself.
    return false;
  }

  /// A rotation, or any other change of window width, changes what one item's
  /// height is — [_continuousLayoutFor] is a function of it. The list itself
  /// shrugs this off (a `ListView` simply re-lays-out taller or shorter
  /// items), but the *scroll position*, being pixels, does not: it has to be
  /// re-aimed at the same [_continuousPageFraction] under the new extent, or
  /// the reader lands somewhere else on the page they were reading.
  void _refitContinuousListIfNeeded(double newExtent) {
    final previous = _continuousItemExtent;
    _continuousItemExtent = newExtent;
    if (!_autoScrollViewActive || previous == null) return;
    if ((newExtent - previous).abs() < 0.5) return;

    // While audio is playing, the recited ayah is the anchor — not the
    // fraction of the page the list happened to be showing, which a rotation's
    // taller or shorter page has moved that verse right out of. Hand the
    // re-aim to the playback follow: it knows the ayah's real position on its
    // page and glides onto it, and forcing [_lastFollowedAyah] null makes it
    // treat this as a fresh follow rather than "same ayah, nothing to do".
    // Deferred a frame so the list has relaid itself out at the new extent —
    // and so knows its own new [maxScrollExtent] — first.
    final playingAyah = _playbackState.value.currentAyah;
    if (_isAudioActivelyPlaying && playingAyah != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_autoScrollViewActive) return;
        _lastFollowedAyah = null;
        _followPlaybackInAutoScroll(playingAyah.surah, playingAyah.ayah);
      });
      return;
    }

    final target =
        (_currentPage - 1 + _continuousPageFraction) * newExtent -
        _continuousLeadFor(newExtent);
    // Deferred a frame: the list has to have relaid itself out at the new
    // extent — and so know its own new [maxScrollExtent] — before a jump
    // against it can be trusted to land in range rather than being clamped
    // against the stale one.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_continuousScrollController.hasClients) return;
      final clamped = target.clamp(
        0.0,
        _continuousScrollController.position.maxScrollExtent,
      );
      _continuousScrollController.jumpTo(clamped);
      if (_isAutoScrolling) {
        // Re-aimed under the new extent rather than left to arrive wherever
        // the old leg's target pixel now falls: that target was worked out
        // against the shape the window had a frame ago, so the pace it
        // implied no longer means "one page" under the new one.
        _autoScrollTicker.value = clamped;
        _resumeAutoScrollTicker();
      }
    });
  }

  /// The reader is a full-bleed, edge-to-edge page in every orientation:
  /// every reading mode — paginated, Subac and Auto Scroll alike — hands its
  /// chrome (the top bar, the bottom navigation bar and the reciter bar
  /// between them) to one shared overlay drawn *over* the Mushaf page rather
  /// than reserving a fixed band of it.
  ///
  /// This used to be false while an old, since-removed search mode needed
  /// the ordinary fixed [AppBar] and its keyboard-aware layout. The bar's own
  /// inline search (see [ReaderTopBar.searchActive]) needs no such thing — it
  /// is still the floating overlay capsule, just with its row swapped for a
  /// field — so there is no longer any state of this screen in which the
  /// chrome is not the overlay. The getter is kept as the name for that fact
  /// rather than deleted, because every call site reads better asking for it
  /// than asserting it.
  bool get _immersiveChrome => true;

  /// Whether the *edge strips* turn the chrome on and off rather than turning
  /// the page — true only in landscape, where a swipe is left as the one way
  /// to turn a leaf and the strips are freed for this instead. In portrait a
  /// tap on a strip still turns the page (see the edge zones in
  /// [_paginatedBody]); there the chrome answers only to a tap on the page
  /// itself, through [_onPaginatedPageTap].
  bool get _edgeTapTogglesBars => _isLandscape;

  /// Whether something on screen is actively using the chrome and the
  /// auto-hide countdown must not run: a running Auto Scroll session is
  /// carrying the reader's position (Surah, Juz', page) onward on its own,
  /// with no tap of its own to bring the indicators back if they went; and
  /// audio actively playing keeps them up for the same reason — a reader
  /// listening to recitation should not lose the very controls they might
  /// reach for.
  ///
  /// Pushed into the controller rather than consulted at each call site, so
  /// there is one answer to "may the chrome time out right now?" instead of
  /// one per caller.
  void _holdChromeOpenIfBusy() {
    _chrome.holdOpen =
        (_autoScrollViewActive && _isAutoScrolling) || _isAudioActivelyPlaying;
  }

  /// A single tap on either side strip in landscape, or on the page itself in
  /// any orientation: hides the chrome if it is showing, brings it back if it
  /// is hidden. The middle of the page still does its own job first where it
  /// has one (pause/resume in Auto Scroll, clearing a selection in reading);
  /// this is only reached once that job has nothing to do.
  ///
  /// Behaves exactly the same whether or not audio is actively playing — the
  /// mini player is a piece of this same chrome now (see
  /// [AudioMiniPlayerBar.visible]), so an ordinary touch on the page hides
  /// and reveals it right along with the top bar and bottom nav, the same as
  /// every other reader control, rather than being singled out to stay put.
  void _toggleImmersiveBars() {
    // A tap on the page while the field is open reads as tapping away from
    // it, not as the ordinary chrome toggle — the reader is dismissing
    // search, not asking to see less of it.
    if (_searchActive) {
      _deactivateSearch();
      return;
    }
    // Every tap flips the chrome: visible → hidden, hidden → visible (which
    // also restarts the idle countdown, see [ReaderChromeController]).
    _chrome.toggle();
  }

  /// A plain tap on a paginated page. A tap that has a selection to clear
  /// clears it and stops there; otherwise it works the chrome toggle (see
  /// [_toggleImmersiveBars]), so a tap anywhere in the middle of the page —
  /// not just the side strips, which in landscape do the same job — brings
  /// the bars back, and the next tap hides them again.
  void _onPaginatedPageTap(int pageNumber) {
    final layer = _ayahLayerKeyFor(pageNumber).currentState;
    if (layer?.hasSelection ?? false) {
      layer!.clearSelection();
      return;
    }
    if (_immersiveChrome) _toggleImmersiveBars();
  }

  /// Brings the chrome back and restarts its countdown — called wherever
  /// something other than a direct tap earns the reader a fresh look at it (a
  /// rotation, recitation starting). Deliberately never called for an
  /// ordinary page turn — see [_onPageChanged] — since a swipe must leave
  /// whatever chrome state it found untouched.
  void _revealBar() {
    _holdChromeOpenIfBusy();
    _chrome.show();
  }

  /// Re-arms the countdown that takes the chrome away again, honouring
  /// whatever is currently holding it open — see [_holdChromeOpenIfBusy].
  void _scheduleBarHide() {
    _holdChromeOpenIfBusy();
    if (_chrome.holdOpen || !_isTopBarVisible) return;
    _chrome.show();
  }

  /// The Mushaf moved under the reader's thumb by [delta] logical pixels,
  /// positive when travelling forward through it. Travelling on down the page
  /// takes the chrome away; scrolling back up brings it back. Routed through
  /// the controller so the threshold that decides "this is a direction, not
  /// jitter" is stated once.
  void _onChromeScrollDelta(double delta) {
    if (_isAudioActivelyPlaying) return;
    _chrome.onScrollDelta(delta);
  }

  // ---- search -------------------------------------------------------------

  /// Long enough that typing a word does not fire a query per keystroke,
  /// short enough that the results feel like they are following the typing.
  static const Duration _searchDelay = Duration(milliseconds: 300);

  /// A tap on the pill: the row morphs into a focused field (see
  /// [ReaderTopBar.searchActive]) and its results drop down beneath the bar,
  /// over the page — the reader never leaves the reader for this. Holds the
  /// chrome open the same way recitation does, since a bar that faded away
  /// mid-search would take the field with it.
  void _activateSearch() {
    _chrome.holdOpen = true;
    _chrome.show();
    setState(() => _searchActive = true);
  }

  /// Ends the search and folds the field back into the pill, discarding
  /// whatever was typed — the same contract a cancelled [TextField] anywhere
  /// else in the app has.
  void _deactivateSearch() {
    _searchDebounce?.cancel();
    _searchFocus.unfocus();
    _searchField.clear();
    _chrome.holdOpen = false;
    setState(() {
      _searchActive = false;
      _searchResults = const [];
      _isSearching = false;
    });
    _scheduleBarHide();
  }

  void _onSearchChanged(String query) {
    _searchDebounce?.cancel();
    // A page number is answered by its own row (see [_searchResultsPanel]),
    // not by a verse search for the digits.
    if (query.trim().isEmpty || QuranPageJumpResult.pageIn(query) != null) {
      _searchToken++;
      setState(() {
        _searchResults = const [];
        _isSearching = false;
      });
      return;
    }
    setState(() => _isSearching = true);
    _searchDebounce = Timer(_searchDelay, () => _runSearch(query));
  }

  Future<void> _runSearch(String query) async {
    final token = ++_searchToken;
    final results = await context.read<QuranMetadataRepository>().searchAyahs(
      query,
    );
    if (!mounted || token != _searchToken) return;
    setState(() {
      _searchResults = results;
      _isSearching = false;
    });
  }

  /// Enter in the field: a valid page number turns straight to that page; an
  /// out-of-range one stays put with the range showing; anything else
  /// searches the verses as typing does.
  void _onSearchSubmitted(String query) {
    final page = QuranPageJumpResult.pageIn(query);
    if (page == null) {
      _onSearchChanged(query);
      return;
    }
    if (Mushaf.containsPage(page)) {
      _selectSearchPage(page);
    } else {
      // Keyboard stays up so the reader can correct the number.
      _searchFocus.requestFocus();
    }
  }

  /// A page-number row tapped (or submitted): turns there and closes the
  /// search, as a verse result does.
  void _selectSearchPage(int page) {
    _deactivateSearch();
    _navigateToPage(page);
  }

  /// A result tapped: turns to its page exactly as following a bookmark
  /// does, then closes the search the way [_deactivateSearch] always does.
  void _selectSearchResult(Ayah ayah) {
    final page = context.read<QuranMetadataRepository>().pageForAyah(
      ayah.surahId,
      ayah.ayahNumber,
    );
    _deactivateSearch();
    _navigateToPage(page);
  }

  /// The results panel dropping down beneath the top bar, or null once there
  /// is nothing to show for it — no panel at all rather than an empty one,
  /// the same way the field's own hint text stands in for a blank query.
  Widget? _searchResultsPanel() {
    if (!_searchActive || _searchField.text.trim().isEmpty) return null;
    final repository = context.read<QuranMetadataRepository>();
    final page = QuranPageJumpResult.pageIn(_searchField.text);
    if (page != null) {
      return QuranPageJumpResult(
        page: page,
        surahName: Mushaf.containsPage(page)
            ? repository.getSurahForPage(page).localizedName(context.l10n)
            : null,
        onSelect: _selectSearchPage,
      );
    }
    return QuranSearchResults(
      results: _searchResults,
      isSearching: _isSearching,
      surahs: repository.getSurahs(),
      onSelect: _selectSearchResult,
    );
  }

  // ---- Translation Mode --------------------------------------------------

  /// The Translation row in [ToolsScreen] — see [_openTools].
  void _toggleTranslationMode() {
    if (_translationViewActive) {
      _exitTranslationView();
    } else {
      _enterTranslationView();
    }
  }

  /// Switches from the Mushaf to the continuous translation list, ending any
  /// clashing mode first (Auto Scroll and Subac are mutually exclusive with
  /// this). Persists the choice and kicks off the editions load. This view is
  /// a pure reading surface — it is not wired to audio.
  void _enterTranslationView() {
    if (_translationViewActive) return;
    if (_subac?.isActive ?? false) unawaited(_subac!.stop());
    if (_autoScrollViewActive) _endAutoScrollSession();

    setState(() => _translationViewActive = true);
    _chrome.show();
    final provider = context.read<TranslationProvider>();
    unawaited(provider.setMode(ReaderContentMode.translation));
    unawaited(provider.loadEditions());
  }

  /// Returns to the paginated Mushaf, laid out on [toPage] (or wherever the
  /// verse list last was). A fresh [PageController] seeded there, the same
  /// technique [_endAutoScrollSession] uses, so the leaf view opens already on
  /// the right page instead of flashing through a stale one.
  void _exitTranslationView({int? toPage}) {
    if (!_translationViewActive) {
      if (toPage != null) _goToPage(toPage);
      return;
    }
    final target = Mushaf.clampPage(toPage ?? _currentPage);
    _pageController.dispose();
    _pageController = PageController(initialPage: target - 1);
    setState(() {
      _translationViewActive = false;
      _currentPage = target;
    });
    unawaited(
      context.read<TranslationProvider>().setMode(ReaderContentMode.mushaf),
    );
    context.read<ReadingProgressProvider>().updateCurrentPage(target);
    _updateActiveSessionPosition(target);
    _revealBar();
    _scheduleBarHide();
  }

  /// Turns to a page from search / Go To Page / a bookmark — leaving
  /// Translation Mode first if it is showing, since the target is a Mushaf
  /// page.
  void _navigateToPage(int page) {
    if (_translationViewActive) {
      _exitTranslationView(toPage: page);
    } else {
      _goToPage(page);
    }
  }

  /// The verse list reported a new top verse — keep [_currentPage] (and with
  /// it the app bar title, the bookmark action and reading progress) in step.
  void _onTranslationVisibleAyahChanged(int surah, int ayah) {
    final page = context.read<QuranMetadataRepository>().pageForAyah(
      surah,
      ayah,
    );
    _readingSessions?.updatePosition(page: page, surah: surah, ayah: ayah);
    if (page == _currentPage) return;
    setState(() => _currentPage = page);
    context.read<ReadingProgressProvider>().updateCurrentPage(page);
  }

  Widget _translationBody() {
    final page = context.read<QuranMetadataRepository>().getPage(_currentPage);
    return TranslationView(
      initialSurah: page.startSurahId,
      initialAyah: page.startAyahNumber,
      onVisibleAyahChanged: _onTranslationVisibleAyahChanged,
    );
  }

  // ---- Subac --------------------------------------------------------------

  /// True while the range's audio is downloading, between the tap on
  /// Memorize and the session actually starting.
  ///
  /// Lifted here from the top bar's old `_SubacButton`, which owned this
  /// state itself. Subac is reached from the bottom bar's Memorize
  /// destination now, and a destination cannot hold a preparing flag across
  /// the route it opens — the screen can.
  bool _subacPreparing = false;

  /// The phase last seen by [_onSubacChanged], so a turn change buzzes once.
  SubacPhase? _lastSubacPhase;

  /// Memorize: end a running Subac session, or start one over the range
  /// picked in Settings ("Subac Options" → Range), resolved against the
  /// current page. The whole of the old button's [_SubacButtonState._onTap],
  /// unchanged but for where it keeps [_subacPreparing].
  Future<void> _toggleSubacFromNav() async {
    // A group Subac owns this page; a solo one would clash with it.
    if (widget.groupSubac != null) return;
    // `_subac` directly, not `context.read<SubacController>()`: that
    // provider is registered by this screen's own `build()`, as a *child*
    // of the element this method's `context` refers to — so reading it
    // through `context` here would look for an ancestor that is actually a
    // descendant, and throw. The field already holds the same instance.
    final subac = _subac!;
    if (subac.isActive) {
      await subac.stop();
      return;
    }
    if (_subacPreparing) return;
    // Awaited: the lesson shares the mic, which must be free before Subac.
    if (_hifzActive) await _hifz!.stop();
    if (_tasmeeActive) await _tasmee!.stop();
    if (!mounted) return;

    final metadata = context.read<QuranMetadataRepository>();
    final settings = context.read<AppSettings>();
    final bounds = SubacRangeResolver(metadata).forStart(
      settings.getSubacRangeMode(),
      settings.getSubacStartFrom(),
      _currentPage,
    );
    if (bounds == null) {
      // No metadata to build the range from — nothing to start.
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(context.l10n.readerSubacUnavailable)),
        );
      return;
    }

    final reciterStarts = settings.getSubacReciterStarts();

    setState(() => _subacPreparing = true);
    final ready = await downloadSubacRange(context, subac, bounds);
    if (!mounted) return;
    setState(() => _subacPreparing = false);
    if (!ready) return;
    await subac.start(
      SubacSetup(
        start: bounds.start,
        end: bounds.end,
        reciterStarts: reciterStarts,
      ),
    );
  }

  // ---- build --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final colors = MushafColors.of(context);
    // Each Mushaf has its own page shape: a switch on the Page Type screen
    // rebuilds the reader so every page box reads the new one.
    context.select<MushafPageStore, MushafPageType>((store) => store.pageType);

    // Provided here rather than app-wide: Subac is a reading activity that
    // belongs to this screen and ends when it closes. Everything below —
    // the app bar's Subac button, the reciter bar, the ayah curtain — reads
    // it from here.
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SubacController>.value(value: _subac!),
        ListenableProvider<SubacView>.value(value: _subacView),
        if (widget.groupSubac case final group?) ...[
          ChangeNotifierProvider<GroupSubacController>.value(value: group),
          ChangeNotifierProvider<GroupSubacReciter>.value(
            value: _groupReciter!,
          ),
        ],
        ChangeNotifierProvider<HifzController>.value(value: _hifz!),
        ChangeNotifierProvider<TasmeeController>.value(value: _tasmee!),
      ],
      // Its own mini player stands in for the app-wide now-playing bar.
      child: OwnNowPlayingPlayer(shown: true, child: _buildReader(colors)),
    );
  }

  Widget _buildReader(MushafColors colors) {
    return VolumeKeyNavigation(
      // Off outside the paginated view: Auto Scroll travels the Mushaf on
      // its own ticker, and search is a moment for typing, not for turning
      // pages — the same pair of conditions the edge tap zones are shown
      // under.
      enabled:
          context.watch<ReadingPreferencesProvider>().volumeKeyNavigation &&
          !_autoScrollViewActive &&
          !_translationViewActive,
      onVolumeUp: _goToNextPage,
      onVolumeDown: _goToPreviousPage,
      child: PopScope(
        // Search used to make this conditional: back meant "leave search"
        // while the field was open in the bar. Search is a route of its own
        // now, so it pops itself and back here only ever means "leave the
        // reader".
        onPopInvokedWithResult: (didPop, _) {
          context.read<ReadingProgressProvider>().commitCurrentPage(
            _currentPage,
          );
        },
        // Any finger on the screen shows the bars and holds them while it is
        // down; lifting it starts the 5s idle countdown. Translucent, so it
        // only observes and never steals a scroll, tap or long press.
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => _chrome.onPointerDown(),
          onPointerUp: (_) => _chrome.onPointerUp(),
          onPointerCancel: (_) => _chrome.onPointerUp(),
          child: Scaffold(
            backgroundColor: colors.pageBackground,
            // The soft keyboard must overlay the reader, never resize it:
            // with the default (true) the body shrinks by the keyboard inset
            // and the Mushaf page is squashed.
            resizeToAvoidBottomInset: false,
            // Neither `appBar:` nor `bottomNavigationBar:` — both would take
            // a band out of the page to stand in. Every piece of the reader's
            // chrome is an overlay inside `_body` instead (see the outer
            // `Stack` there), so the Mushaf keeps the full height, edge to
            // edge, in every mode and every orientation, and the chrome
            // slides over it rather than resizing it.
            body: _body(colors),
          ),
        ),
      ),
    );
  }

  /// The offer to read on into the next unit, or null when there is nothing
  /// to offer — a session still running, or the last unit of the Mushaf, past
  /// which there is no next one.
  ///
  /// Deliberately not tied to [_isTopBarVisible] the way [_bottomBar] is:
  /// this is the one control the reader *must* reach to carry on, and the
  /// bars themselves fade away on their own after a few seconds (see
  /// [_scheduleBarHide]) — riding that flag would leave a stopped session
  /// with no visible way forward.
  Widget? _nextSegmentButton() {
    if (_translationViewActive) return null;
    final finished = _finishedSegment;
    final mode = _scrollingMode;
    if (finished == null || mode == null || !mode.snapsToBoundaries) {
      return null;
    }
    if (_segments.after(finished) == null) return null;

    return _NextSegmentButton(
      label: mode.nextLabel(context.l10n),
      onPressed: _goToNextSegment,
    );
  }

  /// The reader's top bar.
  ///
  /// Four actions, a theme switch and a title, on a floating glass capsule —
  /// see [ReaderTopBar]. It replaced an [AppBar] that had grown to as many as
  /// seven actions: Auto Scroll, Auto Scroll's speed, Subac, a translation
  /// picker, the translation toggle, bookmark and the overflow menu, plus a
  /// search field that took the title's place. None of that is gone — each
  /// now has its own real destination instead: Dark Mode is the bar's own
  /// switch, Auto Scroll and Audio are the floating quick-action buttons,
  /// Subac and Translation live under Tools, and AI Search/Go To
  /// Page/Settings are the only three actions left with nowhere else to go,
  /// behind the bar's own "More options".
  Widget _topBar() {
    return ReaderTopBar(
      visible: _isTopBarVisible,
      progress: _currentPage / Mushaf.pageCount,
      onMenu: () => showReaderIndexSheet(
        context,
        currentPage: _currentPage,
        onOpenPage: _navigateToPage,
      ),
      onGoToPage: _openGoToPage,
      onSettings: _openSettings,
      onHelp: () => HelpScreen.show(context),
      onToggleTheme: _toggleTheme,
      searchActive: _searchActive,
      searchController: _searchField,
      searchFocusNode: _searchFocus,
      onSearchActivate: _activateSearch,
      onSearchChanged: _onSearchChanged,
      onSearchSubmitted: _onSearchSubmitted,
      onSearchClose: _deactivateSearch,
      bookmarkAction: _BookmarkAction(pageNumber: _currentPage),
    );
  }

  /// Flips light/dark from the switch in the top bar.
  ///
  /// Holds the chrome open across the change: the whole screen repaints, and
  /// a bar that slid away mid-repaint would leave the reader no way to put it
  /// back without another tap.
  void _toggleTheme() {
    _revealBar();
    context.read<ThemeProvider>().toggleDarkMode(context);
    _scheduleBarHide();
  }

  /// The overflow menu's "Go to page" row: jump straight to a page, Surah or
  /// verse by number.
  /// Opens Settings, and makes sure the reader comes back to the very page
  /// it left. Nothing in Settings moves the reader, so the page held here is
  /// the one to be on — anything else showing on return (the leaf put back
  /// at the page the reader was first opened on while Settings covered it)
  /// is undone.
  Future<void> _openSettings() async {
    final page = _currentPage;
    await SettingsScreen.show(context);
    if (!mounted || _translationViewActive || _autoScrollViewActive) return;
    if (!_pageController.hasClients) return;
    final shown = _pageController.page?.round();
    if (shown == page - 1 && _currentPage == page) return;
    _pageController.jumpToPage(page - 1);
  }

  Future<void> _openGoToPage() async {
    final page = await GoToPageDialog.show(context, currentPage: _currentPage);
    if (page != null && mounted) _navigateToPage(page);
  }

  Widget _body(MushafColors colors) {
    final repository = context.read<QuranMetadataRepository>();
    final preferences = context.watch<ReadingPreferencesProvider>();
    final showPageInfo = preferences.showPageInfo;

    // bottom: false — when the keyboard appears the system inset collapses
    // MediaQuery.padding.bottom to zero, and a bottom-aware SafeArea would grow
    // the page by that amount, showing up as a small jump. The bottom inset is
    // applied by hand below from `viewPadding`, which the keyboard does *not*
    // collapse: the system navigation bar is on screen for the whole life of
    // the app, so the last line of the Mushaf has to clear it, and it has to
    // clear it by the same amount whether or not a field has focus.
    //
    // The two gap catchers below sit *outside* this SafeArea on purpose — see
    // their own doc comment for why the edge zones inside it are not, on
    // their own, enough once a side carries an inset.
    final safeArea = MediaQuery.paddingOf(context);
    // Not `padding` — see the note above on the keyboard.
    final systemBarInset = MediaQuery.viewPaddingOf(context).bottom;

    // Built once, positioned differently below depending on orientation —
    // see the `Positioned`/`Positioned.fill` split further down.
    final quickActions = ImmersiveQuickActions(
      visible:
          _isTopBarVisible &&
          (_isLandscape || !_isPlayerVisible) &&
          !_subacBusy &&
          !_tasmeeActive &&
          !_translationViewActive,
      showAudioButton: !_isLandscape,
      onAudioTap: _openListenMenu,
      onAutoScrollTap: _toggleAutoScroll,
      autoScrollActive: _autoScrollViewActive,
      trailing: _autoScrollViewActive
          ? SpeedDial(
              presets: [
                for (final speed in _AutoScrollSpeed.values) speed.multiplier,
              ],
              current: _autoScrollSpeed.multiplier,
              color: Theme.of(context).colorScheme.primary,
              onSurface: Theme.of(context).colorScheme.onSurface,
              onSelect: (multiplier) => _setAutoScrollSpeed(
                _AutoScrollSpeed.fromMultiplier(multiplier),
              ),
            )
          : null,
    );

    return Stack(
      children: [
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.only(bottom: systemBarInset),
            child: SafeArea(
              bottom: false,
              child: ColoredBox(
                color: colors.pageBackground,
                child: Stack(
                  children: [
                    Positioned.fill(
                      // Travelling down the Mushaf takes the chrome away;
                      // scrolling back up brings it back. Only a real drag
                      // counts — `dragDetails` is null for programmatic travel,
                      // which is what keeps Auto Scroll's own ticker, a page
                      // being animated to, and a Subac session turning to its
                      // verse from hiding the bars the reader never touched.
                      // Horizontal notifications are ignored: turning a leaf is
                      // not going anywhere in the page.
                      child: NotificationListener<ScrollUpdateNotification>(
                        onNotification: (notification) {
                          if (notification.dragDetails != null &&
                              notification.metrics.axis == Axis.vertical) {
                            _onChromeScrollDelta(notification.scrollDelta ?? 0);
                          }
                          return false;
                        },
                        child: _translationViewActive
                            ? _translationBody()
                            : _autoScrollViewActive
                            ? _continuousBody(repository, showPageInfo)
                            // The page keeps the whole screen whether or not
                            // the bars show: they slide in over it rather than
                            // squeezing it smaller, so a tap never resizes the
                            // page. The SafeArea and system-bar padding above
                            // already cover the status and gesture bars.
                            : _paginatedBody(repository, showPageInfo),
                      ),
                    ),
                    // Physical edge zones. These use tap-only recognizers, so a
                    // horizontal drag still reaches the PageView behind them.
                    //
                    // Absent in Auto Scroll's view along with the PageView they
                    // belong to: there is no leaf here for them to turn. Also
                    // absent while an ayah's selection toolbar is up — see
                    // [_ayahSelectionActive] — since the toolbar's Play button
                    // can sit right over the left strip.
                    if (!_autoScrollViewActive &&
                        !_translationViewActive &&
                        !_ayahSelectionActive) ...[
                      _EdgeTapZone(
                        alignment: Alignment.centerLeft,
                        width: _tapZoneWidth,
                        // Labelled in Mushaf terms, not screen terms: toward the
                        // left edge is the previous page however the device is
                        // laid out.
                        label: _edgeTapTogglesBars
                            ? context.l10n.readerToggleBars
                            : context.l10n.readerPreviousPage,
                        // In landscape a lone side tap is the show/hide
                        // toggle for both bars (see [_edgeTapTogglesBars]),
                        // and page turns fall to the swipe. In portrait a
                        // touch here turns no page — the reader asked that
                        // only a swipe (or the volume keys) do — but a screen
                        // reader's "Previous page" still does, and never
                        // during a Subac session,
                        // where the session drives the page itself (see
                        // [_onSubacChanged]) and a stray tap turning it out
                        // from under the session read as pages "swapping" on
                        // their own.
                        onTap: _edgeTapTogglesBars
                            ? _toggleImmersiveBars
                            : (_canGoPrevious && !_pageTurnLocked
                                  ? _goToPreviousPage
                                  : null),
                        onTouch: _edgeTapTogglesBars
                            ? _toggleImmersiveBars
                            : null,
                        onDoubleTap: _isAudioActivelyPlaying
                            ? () {
                                _flashDoubleTapArrow(_DoubleTapDirection.left);
                                _decreaseReadingSpeed();
                              }
                            : null,
                      ),
                      _EdgeTapZone(
                        alignment: Alignment.centerRight,
                        width: _tapZoneWidth,
                        label: _edgeTapTogglesBars
                            ? context.l10n.readerToggleBars
                            : context.l10n.readerNextPage,
                        onTap: _edgeTapTogglesBars
                            ? _toggleImmersiveBars
                            : (_canGoNext && !_pageTurnLocked
                                  ? _goToNextPage
                                  : null),
                        onTouch: _edgeTapTogglesBars
                            ? _toggleImmersiveBars
                            : null,
                        onDoubleTap: _isAudioActivelyPlaying
                            ? () {
                                _flashDoubleTapArrow(_DoubleTapDirection.right);
                                _increaseReadingSpeed();
                              }
                            : null,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        // Plugs the strip SafeArea above insets the reader away from, on
        // whichever side actually carries one — a rotated status bar or a
        // camera cutout can land on either edge in landscape, and while
        // SafeArea is right to keep the page, [_EdgeTapZone] and the Auto
        // Scroll speed zones clear of it, a thumb reaching for the edge has
        // no way to know that boundary just moved inward. Nothing renders
        // here at all when a side has no inset (the ordinary case, and
        // every case in portrait), so this never duplicates coverage the
        // in-box zones already have.
        if (!_ayahSelectionActive && safeArea.left > 0)
          _EdgeGestureGapCatcher(
            alignment: Alignment.centerLeft,
            width: safeArea.left,
            // A touch turns no page here either — see the edge zones.
            onTap: _edgeTapTogglesBars ? _toggleImmersiveBars : null,
            onDoubleTap: _autoScrollViewActive
                ? () {
                    _flashDoubleTapArrow(_DoubleTapDirection.left);
                    _decreaseAutoScrollSpeed();
                  }
                : _isAudioActivelyPlaying
                ? () {
                    _flashDoubleTapArrow(_DoubleTapDirection.left);
                    _decreaseReadingSpeed();
                  }
                : null,
          ),
        if (!_ayahSelectionActive && safeArea.right > 0)
          _EdgeGestureGapCatcher(
            alignment: Alignment.centerRight,
            width: safeArea.right,
            // A touch turns no page here either — see the edge zones.
            onTap: _edgeTapTogglesBars ? _toggleImmersiveBars : null,
            onDoubleTap: _autoScrollViewActive
                ? () {
                    _flashDoubleTapArrow(_DoubleTapDirection.right);
                    _increaseAutoScrollSpeed();
                  }
                : _isAudioActivelyPlaying
                ? () {
                    _flashDoubleTapArrow(_DoubleTapDirection.right);
                    _increaseReadingSpeed();
                  }
                : null,
          ),
        // Confirms which edge a double tap just landed on — see
        // _flashDoubleTapArrow. Anchored to this outer Stack rather than
        // nested inside the SafeArea-bound one below: a double tap can land
        // in the true-edge gap catchers above just as often as in the
        // in-box zones, and the arrow needs to show up wherever the tap
        // actually was, not wherever the safe content happens to start.
        // Ignoring pointers of its own: it is feedback laid over the
        // gesture detectors, not a second target competing with them.
        //
        // No longer gated on [_autoScrollViewActive]: ordinary reading's own
        // edge zones flash this same arrow for a recitation-speed change
        // now too (see [_increaseReadingSpeed]/[_decreaseReadingSpeed]) —
        // [_doubleTapArrowSide] is never set anywhere else, so its own
        // null-check is already the only gate this needs.
        if (_doubleTapArrowSide != null)
          Positioned(
            top: 0,
            bottom: 0,
            left: _doubleTapArrowSide == _DoubleTapDirection.left ? 0 : null,
            right: _doubleTapArrowSide == _DoubleTapDirection.right ? 0 : null,
            width: _tapZoneWidth * 2,
            child: IgnorePointer(
              child: Center(
                child: FadeTransition(
                  opacity: _doubleTapArrowController,
                  child: _DoubleTapArrow(direction: _doubleTapArrowSide!),
                ),
              ),
            ),
          ),
        // Clear of the navigation bar and the system inset below that, which
        // changes with the orientation. `_navInset` is the bottom nav's own
        // band while it is showing, and falls back to the raw system inset
        // once the chrome (and the nav with it) hides.
        //
        // TEMPORARY: the reciter bar is out of the tree while
        // `reciter_picker_sheet.dart` is being restored (see conversation) —
        // once it's back, re-wire `_bottomBar()` (ReaderReciterBar) here, above
        // the nav rather than in its place.
        if (_nextSegmentButton() case final button?)
          Positioned.fill(
            child: _DraggableFloat(
              position: _nextButtonPosition,
              onMoved: (position) => _nextButtonPosition = position,
              restingInset: EdgeInsets.only(
                bottom: _bottomDockInset + AppSpacing.md,
              ),
              child: button,
            ),
          ),
        // The audio mini player — Surah title, reciter, position/duration
        // and full transport controls — replaces the quick actions below in
        // this same slot while it's shown, rather than sitting alongside
        // them; its own close control (see [AudioMiniPlayerBar.onClose])
        // brings the headphone/auto-scroll pair back. A piece of the
        // reader's chrome like the rest, not a standalone overlay: it rides
        // `_isTopBarVisible` the same as the top bar and bottom nav, so the
        // same tap or scroll that dismisses those fades this out with them
        // (and back), rather than leaving it floating on its own once the
        // rest of the chrome has gone.
        //
        // A clear [ReaderChromeSizes.playerNavGap] above the nav capsule's
        // own top edge — `_navInset` minus the capsule's own top gutter —
        // rather than flush against it, so the two read as separate
        // floating surfaces instead of one fused panel. Same side inset as
        // the capsule (`capsuleMargin`) so the player still lines up with
        // it horizontally.
        // Left out of the tree entirely in landscape, not merely hidden: the
        // requested landscape chrome shows Auto Scroll and nothing else, so
        // the player never gets a slot to fade into there regardless of
        // [_isPlayerVisible].
        // While Subac runs its banner owns this slot and stays visible
        // regardless of the chrome, so the reader always sees whose turn it
        // is and can stop the session. Draggable, so it can be moved off the
        // page's closing ayahs it would otherwise sit on.
        // A group Subac's card, in the same slot, for as long as the reader
        // shows one.
        if (widget.groupSubac != null)
          Positioned.fill(
            left: ReaderChromeSizes.capsuleMargin,
            right: ReaderChromeSizes.capsuleMargin,
            child: SubacFloatingBanner(
              bottomInset: _navInset + AppSpacing.sm,
              child: const GroupSubacReaderCard(),
            ),
          )
        else if (_subacBusy)
          Positioned.fill(
            left: ReaderChromeSizes.capsuleMargin,
            right: ReaderChromeSizes.capsuleMargin,
            child: SubacFloatingBanner(bottomInset: _navInset + AppSpacing.sm),
          )
        // A Macalin lesson's one card — "Listen", then "Your turn" with the
        // mic, then the result — where Subac's pill sits, and with no audio
        // player bar (which would cover it). Draggable off the ayah it might
        // cover.
        else if (_hifzActive)
          Positioned.fill(
            left: ReaderChromeSizes.capsuleMargin,
            right: ReaderChromeSizes.capsuleMargin,
            child: SubacFloatingBanner(
              bottomInset: _navInset + AppSpacing.sm,
              child: const MacalinCard(),
            ),
          )
        // A Tasmee' session's one card, in the same slot.
        else if (_tasmeeActive)
          Positioned.fill(
            left: ReaderChromeSizes.capsuleMargin,
            right: ReaderChromeSizes.capsuleMargin,
            child: SubacFloatingBanner(
              bottomInset: _navInset + AppSpacing.sm,
              child: const TasmeeCard(),
            ),
          ),
        if (_isPlayerVisible &&
            !_subacBusy &&
            !_hifzActive &&
            !_tasmeeActive &&
            !_translationViewActive &&
            !_isLandscape)
          // Draggable up off the lines it rests on; never over the top bar
          // or down onto the nav. Recitation and Tafsiir share one spot.
          Positioned.fill(
            left: ReaderChromeSizes.capsuleMargin,
            right: ReaderChromeSizes.capsuleMargin,
            child: DraggablePlayer(
              positionKey: 'quran',
              restBottom:
                  _navInset -
                  ReaderChromeSizes.capsuleMargin +
                  ReaderChromeSizes.playerNavGap,
              minTop: ReaderTopBar.heightOf(context),
              child: AudioMiniPlayerBar(
                visible: _isTopBarVisible,
                pageNumber: _currentPage,
                onClose: () => setState(() => _isPlayerVisible = false),
              ),
            ),
          ),
        // Headphone (audio) + auto-scroll quick actions. In portrait, floating
        // above the nav bar in the same spot the mini player takes over once
        // it's open (see above). Hidden — not just faded, per
        // [_isPlayerVisible] being folded into `visible` — while the mini
        // player is showing, so the two are never both on screen at once.
        // Rides `_isTopBarVisible` exactly like the top bar and bottom nav —
        // the same tap that shows or hides the rest of the chrome shows or
        // hides this pair too, rather than the pair going to sleep on its own
        // after a few seconds of no interaction the way it once did.
        //
        // In landscape the top bar and bottom nav are out of the tree (see
        // below) and the mini player never shows (above), so `_isPlayerVisible`
        // has nothing to hide this row for there — [showAudioButton] false
        // narrows the row itself down to Auto Scroll alone, the one piece of
        // chrome landscape keeps — and it is bottom-centred on the page
        // rather than anchored to a nav bar that, there, is never on screen
        // to anchor to. A plain tap in the middle of the page pauses or
        // resumes a running session here (in portrait it toggles the chrome —
        // see [_onContinuousTapUp]); this button is landscape's only way to
        // *start* one, or to stop one outright.
        _isLandscape
            ? Positioned(
                left: 0,
                right: 0,
                bottom: AppSpacing.lg,
                child: Center(child: quickActions),
              )
            : PositionedDirectional(
                // `start`, not a literal `left`: in Arabic this pair sits at
                // the right, on the reading-start side of the page, matching
                // the rest of the interface rather than staying pinned to
                // the physical left the way the Mushaf's own page order does.
                start: AppSpacing.sm,
                bottom: _navInset + AppSpacing.md,
                child: quickActions,
              ),
        // Where the reader is — Hizb quarter and Juz' — read off the
        // database's own Maqra'/Hizb rows for [_currentPage], so it follows
        // every page change (swipe, Auto Scroll, a jump) on the next build.
        // Hidden except for a few seconds when a new Maqra' is reached.
        // Centred at the foot of the page in portrait, above the bottom nav
        // and mini player while they show — and above the quick-action pair's
        // row too while the chrome shows, as the pill is too wide to sit
        // beside its two buttons on a narrow phone. Landscape's
        // foot belongs to the centred Auto Scroll button, so there it sits at
        // the top. Pointer-free: see [ReaderSectionBadge].
        if (!_translationViewActive && !_searchActive)
          AnimatedPositioned(
            duration: AppMotion.duration(context, ReaderChromeMotion.slide),
            curve: ReaderChromeMotion.slideCurve,
            left: ReaderChromeSizes.capsuleMargin,
            right: ReaderChromeSizes.capsuleMargin,
            top: _isLandscape
                ? safeArea.top + ReaderChromeSizes.capsuleGap
                : null,
            bottom: _isLandscape
                ? null
                : _bottomDockInset +
                      AppSpacing.md +
                      // Clear of the 48dp quick-action buttons' row.
                      (_isTopBarVisible ? 48 + AppSpacing.sm : 0),
            child: Center(
              child: ReaderSectionBadge(
                section: sectionForPage(repository, _currentPage),
                pageNumber: _currentPage,
                opensMaqra:
                    repository.maqraForPage(_currentPage)?.startPage ==
                    _currentPage,
                announceChanges: preferences.displayMarkerPopups,
              ),
            ),
          ),
        // The overlay stand-in for the Scaffold's top bar — see
        // [_immersiveChrome]. Same widget, same actions; it just floats
        // over the head of the page and fades with the bottom nav instead
        // of holding a permanent band of its own.
        //
        // Left out of the tree entirely in landscape — along with the bottom
        // nav and the search panel below, which both depend on it — rather
        // than merely faded: landscape's chrome is Auto Scroll alone (see
        // [ImmersiveQuickActions] above), not the full top/bottom bars with
        // nothing to show for a tap that would otherwise bring them back.
        if (!_isLandscape)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: _immersiveOverlayAppBar(colors),
          ),
        // Search results, dropping down from the top bar's own foot the
        // moment there is a query to show them for — see
        // [_searchResultsPanel]. Same side insets as the capsule above it
        // so the two read as one surface, and capped well short of the
        // screen so the Mushaf stays visible (and reachable) beneath it.
        if (!_isLandscape)
          if (_searchResultsPanel() case final panel?)
            Positioned(
              left: ReaderChromeSizes.capsuleMargin,
              right: ReaderChromeSizes.capsuleMargin,
              top:
                  ReaderTopBar.heightOf(context) - ReaderChromeSizes.capsuleGap,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.5,
                ),
                child: panel,
              ),
            ),
        // The reader's bottom navigation — Quran, Tools and Sessions — on
        // the same floating glass capsule as the top bar. Rides the same
        // [_isTopBarVisible] flag so the two leave and return together.
        if (!_isLandscape)
          Positioned(left: 0, right: 0, bottom: 0, child: _bottomNav()),
        // Not drawn — the redesigned top bar carries icons only, no page
        // label (see ReaderTopBar) — but still mounted, invisibly, so the
        // reader's position stays something the widget tree exposes rather
        // than something only the eye can read off the folio in the corner
        // of the scan. Opacity, not Offstage: Offstage also takes itself out
        // of the tree for `find.text`'s default `skipOffstage`, which would
        // make this unreachable by the very tests it exists for.
        //
        // Positioned, and it must stay that way: a Stack takes its size from
        // its non-positioned children, and this is the only one here. Left
        // bare it measures Size.zero while offstage, which collapsed the whole
        // reader — every Positioned.fill sibling, the page view included — to
        // 0x0 and left the Mushaf a blank sheet.
        Positioned(
          top: 0,
          left: 0,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: Opacity(opacity: 0, child: Text('page $_currentPage')),
            ),
          ),
        ),
      ],
    );
  }

  /// The top bar as a page overlay. Height is pinned to
  /// [ReaderTopBar.heightOf] — the bar's own height plus the status-bar inset
  /// its [SafeArea] then consumes — so it can live in a top-anchored
  /// [Positioned] without an unbounded-height error. The bar itself is never
  /// removed from the tree when hidden: it slides out of frame under
  /// [_isTopBarVisible], the one flag every piece of chrome shares, so top
  /// and bottom always move together.
  /// The safe-area inset every bottom-anchored overlay measures from: the
  /// bottom nav's own band while it is showing, or the raw system inset once
  /// the chrome — the nav with it — has hidden.
  ///
  /// The mini player's own `Positioned` is measured from exactly this —
  /// `_navInset - capsuleMargin + playerNavGap` — so it can float a clear gap
  /// above the nav capsule's top edge; folding the player's own height in
  /// here too would make that position self-referential. Anything that
  /// instead needs to clear the *whole* bottom dock, player included, wants
  /// [_bottomDockInset].
  double get _navInset => _isTopBarVisible
      ? ReaderBottomNav.heightOf(context)
      : MediaQuery.viewPaddingOf(context).bottom;

  /// [_navInset], grown by the mini player's own footprint while it's open,
  /// so anything measuring "clear of the bottom dock" — the next-segment
  /// button, chiefly — clears the player too rather than sitting underneath
  /// it. The player's bottom edge floats [ReaderChromeSizes.playerNavGap]
  /// above the nav's own top gutter rather than dipping into it (see
  /// [AudioMiniPlayerBar]), so its full height plus that gap is extra, less
  /// the gutter it no longer overlaps.
  double get _bottomDockInset {
    if (!_isPlayerVisible ||
        !_isTopBarVisible ||
        _hifzActive ||
        _tasmeeActive) {
      return _navInset;
    }
    return _navInset +
        AudioMiniPlayerBar.height -
        ReaderChromeSizes.capsuleMargin +
        ReaderChromeSizes.playerNavGap;
  }

  /// Always [ReaderDestination.quran] here — this *is* the Mushaf, so its own
  /// destination is the one that lights up while the reader is showing it.
  /// Pushing Tools or Sessions hands [ReaderBottomNav] their own destination
  /// back instead (see `ToolsScreen`/`ReadingSessionsScreen`), which is why
  /// this getter never needs to answer with either of those.
  ReaderDestination? get _selectedDestination => ReaderDestination.quran;

  /// Translation Mode is a pure reading surface: neither reading mode has
  /// anything to offer while it is up (see [_sections] in the reader menu),
  /// and the nav's own Sessions/Tools destinations mean nothing for a view
  /// that is neither. Left out of the tree entirely rather than merely
  /// hidden, the way [_isTopBarVisible] hides it elsewhere — this is not the
  /// chrome auto-hiding, it is the destination not applying.
  Widget _bottomNav() {
    if (_translationViewActive) return const SizedBox.shrink();
    return ReaderBottomNav(
      visible: _isTopBarVisible,
      selected: _selectedDestination,
      onSelected: _onBottomNavSelected,
    );
  }

  void _onBottomNavSelected(ReaderDestination destination) {
    switch (destination) {
      case ReaderDestination.quran:
        break;
      case ReaderDestination.adawaat:
        unawaited(
          AdawaatScreen.show(
            context,
            onSwitchDestination: _switchDestinationFromElsewhere,
          ),
        );
      case ReaderDestination.sessions:
        unawaited(_openSessions());
      case ReaderDestination.tools:
        _openTools();
      case ReaderDestination.hadith:
        unawaited(_openHadith());
    }
  }

  /// What the bottom nav does when it is tapped from *inside* a screen the
  /// nav itself led to (Tools, Sessions) rather than from the reader — see
  /// [_bottomNavFor]. `context` here always resolves to this state's own
  /// [State.context], the reader's, whichever screen's build method closed
  /// over it — so everything is measured from *this route*, no matter how
  /// many of these screens are stacked on top of it.
  ///
  /// Deliberately not `route.isFirst`: screens like Tools and Sessions can
  /// themselves push further routes, so "the reader's own route" isn't
  /// reliably "first" once those stack up.
  ///
  /// The stack still ends up exactly as unwinding to this route and opening
  /// [destination] from here would leave it; [TabSwitcher] only orders the
  /// steps so the switch is one fade — the destination arriving over the
  /// screen being left, never a flash of the Mushaf between two other tabs.
  void _switchDestinationFromElsewhere(ReaderDestination destination) {
    final readerRoute = ModalRoute.of(context);
    if (readerRoute == null) return;
    if (destination == ReaderDestination.quran) {
      unawaited(TabSwitcher.instance.returnTo(readerRoute));
      return;
    }
    TabSwitcher.instance.switchTo(
      readerRoute,
      () => _onBottomNavSelected(destination),
    );
  }

  /// Opens the Hadith tab where the reader left it — the last hadith read,
  /// or the Nine Books on a first visit; see [HadithScreen.open].
  Future<void> _openHadith() => HadithScreen.open(
    context,
    onSwitchDestination: _switchDestinationFromElsewhere,
  );

  /// Opens the saved-sessions list and, if the reader picked one to resume,
  /// turns to its saved page and restores the unit it was being read by —
  /// the scrolling-mode preference is app-wide (see [_onReadingPreferencesChanged]),
  /// so switching it here is what makes the reader re-seat itself exactly as
  /// it does when the preference changes from Settings.
  Future<void> _openSessions() async {
    final session = await ReadingSessionsScreen.show(
      context,
      onSwitchDestination: _switchDestinationFromElsewhere,
    );
    if (!mounted || session == null) return;

    final preferences = context.read<ReadingPreferencesProvider>();
    if (preferences.scrollingMode != session.readingMode) {
      await preferences.setScrollingMode(session.readingMode);
    }
    if (!mounted) return;
    _navigateToPage(session.lastPage);
  }

  /// The catalogue of everything the reader can reach beyond the Mushaf
  /// itself. Shared by the bottom nav's Tools destination and the ⋮ menu's
  /// own Tools row, so the two lead to the same place.
  Future<void> _openTools() async {
    final target = await ToolsScreen.show(
      context,
      currentPage: _currentPage,
      translationActive: _translationViewActive,
      onToggleTranslation: _toggleTranslationMode,
      memorizeActive: _subacActive,
      onToggleMemorize: _toggleSubacFromNav,
      onSwitchDestination: _switchDestinationFromElsewhere,
    );
    if (target != null) _navigateToPage(target);
  }

  Widget _immersiveOverlayAppBar(MushafColors colors) {
    return SizedBox(height: ReaderTopBar.heightOf(context), child: _topBar());
  }

  /// The reader as it has always been: one leaf turned at a time.
  Widget _paginatedBody(QuranMetadataRepository repository, bool showPageInfo) {
    // The Mushaf coming to rest is when a leaf the reader has turned away from
    // may safely be returned to its top: at the moment the page *number*
    // changed, half of the outgoing leaf was still on screen and resetting it
    // then would be a visible snap.
    final pageContentDirection = Directionality.of(context);
    return NotificationListener<ScrollEndNotification>(
      onNotification: (_) {
        _settleIdlePages();
        // A swipe held at the unit's end (see [_SegmentBoundaryPhysics])
        // changes no page, so this is the only place that hears it — and the
        // reader who just pushed against the boundary is exactly who the
        // "Next …" offer is for.
        _syncSegmentOffer();
        // False: the notification is only being observed, and the reader has
        // no ancestor waiting on it.
        return false;
      },
      child: Directionality(
        // Only the swipe axis is pinned left-to-right: the Mushaf's
        // right-to-left page order comes from `reverse` below, and an Arabic
        // interface's RTL Directionality would mirror it a second time,
        // turning pages backwards. The bars around it and each page's own
        // content follow the interface (see `pageContentDirection`).
        textDirection: TextDirection.ltr,
        // The bottom inset is already taken off by [_body]'s
        // `Padding(bottom: systemBarInset)`. Left in the MediaQuery as well,
        // every leaf's [QuranPageMetadata] would add it a second time to its
        // folio band, and the page - height-bound on a tablet or a short
        // window - would lose that much width too (a 48 dp taskbar cost a
        // Galaxy Tab A9 ~40 px of page width). Auto Scroll's list removes it
        // for the same reason (see [_continuousBody]).
        child: MediaQuery.removeViewPadding(
          context: context,
          removeBottom: true,
          child: PageView.builder(
            controller: _pageController,
            itemCount: Mushaf.pageCount,
            // `reverse` flips the axis so page 1 sits at the right edge and
            // dragging right advances — the RTL reading order — while keeping the
            // standard offset-to-index mapping PageController expects. Flipping via
            // an RTL Directionality instead makes the initial scroll offset resolve
            // against a mirrored axis, which lands the reader on an arbitrary page.
            // It is a property of the axis, not of the screen, so a rotation leaves
            // the reading direction exactly as it was.
            reverse: true,
            allowImplicitScrolling: true,
            // A Subac session owns the page — it turns to its own current ayah
            // (see [_onSubacChanged]). Lock manual swiping for its duration so a
            // hand drag cannot pull the reader off the verse it is that person's
            // turn to recite. Programmatic turns ([_pageController.animateToPage]
            // / [jumpToPage]) are unaffected by scroll physics.
            // Outside a Subac session the platform's own physics still apply —
            // they are what [_SegmentBoundaryPhysics] is built on — with the one
            // addition that a unit's last page is as far forward as a swipe may
            // carry the reader.
            physics: _pageTurnLocked
                ? const NeverScrollableScrollPhysics()
                : _SegmentBoundaryPhysics(
                    boundaryPage: () => _segmentBoundaryPage,
                    parent: ScrollConfiguration.of(
                      context,
                    ).getScrollPhysics(context),
                  ),
            onPageChanged: _onPageChanged,
            // index is 0-based, page numbers are 1-based: index i always maps to
            // page i + 1, keeping the Mushaf order 1 -> 604 regardless of reading
            // direction.
            itemBuilder: (context, index) {
              final page = repository.getPage(index + 1);
              // Surah, Juz' and page number all come from the database record for
              // this page, so the margins stay in step with the scan they frame.
              return Directionality(
                textDirection: pageContentDirection,
                child: QuranPageMetadata(
                  key: ValueKey(page.pageNumber),
                  pageNumber: page.pageNumber,
                  // Lets the running header and the folio be set against the first
                  // and last line of this page rather than against the page box —
                  // see [QuranPageMetadata.headerGapLines].
                  pageStore: _pageStore,
                  surahName: repository
                      .getSurahForPage(page.pageNumber)
                      .transliteration,
                  juzNumber: page.juzNumber,
                  showInfo: showPageInfo,
                  // The surface is the window the margins leave: it holds the zoom
                  // and the reader's place within the page, and the scan inside it is
                  // laid out at the page's full size.
                  child: MushafPageSurface(
                    position: _positionFor(page.pageNumber),
                    zoom: _zoom,
                    // This page's own shape, not one shape for all 604: the
                    // renderer grows a page's canvas to fit its content, so a leaf
                    // carrying Surah headers is genuinely taller than one of solid
                    // text, and boxing them alike would letterbox the one or crop
                    // the other.
                    aspectRatio: _pageStore.aspectRatioOf(page.pageNumber),
                    // Routed straight to this page's own layer rather than kept as
                    // reader-screen state: the layer already has the word
                    // coordinates a press needs resolving against, and losing the
                    // selection the moment the page is turned is the behaviour
                    // wanted anyway.
                    onLongPressAt: (fraction) => _ayahLayerKeyFor(
                      page.pageNumber,
                    ).currentState?.handleLongPressAt(fraction),
                    // A plain tap on the page first dismisses whatever the long
                    // press above selected — the highlight and its action toolbar
                    // both, since the toolbar only shows while a selection exists.
                    // With nothing selected it falls through to the immersive bar
                    // toggle (see [_toggleImmersiveBars]), so a tap anywhere on
                    // the full-bleed page brings the top and reciter bars back and
                    // the next tap dismisses them again — the same thing the side
                    // strips do in landscape (see [_edgeTapTogglesBars]).
                    onTap: () => _onPaginatedPageTap(page.pageNumber),
                    child: AyahHighlightLayer(
                      key: _ayahLayerKeyFor(page.pageNumber),
                      pageNumber: page.pageNumber,
                      // Hides the edge zones for as long as this page's own
                      // selection toolbar is up — see [_ayahSelectionActive].
                      onSelectionChanged: (hasSelection) {
                        if (_ayahSelectionActive == hasSelection) return;
                        setState(() => _ayahSelectionActive = hasSelection);
                      },
                      onAyahPlayRequested: _showPlayerForAyahAction,
                      onAyahPlayFailed: _hidePlayerAfterFailedStart,
                      child: QuranPageImage(pageNumber: page.pageNumber),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// One vertical list of the whole Mushaf, pages 1 -> 604 top to bottom,
  /// each leaf framed in the very same [QuranPageMetadata] margin normal
  /// reading shows it in — Surah top-left, Juz' top-right, folio in the
  /// bottom corner, the page itself centred between them exactly the way
  /// [MushafPageSurface] centres an unzoomed one — so a page looks, and
  /// sits, exactly as it does there. Followed by [_continuousGapLines] of
  /// blank paper before the next.
  Widget _continuousBody(
    QuranMetadataRepository repository,
    bool showPageInfo,
  ) {
    final layout = _continuousLayoutFor(MediaQuery.sizeOf(context));
    final extent = _continuousItemExtent ?? layout.extent;
    // The margin's own height belongs to *this* build's window, not
    // necessarily the extent the list is actually laid out at — the two only
    // disagree for the one frame between a rotation and its refit's deferred
    // jump. The trailing gap is what absorbs that disagreement, rather than
    // the margin itself, so every item still sums to exactly [extent] and
    // the list never lays out an item short.
    final metadataHeight = layout.metadataHeight;
    final gap = extent - metadataHeight;

    return Stack(
      children: [
        Positioned.fill(
          // The gesture zone math below needs the *local* box the detector
          // itself fills, not the raw screen size MediaQuery reports:
          // [_body]'s SafeArea insets left/right whenever the device has a
          // notch or cutout on that edge, which in landscape (unlike
          // portrait, where such insets are almost always top/bottom only)
          // routinely leaves the two unequal. Reading the screen size there
          // instead would misjudge the two edge strips by exactly that inset
          // — most visibly a rotation into landscape quietly breaking the
          // increase-speed strip, since it sits against whichever edge the
          // inset shrank away from. A LayoutBuilder reports the box actually
          // being hit-tested against, so the strips and the double-tap arrow
          // stay pinned to the true edges through every rotation.
          child: LayoutBuilder(
            builder: (context, constraints) {
              final windowWidth = constraints.maxWidth;
              return NotificationListener<ScrollNotification>(
                onNotification: _onContinuousScrollNotification,
                // A single tap in the middle pauses or resumes the session in
                // every orientation (see [_onContinuousTapUp]); a double tap
                // in either edge strip
                // changes the pace. One detector for both, rather than a
                // second one stacked over just the edges: two separate
                // `GestureDetector`s competing for the same pointer down in
                // the strip is a race — whichever one's recognizer happens to
                // resolve first, tap or double-tap, wins regardless of how
                // many taps actually landed — where combining them here hands
                // the whole decision to a single, well-tested recognizer pair
                // that already knows how to tell a tap from a double tap
                // before calling either handler.
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) =>
                      _onContinuousTapUp(details.localPosition.dx, windowWidth),
                  onDoubleTapDown: (details) => _onContinuousDoubleTapDown(
                    details.localPosition.dx,
                    windowWidth,
                  ),
                  // The bottom inset is the screen's edge, not every page's:
                  // left in, each page's folio band would add the gesture
                  // bar's height to the blank paper between two pages.
                  child: MediaQuery.removeViewPadding(
                    context: context,
                    removeBottom: true,
                    child: ListView.builder(
                      controller: _continuousScrollController,
                      // A drag stops at the end of the unit being read by,
                      // the same place the ticker stops; the "Next …" offer
                      // is what carries the reader on from there.
                      physics: _ContinuousSegmentLimitPhysics(
                        limit: _continuousDragLimit,
                        parent: ScrollConfiguration.of(
                          context,
                        ).getScrollPhysics(context),
                      ),
                      itemExtent: extent,
                      itemCount: Mushaf.pageCount,
                      itemBuilder: (context, index) {
                        final page = repository.getPage(index + 1);
                        return Column(
                          key: ValueKey(page.pageNumber),
                          children: [
                            SizedBox(
                              height: metadataHeight,
                              child: QuranPageMetadata(
                                pageNumber: page.pageNumber,
                                surahName: repository
                                    .getSurahForPage(page.pageNumber)
                                    .transliteration,
                                juzNumber: page.juzNumber,
                                showInfo: showPageInfo,
                                // As in the paginated reader: the labels are set
                                // against this page's own first and last line.
                                pageStore: _pageStore,
                                // Centred rather than stretched to fill the
                                // margin's full remaining height: the margin is
                                // sized to the *window*, not to the page, so
                                // there is generally slack left over once the
                                // page has been fit to whichever of width or
                                // height is tighter — the same slack
                                // [MushafPageSurface] centres an unzoomed page
                                // within.
                                child: Center(
                                  child: AspectRatio(
                                    aspectRatio: _pageStore.aspectRatioOf(
                                      page.pageNumber,
                                    ),
                                    // Same highlight layer the paginated view
                                    // wraps every page in, so the ayah
                                    // EveryAyah playback is currently sounding
                                    // is marked here too — otherwise nothing
                                    // paints it at all in this view.
                                    //
                                    // A long press is added on top with its own
                                    // nested [GestureDetector] rather than by
                                    // reaching for [MushafPageSurface] (which
                                    // owns pinch/drag this view has no use for,
                                    // being paced by its own [ListView]
                                    // instead): a [LongPressGestureRecognizer]
                                    // coexists with the outer detector's own
                                    // tap/double-tap pair the same way it
                                    // already does with a plain tap inside
                                    // [MushafPageSurface] itself — a quick
                                    // release resolves as one of those, a held
                                    // one wins the arena as this instead. Only
                                    // the release path (a plain tap) needs
                                    // reconciling by hand — see
                                    // [_onContinuousTapUp].
                                    child: LayoutBuilder(
                                      builder: (context, pageConstraints) {
                                        final pageSize =
                                            pageConstraints.biggest;
                                        return GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onLongPressStart: (details) {
                                            if (!pageSize.isFinite ||
                                                pageSize.width <= 0 ||
                                                pageSize.height <= 0) {
                                              return;
                                            }
                                            _handleContinuousLongPressAt(
                                              page.pageNumber,
                                              Offset(
                                                details.localPosition.dx /
                                                    pageSize.width,
                                                details.localPosition.dy /
                                                    pageSize.height,
                                              ),
                                            );
                                          },
                                          child: AyahHighlightLayer(
                                            key: _ayahLayerKeyFor(
                                              page.pageNumber,
                                            ),
                                            pageNumber: page.pageNumber,
                                            onSelectionChanged:
                                                (hasSelection) =>
                                                    _syncAutoScrollHold(
                                                      page.pageNumber,
                                                      hasSelection,
                                                    ),
                                            onAyahPlayRequested:
                                                _showPlayerForAyahAction,
                                            onAyahPlayFailed:
                                                _hidePlayerAfterFailedStart,
                                            child: QuranPageImage(
                                              pageNumber: page.pageNumber,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            // Left transparent, not a divider: the ask is
                            // spacing between pages, not a line drawn between
                            // them — the reader's own page background already
                            // shows through from the [ColoredBox] this list
                            // sits inside.
                            SizedBox(height: gap),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        // Invisible, screen-reader-only stand-ins for the two edge strips
        // above: a double tap is not a gesture assistive technology offers,
        // so its own "activate" action reaches the same two methods
        // directly. Semantics geometry only — no gestures of their own — so
        // there is nothing here to race the detector above for a sighted
        // reader's touch.
        _AutoScrollSpeedZoneSemantics(
          alignment: Alignment.centerLeft,
          width: _tapZoneWidth,
          label: context.l10n.readerDecreaseAutoScrollSpeed,
          onActivate: _decreaseAutoScrollSpeed,
        ),
        _AutoScrollSpeedZoneSemantics(
          alignment: Alignment.centerRight,
          width: _tapZoneWidth,
          label: context.l10n.readerIncreaseAutoScrollSpeed,
          onActivate: _increaseAutoScrollSpeed,
        ),
      ],
    );
  }

  /// The results panel, faded and slid in from under the bar rather than
  /// snapped into place: a full-width sheet that simply exists on the next
  /// frame reads as a glitch, and the slide says where it came from.
}

/// Bookmark toggle for the page on screen.
///
/// Split out so that only this button rebuilds when the bookmark list changes,
/// rather than the whole reader. [pageNumber] is passed down rather than read
/// from a controller, so the button is re-evaluated for the new page however
/// the reader got there — a swipe, an edge tap, a search hit or a followed
/// bookmark all funnel through `_onPageChanged`. A rotation
/// rebuilds the same [State] with the same page, so the mark it shows survives
/// the layout change untouched.
class _BookmarkAction extends StatelessWidget {
  final int pageNumber;

  const _BookmarkAction({required this.pageNumber});

  /// Saves or removes the page.
  Future<void> _toggle(BuildContext context) async {
    final provider = context.read<BookmarkProvider>();
    final bookmark =
        provider.bookmarkFor(pageNumber) ??
        PageBookmarkFactory.create(
          pageNumber,
          context.read<QuranMetadataRepository>(),
        );

    unawaited(HapticFeedback.lightImpact());
    await provider.toggle(bookmark);
  }

  @override
  Widget build(BuildContext context) {
    final isBookmarked = context.select<BookmarkProvider, bool>(
      (provider) => provider.isBookmarked(pageNumber),
    );

    // A [ReaderBarButton] rather than an [IconButton], so this action is the
    // same 22dp glyph in the same 44dp square as the three beside it in the
    // bar. It keeps its own crossfade between the outline and the filled
    // mark: the two occupy the same space, so swapping them outright is a
    // flicker with no direction, while a fade through a slight scale reads as
    // the same mark filling in.
    return AnimatedSwitcher(
      duration: AppMotion.duration(context, AppMotion.press),
      switchInCurve: AppMotion.enter,
      switchOutCurve: AppMotion.exit,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        // From 0.85, never from zero: the mark is already there, it is only
        // changing state.
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.85, end: 1).animate(animation),
          child: child,
        ),
      ),
      child: ReaderBarButton(
        key: ValueKey(isBookmarked),
        icon: isBookmarked
            ? FlutterRemix.bookmark_fill
            : FlutterRemix.bookmark_line,
        label: isBookmarked
            ? context.l10n.bookmarkRemove
            : context.l10n.readerAddBookmark,
        onPressed: () => _toggle(context),
      ),
    );
  }
}

/// Invisible tap target pinned to one physical edge of the reader.
///
/// Invisible to the eye but not to a screen reader: without the [Semantics]
/// wrapper page turning would be reachable only by swiping the [PageView],
/// leaving assistive users with no way to move through the Mushaf.
class _EdgeTapZone extends StatelessWidget {
  final Alignment alignment;
  final double width;

  /// Announced by the screen reader in place of the (blank) target.
  final String label;

  /// What a screen reader's activate does — turning the page in portrait.
  final VoidCallback? onTap;

  /// What a touch does. Null in portrait: a touch on the edge turns no page,
  /// and falls through to the page beneath.
  final VoidCallback? onTouch;

  /// Steps recitation speed while a session is playing — see
  /// [_QuranReaderScreenState._increaseReadingSpeed]/[_decreaseReadingSpeed]
  /// — left null the rest of the time so an idle page keeps turning on a
  /// plain, undelayed tap rather than paying a double-tap recognizer's
  /// disambiguation wait for a gesture nothing is listening for.
  final VoidCallback? onDoubleTap;

  const _EdgeTapZone({
    required this.alignment,
    required this.width,
    required this.label,
    required this.onTap,
    required this.onTouch,
    this.onDoubleTap,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: Semantics(
        button: true,
        // Dropped from the tree when the edge is exhausted, matching the
        // disabled tap.
        enabled: onTap != null,
        label: label,
        onTap: onTap,
        child: YieldToNotedWords(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: onTouch,
            onDoubleTap: onDoubleTap,
            child: SizedBox(width: width, height: double.infinity),
          ),
        ),
      ),
    );
  }
}

/// Plugs the strip [_QuranReaderScreenState._body]'s SafeArea insets away
/// from a screen's true edge — see that method's own doc comment for why.
/// Rendered only as wide as the inset itself, flush against the true edge,
/// so it exactly fills the gap between it and whichever in-box zone
/// ([_EdgeTapZone] or Auto Scroll's own edge strip) already covers the rest.
/// Excluded from semantics: a screen reader has no notion of "the true
/// physical edge" versus "the safe-area edge" to begin with, and the
/// existing labelled zones — [_EdgeTapZone] and
/// [_AutoScrollSpeedZoneSemantics] — already speak for this same edge.
class _EdgeGestureGapCatcher extends StatelessWidget {
  final Alignment alignment;
  final double width;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;

  const _EdgeGestureGapCatcher({
    required this.alignment,
    required this.width,
    required this.onTap,
    required this.onDoubleTap,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: ExcludeSemantics(
        child: YieldToNotedWords(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: onTap,
            onDoubleTap: onDoubleTap,
            child: SizedBox(width: width, height: double.infinity),
          ),
        ),
      ),
    );
  }
}

/// A screen reader's stand-in for one physical edge strip of Auto Scroll's
/// view — geometry and an "activate" action, nothing else. [onActivate] is
/// reached the same way [_EdgeTapZone]'s own tap is: assistive tech invokes
/// a [Semantics] action directly, never by synthesising a pointer event, so
/// there is no [GestureDetector] here to double up with the one underneath
/// that actually reads a sighted double tap. A screen reader's own
/// double-tap-to-activate gesture is announced to Flutter as this one
/// action, not two taps to be told apart.
class _AutoScrollSpeedZoneSemantics extends StatelessWidget {
  final Alignment alignment;
  final double width;

  /// Announced by the screen reader in place of the (blank) target.
  final String label;

  final VoidCallback onActivate;

  const _AutoScrollSpeedZoneSemantics({
    required this.alignment,
    required this.width,
    required this.label,
    required this.onActivate,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: Semantics(
        button: true,
        label: label,
        onTap: onActivate,
        child: SizedBox(width: width, height: double.infinity),
      ),
    );
  }
}

/// The brief, large arrow shown over whichever edge strip a double tap was
/// just read as landing on — see
/// [_QuranReaderScreenState._flashDoubleTapArrow]. A double chevron toward
/// the tapped edge, the same shape a video player's own double-tap seek
/// indicator points toward the skip direction, so it reads at a glance as
/// "this side, again" rather than a single arrow's plainer "this way". A
/// pill rather than a bare glyph, so it reads clearly over a page scan of
/// any colour behind it, in either theme.
class _DoubleTapArrow extends StatelessWidget {
  final _DoubleTapDirection direction;

  const _DoubleTapArrow({required this.direction});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.scrim.withValues(alpha: 0.45),
        shape: BoxShape.circle,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Icon(
          direction == _DoubleTapDirection.left
              ? FlutterRemix.skip_back_line
              : FlutterRemix.skip_forward_line,
          color: Colors.white,
          size: 36,
        ),
      ),
    );
  }
}

/// The reader's one place to see and change Auto Scroll's current pace,
/// shown in the bar beside [_AutoScrollButton] for the whole of a session —
/// the control [_AutoScrollButton]'s own tap alone cannot reach. One button,
/// labelled with whichever stop on [_AutoScrollSpeed] is current, that steps
/// to the next stop — see [_AutoScrollSpeed.next] — each time it is tapped,
/// rather than a chip per stop laid out side by side: the edge double tap
/// already reaches every stop directly, so this only needs to show the
/// current pace and a single, repeatable way to change it.
/// Holds the paginated view inside the unit the reader is reading by — the
/// swipe's share of what [_QuranReaderScreenState._goToNextPage] does for the
/// edge zones and the volume keys.
///
/// Forward only. Turning *back* out of a unit is never barred: it is not
/// reading on past the end, and
/// [_QuranReaderScreenState._resolveCurrentSegment] simply resolves whichever
/// unit the reader has moved into.
///
/// [boundaryPage] is a callback rather than a captured value on purpose. A
/// `ScrollPosition` keeps the physics it was built with until the physics'
/// *runtime type* changes, so a rebuilt instance carrying a fresh page number
/// would never be looked at — read live, the limit moves with the reader.
class _SegmentBoundaryPhysics extends ScrollPhysics {
  const _SegmentBoundaryPhysics({required this.boundaryPage, super.parent});

  /// The last page a forward swipe may reach, or null when none does.
  final int? Function() boundaryPage;

  @override
  _SegmentBoundaryPhysics applyTo(ScrollPhysics? ancestor) =>
      _SegmentBoundaryPhysics(
        boundaryPage: boundaryPage,
        parent: buildParent(ancestor),
      );

  /// [boundaryPage] in the [PageView]'s own pixels, which run one viewport to
  /// the page.
  double? _limit(ScrollMetrics position) {
    final page = boundaryPage();
    if (page == null || position.viewportDimension <= 0) return null;
    return (page - 1) * position.viewportDimension;
  }

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    final limit = _limit(position);
    // The second test lets a reader already past the limit go on moving:
    // the limit can shift under them — a mode change, a jump from search —
    // and stranding them mid-drag against a boundary behind them would be a
    // lock, not a stop.
    if (limit != null && value > limit && position.pixels <= limit) {
      return value - limit;
    }
    return super.applyBoundaryConditions(position, value);
  }
}

/// Holds Auto Scroll's continuous list inside the unit being read by — the
/// vertical counterpart to [_SegmentBoundaryPhysics]. Forward only, and the
/// limit is read live through [limit] for the same reason given there.
class _ContinuousSegmentLimitPhysics extends ScrollPhysics {
  const _ContinuousSegmentLimitPhysics({required this.limit, super.parent});

  /// The furthest pixel offset a drag may reach, or null when none holds it.
  final double? Function(ScrollMetrics position) limit;

  @override
  _ContinuousSegmentLimitPhysics applyTo(ScrollPhysics? ancestor) =>
      _ContinuousSegmentLimitPhysics(
        limit: limit,
        parent: buildParent(ancestor),
      );

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    final max = limit(position);
    // As in [_SegmentBoundaryPhysics]: a reader already past the limit (it
    // moved under them) is never stranded against a boundary behind them.
    if (max != null && value > max && position.pixels <= max + 0.5) {
      return value - max;
    }
    return super.applyBoundaryConditions(position, value);
  }
}

/// The offer Auto Scroll raises when it has read a unit out — see
/// [_QuranReaderScreenState._nextSegmentButton]. It floats over the page and
/// the reader can drag it out of the way (see [_DraggableFloat]).
///
/// A filled button, unlike the outlined chrome around it: nothing else on a
/// stopped session's screen is asking to be pressed, and this is the way on.
class _NextSegmentButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const _NextSegmentButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        // A pill, not the theme's full-width bar — that would cover
        // the quick actions in the corners.
        minimumSize: const Size(0, AppSizes.minTapTarget),
        shape: const StadiumBorder(),
        // Lifted off the page with the same shadow as the floating
        // quick actions, so it reads as one of them rather than as
        // something printed on the leaf.
        elevation: 3,
        shadowColor: Colors.black.withValues(alpha: 0.4),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
      ),
      // Points the way the Mushaf reads on, which in this right-to-left
      // reader is toward the start of the line.
      icon: const Icon(FlutterRemix.arrow_left_line, size: AppIconSize.small),
      label: Text(label),
    );
  }
}

/// Floats [child] over the area it fills, where the reader can drag it to.
///
/// Until it is first dragged it rests bottom-centre, [restingInset] clear of
/// the edges. A drag moves it freely, held fully inside the area and clear of
/// the system bars, and reports where it came to rest through [onMoved] so
/// the next time it shows it is where the reader left it. A tap still goes to
/// [child]. Only [child] takes touches: the rest of the area passes them on.
class _DraggableFloat extends StatefulWidget {
  final Offset? position;
  final ValueChanged<Offset> onMoved;
  final EdgeInsets restingInset;
  final Widget child;

  const _DraggableFloat({
    required this.position,
    required this.onMoved,
    required this.restingInset,
    required this.child,
  });

  @override
  State<_DraggableFloat> createState() => _DraggableFloatState();
}

class _DraggableFloatState extends State<_DraggableFloat> {
  final _childKey = GlobalKey();
  late Offset? _position = widget.position;

  /// [position] kept inside [area], with room for a [size] child, clear of
  /// the system bars.
  Offset _clamp(Offset position, Size area, Size size) {
    final padding = MediaQuery.paddingOf(context);
    final minX = padding.left;
    final minY = padding.top;
    final maxX = math.max(minX, area.width - padding.right - size.width);
    final maxY = math.max(minY, area.height - padding.bottom - size.height);
    return Offset(
      position.dx.clamp(minX, maxX).toDouble(),
      position.dy.clamp(minY, maxY).toDouble(),
    );
  }

  void _drag(DragUpdateDetails details, Size area) {
    final box = _childKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final self = context.findRenderObject() as RenderBox;
    // The first drag starts from wherever it is resting.
    final from =
        _position ?? self.globalToLocal(box.localToGlobal(Offset.zero));
    setState(() => _position = _clamp(from + details.delta, area, box.size));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final area = constraints.biggest;
        final float = GestureDetector(
          key: _childKey,
          onPanUpdate: (details) => _drag(details, area),
          onPanEnd: (_) {
            if (_position case final position?) widget.onMoved(position);
          },
          child: widget.child,
        );
        final position = _position;
        if (position == null) {
          return Padding(
            padding: widget.restingInset,
            child: Align(alignment: Alignment.bottomCenter, child: float),
          );
        }
        // Re-clamped every layout, so a rotation never leaves it off screen.
        final box = _childKey.currentContext?.findRenderObject() as RenderBox?;
        final size = box != null && box.hasSize ? box.size : Size.zero;
        final at = _clamp(position, area, size);
        return Stack(
          children: [Positioned(left: at.dx, top: at.dy, child: float)],
        );
      },
    );
  }
}
