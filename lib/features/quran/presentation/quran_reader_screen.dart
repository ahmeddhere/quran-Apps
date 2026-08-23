import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/mushaf.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/mushaf_colors.dart';
import '../../../core/utils/keep_screen_awake.dart';
import '../../bookmarks/domain/page_bookmark_factory.dart';
import '../../bookmarks/presentation/bookmark_provider.dart';
import '../../bookmarks/presentation/bookmarks_screen.dart';
import '../../reading_progress/presentation/reading_progress_provider.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../settings/presentation/theme_provider.dart';
import '../../translation/presentation/translation_picker_sheet.dart';
import '../data/mushaf_page_store.dart';
import '../domain/ayah.dart';
import '../domain/quran_metadata_repository.dart';
import 'widgets/ayah_highlight_layer.dart';
import 'widgets/go_to_page_dialog.dart';
import 'widgets/mushaf_page_surface.dart';
import 'widgets/quran_page_image.dart';
import 'widgets/quran_page_metadata.dart';
import 'widgets/quran_search_results.dart';
import 'widgets/reader_menu_button.dart';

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

  const QuranReaderScreen({super.key, required this.initialPage});

  @override
  State<QuranReaderScreen> createState() => _QuranReaderScreenState();
}

/// The three speed multipliers Auto Scroll's pace can be at, picked from a
/// control that is always on screen during a session — see
/// [_AutoScrollSpeedButton] — rather than a gesture the reader has to
/// discover or hold. [x1] is the original baseline pace Auto Scroll always
/// travelled at before speed was ever adjustable — 90 seconds to cross one
/// page — so a session opened without touching the control reads exactly as
/// it always did; [x1_5] and [x2] cross the same page in two thirds, and
/// half, that time.
enum _AutoScrollSpeed {
  x1(Duration(seconds: 90), '1x'),
  x1_5(Duration(seconds: 60), '1.5x'),
  x2(Duration(seconds: 45), '2x');

  /// How long Auto Scroll takes to cross the height of one page (its margin
  /// and the gap after it) at this speed.
  final Duration secondsPerPage;

  final String label;

  const _AutoScrollSpeed(this.secondsPerPage, this.label);

  /// One stop up, clamped at [x2] rather than wrapping past it: a control
  /// asked to speed up further than the fastest stop has nowhere sensible to
  /// go but stay there, not around to the slowest one.
  _AutoScrollSpeed get faster => switch (this) {
    _AutoScrollSpeed.x1 => _AutoScrollSpeed.x1_5,
    _AutoScrollSpeed.x1_5 => _AutoScrollSpeed.x2,
    _AutoScrollSpeed.x2 => _AutoScrollSpeed.x2,
  };

  /// One stop down, clamped at [x1] rather than wrapping past it — the
  /// mirror of [faster].
  _AutoScrollSpeed get slower => switch (this) {
    _AutoScrollSpeed.x1 => _AutoScrollSpeed.x1,
    _AutoScrollSpeed.x1_5 => _AutoScrollSpeed.x1,
    _AutoScrollSpeed.x2 => _AutoScrollSpeed.x1_5,
  };

  /// One stop forward, wrapping from [x2] back to [x1] rather than clamping
  /// — [_AutoScrollSpeedButton]'s own tap, as against a double tap's [faster]
  /// or [slower]: with only one button and three stops, cycling is the only
  /// way a plain tap reaches all of them, so unlike the edge gesture it has
  /// nowhere sensible to clamp at.
  _AutoScrollSpeed get next => switch (this) {
    _AutoScrollSpeed.x1 => _AutoScrollSpeed.x1_5,
    _AutoScrollSpeed.x1_5 => _AutoScrollSpeed.x2,
    _AutoScrollSpeed.x2 => _AutoScrollSpeed.x1,
  };
}

/// The direction a double tap on one of Auto Scroll's edge strips was read
/// as — shown back to the reader as a brief arrow so an otherwise invisible
/// tap zone (see [QuranReaderScreen._tapZoneWidth]) still confirms which side
/// it landed on. Purely a display concern: the speed change itself already
/// happened by the time this is set — see
/// [_QuranReaderScreenState._flashDoubleTapArrow].
enum _DoubleTapDirection { left, right }

/// The ticker feeds Auto Scroll's own drive, and a second controller — see
/// [_QuranReaderScreenState._doubleTapArrowController] — animates the
/// double-tap direction arrow, so this needs more than one ticker to vend.
class _QuranReaderScreenState extends State<QuranReaderScreen>
    with TickerProviderStateMixin {
  /// Width of the invisible edge zones that advance/rewind on tap.
  static const double _tapZoneWidth = 72;

  static const Duration _searchDelay = Duration(milliseconds: 300);

  /// Cap on the results panel, as a fraction of screen height, so the Mushaf
  /// page stays visible behind it.
  static const double _resultsHeightFraction = 0.45;

  /// Recreated, not just moved, at the start and end of every Auto Scroll
  /// session — see [_beginAutoScrollSession] and [_endAutoScrollSession] —
  /// so the paginated view it drives is always laid out on its very first
  /// frame at the exact page the reader left it on, with no jump-after-mount
  /// to be seen correcting it.
  late PageController _pageController;
  late int _currentPage;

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

  /// The speed Auto Scroll travels at — see [_AutoScrollSpeed] — set either
  /// by a double tap on either side of the page, through
  /// [_increaseAutoScrollSpeed] and [_decreaseAutoScrollSpeed], or by a tap
  /// on [_AutoScrollSpeedButton], the single control shown beside the Auto
  /// Scroll button throughout a session, which cycles onward through every
  /// stop. Reset to [_AutoScrollSpeed.x1] every time a fresh session begins
  /// — see [_beginAutoScrollSession] — so a session always starts at the
  /// same, baseline pace regardless of where an earlier one left off.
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

  /// False once the reader has been left alone in Auto Scroll's view for a
  /// while — the immersive state a tap on the page brings back from.
  bool _isTopBarVisible = true;

  Timer? _hideBarTimer;

  /// The reader's place inside each page that is currently mounted, kept here
  /// rather than inside the page so that a rotation cannot lose it.
  ///
  /// Only the page on screen ever holds a position other than its top: the
  /// others are returned to it once the Mushaf has settled, so a leaf turned in
  /// either direction always opens at the beginning of the page and no page can
  /// be part-skipped. See [_settleIdlePages].
  final Map<int, MushafPagePosition> _positions = <int, MushafPagePosition>{};

  /// One key per mounted page, reaching into its own [AyahHighlightLayer] so
  /// a long press [MushafPageSurface] reports can be handed straight to the
  /// page it landed on — see [_ayahLayerKeyFor]. Selection itself lives in
  /// that layer, not here; this map exists only to address it.
  final Map<int, GlobalKey<AyahHighlightLayerState>> _ayahLayerKeys =
      <int, GlobalKey<AyahHighlightLayerState>>{};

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

  /// Where a page's shape comes from, and where its render comes from.
  ///
  /// Read here rather than at each use because the geometry below is worked
  /// out in places that have no [BuildContext] to hand — a scroll callback, a
  /// ticker — and because a page's shape is asked for once per built item.
  ///
  /// Subscribed to, because on a first launch it does not yet know the shape
  /// of every page: the index is built in the background and reported when it
  /// lands, at which point the Mushaf has to be laid out again against the
  /// real shapes rather than the fallback it started on.
  MushafPageStore? _pageStoreListenedTo;

  late MushafPageStore _pageStore;

  void _onPageShapesChanged() {
    if (!mounted) return;
    setState(() {});
    _refitContinuousListIfNeeded(
      _continuousLayoutFor(MediaQuery.sizeOf(context)).extent,
    );
  }

  // Inline search state — the reader stays mounted throughout.
  final TextEditingController _searchField = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  bool _isSearchOpen = false;
  bool _isSearching = false;
  Timer? _searchDebounce;
  List<Ayah> _searchResults = const [];

  /// Incremented per query so a slow search cannot overwrite a newer one.
  int _searchToken = 0;

  @override
  void initState() {
    super.initState();
    _currentPage = Mushaf.clampPage(widget.initialPage);
    _pageController = PageController(initialPage: _currentPage - 1);
    _continuousScrollController = ScrollController()
      ..addListener(_onContinuousScrollChanged);
    _autoScrollTicker = AnimationController.unbounded(vsync: this)
      ..addListener(_onAutoScrollTick);
    _doubleTapArrowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      reverseDuration: const Duration(milliseconds: 260),
    )..addStatusListener(_onDoubleTapArrowStatusChanged);
  }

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
    _pageStore = context.read<MushafPageStore>();
    if (!identical(_pageStoreListenedTo, _pageStore)) {
      _pageStoreListenedTo?.removeListener(_onPageShapesChanged);
      _pageStoreListenedTo = _pageStore..addListener(_onPageShapesChanged);
    }

    // A rotation arrives here, MediaQuery being an inherited dependency of the
    // build below — early enough that the reader has already reacted before
    // the first frame in the new orientation is laid out.
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final rotated = isLandscape != _isLandscape;
    if (rotated) {
      setState(() => _isLandscape = isLandscape);
      // A rotation is itself a moment worth showing the bar for — the reader
      // needs the title and controls back while they get their bearings —
      // and it goes back to hiding on the same schedule as any other pause.
      if (_autoScrollViewActive) {
        _revealBar();
        _scheduleBarHide();
      }
    }

    _refitContinuousListIfNeeded(
      _continuousLayoutFor(MediaQuery.sizeOf(context)).extent,
    );
  }

  @override
  void dispose() {
    _pageStoreListenedTo?.removeListener(_onPageShapesChanged);
    _readingProgress?.commitCurrentPage(_currentPage);
    _searchDebounce?.cancel();
    _searchField.dispose();
    _searchFocus.dispose();
    _hideBarTimer?.cancel();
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

  void _goToPage(int pageNumber) {
    final target = Mushaf.clampPage(pageNumber) - 1;
    final duration = AppMotion.duration(context, AppMotion.slow);

    // Reduced motion has to take the jump itself: animateToPage asserts on a
    // zero duration rather than jumping, so passing the zero through would throw
    // on every navigation — edge tap, Go To Page and search hit alike — for
    // exactly the readers who asked for less movement.
    if (duration == Duration.zero) {
      _pageController.jumpToPage(target);
      return;
    }

    _pageController.animateToPage(
      target,
      duration: duration,
      // A strong ease-out: the leaf starts moving on the frame the reader
      // tapped and settles into place, rather than easing away from the touch.
      curve: AppMotion.enter,
    );
  }

  /// A page turn is confirmed by the page itself moving, but the edge zones are
  /// invisible — without this the reader cannot tell a missed tap from a tap
  /// on the first or last page, which does nothing.
  void _turnPage(int target) {
    HapticFeedback.selectionClick();
    _goToPage(target);
  }

  /// Toward the right in RTL: the next page of the Mushaf.
  void _goToNextPage() {
    if (_canGoNext) _turnPage(_currentPage + 1);
  }

  /// Toward the left in RTL: the previous page of the Mushaf.
  void _goToPreviousPage() {
    if (_canGoPrevious) _turnPage(_currentPage - 1);
  }

  void _onPageChanged(int index) {
    final pageNumber = index + 1;
    setState(() => _currentPage = pageNumber);
    context.read<ReadingProgressProvider>().updateCurrentPage(pageNumber);
  }

  // ---- Auto Scroll's view ---------------------------------------------

  /// The gap left after each page in the continuous list, stated as a
  /// number of the Mushaf's own lines rather than a bare figure of dp — so
  /// it stays proportional to the page instead of reading as wider or
  /// narrower relative to it on a bigger screen. Kept tight rather than at a
  /// full margin's worth: Auto Scroll is meant to read as one page flowing
  /// into the next, and a wide gap reads as a pause between two separate
  /// sheets instead.
  static const double _continuousGapLines = 1.25;

  static const double _continuousGapFraction =
      _continuousGapLines / Mushaf.linesPerPage;

  /// The Scaffold body's own height, given the full window height — the
  /// space left once the app bar has taken its fixed share. Every mode
  /// shares one Scaffold and one app bar of one height, so this is the exact
  /// box the paginated view's own [QuranPageMetadata] is laid out in — not
  /// an estimate of it.
  static double _bodyHeightFor(double windowHeight) =>
      windowHeight - kToolbarHeight - AppSizes.hairline;

  /// The window each item in the continuous list is given for its own
  /// [QuranPageMetadata] margin: [_bodyHeightFor], the same box the
  /// paginated view's own margin is laid out in, so the page inside it
  /// (centred within, the same as [MushafPageSurface] centres an unzoomed
  /// page) sits at the very same place on screen — *unless* that box is too
  /// short to show the page at its own natural, width-fit size, which
  /// [MushafPageSurface] would answer by fitting the width and letting the
  /// reader pan the rest into view. A fixed-extent list has no page-local
  /// pan to offer, so it answers the same question the other way: the
  /// margin simply grows to fit the width-fit page whole, tall as that
  /// makes the item, rather than shrinking the page down to fit a margin
  /// that was only ever a stand-in for the paginated view's own window.
  /// Portrait is never affected — there the body is already the taller of
  /// the two — so a page turned into Auto Scroll or back from it is still
  /// pixels that do not move underneath the reader there.
  ///
  /// The gap after it is stated in the Mushaf's own lines rather than a bare
  /// figure of dp, off the page's own width-fit height rather than the
  /// margin's — so it stays proportional to the *script*, the thing a line
  /// count is actually describing, instead of growing or shrinking with an
  /// app bar it has nothing to do with. All of it a plain function of the
  /// window's own size and of the Mushaf's own tallest page, which
  /// [MushafPageStore] knows before a page has been drawn: it lets the list
  /// (and a rotation's refit) be laid out on the very first frame, with
  /// nothing to wait for.
  ({double imageHeight, double metadataHeight, double gap, double extent})
  _continuousLayoutFor(Size windowSize) {
    // The *tallest* page in the Mushaf, not the page being drawn: the list
    // gives every leaf one extent, so that extent has to be the one which
    // fits them all. A shorter page is centred in it, exactly as the
    // paginated view centres a page in a window taller than it.
    final imageHeight = windowSize.width / _pageStore.narrowestAspectRatio;
    final bodyHeight = _bodyHeightFor(windowSize.height);
    final heightForWholePage = QuranPageMetadata.totalHeightFor(imageHeight);
    final metadataHeight = bodyHeight > heightForWholePage
        ? bodyHeight
        : heightForWholePage;
    final gap = imageHeight * _continuousGapFraction;
    return (
      imageHeight: imageHeight,
      metadataHeight: metadataHeight,
      gap: gap,
      extent: metadataHeight + gap,
    );
  }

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
    final initialOffset = ((targetPage - 1) * extent).clamp(
      0.0,
      estimatedMaxOffset,
    );

    _continuousScrollController
      ..removeListener(_onContinuousScrollChanged)
      ..dispose();
    _continuousScrollController = ScrollController(
      initialScrollOffset: initialOffset,
    )..addListener(_onContinuousScrollChanged);

    _hideBarTimer?.cancel();
    setState(() {
      _autoScrollViewActive = true;
      _autoScrollSpeed = _AutoScrollSpeed.x1;
      _continuousPageFraction = 0;
      _isTopBarVisible = true;
    });

    // Deferred a frame: the ticker needs the list actually attached — just
    // mounted by the setState above — before it can read an offset off it.
    // The list itself is already sitting at the right page from the moment
    // it mounts, so nothing about *that* is waiting on this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _resumeAutoScroll();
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
    _hideBarTimer?.cancel();
    _doubleTapArrowHideTimer?.cancel();
    _doubleTapArrowController.value = 0;

    _pageController.dispose();
    _pageController = PageController(initialPage: targetPage - 1);

    setState(() {
      _autoScrollViewActive = false;
      _continuousPageFraction = 0;
      _isTopBarVisible = true;
      _doubleTapArrowSide = null;
    });
  }

  /// A tap on the middle of Auto Scroll's view: pauses a running session
  /// exactly where it stands, or resumes one the reader had paused. The view
  /// itself never changes, only whether the ticker is moving — see
  /// [_toggleAutoScroll] for the button that starts and ends the session this
  /// pauses within.
  void _toggleAutoScrollPause() {
    if (!_autoScrollViewActive) return;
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
  /// second tap is not following — pausing or resuming, unless it landed in
  /// one of the two edge strips, where a single tap does nothing.
  void _onContinuousTapUp(double dx, double windowWidth) {
    if (_inSpeedZone(dx, windowWidth)) return;
    _toggleAutoScrollPause();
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
    _revealBar();
    _hideBarTimer?.cancel();
    setState(() => _isAutoScrolling = true);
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
  void _pauseAutoScroll({bool endOfMushaf = false}) {
    if (!_isAutoScrolling) return;
    setState(() => _isAutoScrolling = false);
    _autoScrollTicker.stop();
    // Back to the immersive schedule now that nothing needs the bar held
    // open for it.
    _scheduleBarHide();
    if (endOfMushaf) {
      HapticFeedback.lightImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Auto-scroll stopped — end of the Mushaf'),
        ),
      );
    }
  }

  void _increaseAutoScrollSpeed() =>
      _setAutoScrollSpeed(_autoScrollSpeed.faster);

  void _decreaseAutoScrollSpeed() =>
      _setAutoScrollSpeed(_autoScrollSpeed.slower);

  /// [_AutoScrollSpeedButton]'s own tap — the direct counterpart to the edge
  /// double tap's [_increaseAutoScrollSpeed] and [_decreaseAutoScrollSpeed],
  /// stepping forward through every stop instead of toward one edge.
  void _cycleAutoScrollSpeed() => _setAutoScrollSpeed(_autoScrollSpeed.next);

  /// Moves to a different speed on [_AutoScrollSpeed] — from the edge double
  /// tap, or a direct tap on [_AutoScrollSpeedButton]. Re-aims the ticker
  /// immediately if a session is actively moving, so the new speed is felt at
  /// once rather than only on the next resume, without otherwise disturbing
  /// the list's current position.
  void _setAutoScrollSpeed(_AutoScrollSpeed speed) {
    if (speed == _autoScrollSpeed) return;
    HapticFeedback.selectionClick();
    setState(() => _autoScrollSpeed = speed);
    if (_isAutoScrolling) _resumeAutoScrollTicker();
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
  void _resumeAutoScrollTicker() {
    if (!_isAutoScrolling || !_continuousScrollController.hasClients) return;
    final maxExtent = _continuousScrollController.position.maxScrollExtent;
    final remaining = maxExtent - _autoScrollTicker.value;
    if (remaining <= 0.5) {
      _pauseAutoScroll(endOfMushaf: true);
      return;
    }

    final extent =
        _continuousItemExtent ??
        _continuousLayoutFor(MediaQuery.sizeOf(context)).extent;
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
        .animateTo(maxExtent, duration: legDuration)
        .whenCompleteOrCancel(() {
          if (!mounted || !_isAutoScrolling) return;
          if ((_autoScrollTicker.value - maxExtent).abs() < 0.5) {
            _pauseAutoScroll(endOfMushaf: true);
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
    final page = position.pixels >= position.maxScrollExtent - 0.5
        ? Mushaf.lastPage
        : Mushaf.clampPage((position.pixels / extent).floor() + 1);
    final raw = position.pixels / extent;
    _continuousPageFraction = (raw - (page - 1)).clamp(0.0, 1.0);
    if (page == _currentPage) return;
    setState(() => _currentPage = page);
    context.read<ReadingProgressProvider>().updateCurrentPage(page);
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
      _revealBar();
    } else if (notification is ScrollEndNotification) {
      // Guarded on the hold rather than fired unconditionally: a
      // programmatic end (Auto-Scroll's own jumps included) never set the
      // hold in the first place, so there is nothing here for it to release.
      if (_autoScrollHeld) {
        _autoScrollHeld = false;
        // Brings the ticker to wherever the reader actually let the list go
        // — which may not be where its own arithmetic would have placed it
        // — and picks the pace back up from there.
        if (_continuousScrollController.hasClients) {
          _autoScrollTicker.value = _continuousScrollController.offset;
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

    final target = (_currentPage - 1 + _continuousPageFraction) * newExtent;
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

  /// The top bar's tap-to-reveal window. Long enough to read the title before
  /// it goes again, short enough that it gets out of the way of the page
  /// promptly once the reader has looked.
  static const Duration _barHideDelay = Duration(seconds: 3);

  void _revealBar() {
    _hideBarTimer?.cancel();
    if (!_isTopBarVisible) setState(() => _isTopBarVisible = true);
  }

  void _scheduleBarHide() {
    _hideBarTimer?.cancel();
    // A running session keeps the bar open the whole time: it is carrying
    // the reader's position — Surah, Juz' and page — onward on its own, with
    // no tap to bring the indicators back if they faded, so they stay put
    // instead. A paused session keeps the immersive fade, the same as manual
    // scrolling always has.
    if (!_autoScrollViewActive || _isAutoScrolling) return;
    _hideBarTimer = Timer(_barHideDelay, () {
      if (mounted) setState(() => _isTopBarVisible = false);
    });
  }

  // ---- search -------------------------------------------------------------

  void _openSearch() {
    setState(() => _isSearchOpen = true);
    // Focus after the field exists so the soft keyboard opens immediately.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  void _closeSearch() {
    _searchDebounce?.cancel();
    _searchFocus.unfocus();
    setState(() {
      _isSearchOpen = false;
      _searchField.clear();
      _searchResults = const [];
      _isSearching = false;
    });
  }

  void _onSearchChanged(String query) {
    _searchDebounce?.cancel();
    if (query.trim().isEmpty) {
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
    // Ignore results from a query the user has already typed past.
    if (!mounted || token != _searchToken) return;
    setState(() {
      _searchResults = results;
      _isSearching = false;
    });
  }

  void _onSelectResult(Ayah ayah) {
    final page = context.read<QuranMetadataRepository>().pageForAyah(
      ayah.surahId,
      ayah.ayahNumber,
    );
    _closeSearch();
    _goToPage(page);
  }

  void _clearSearch() {
    _searchField.clear();
    _onSearchChanged('');
    _searchFocus.requestFocus();
  }

  // ---- menu ---------------------------------------------------------------

  Future<void> _onMenuSelected(ReaderMenuAction action) async {
    switch (action) {
      case ReaderMenuAction.search:
        _openSearch();
      case ReaderMenuAction.goToPage:
        final target = await GoToPageDialog.show(
          context,
          currentPage: _currentPage,
        );
        if (target != null) _goToPage(target);
      case ReaderMenuAction.bookmarks:
        // The screen returns a page rather than opening the reader itself, so
        // following a bookmark turns *this* reader to it instead of stacking a
        // second one on top with its own separate position.
        final saved = await BookmarksScreen.show(context);
        if (saved != null) _goToPage(saved);
      case ReaderMenuAction.darkMode:
        await context.read<ThemeProvider>().toggleDarkMode(context);
      case ReaderMenuAction.settings:
        await SettingsScreen.show(context);
    }
  }

  // ---- build --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final colors = MushafColors.of(context);

    // Reading is minutes of looking at a page without touching it, which is
    // what the system's idle timer reads as an idle device. The wakelock is
    // held for exactly as long as the reader is on screen — in either
    // orientation, since a rotation does not remount this — and dropped the
    // moment it is popped or the app is backgrounded.
    return KeepScreenAwake(
      child: PopScope(
        canPop: !_isSearchOpen,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _isSearchOpen) {
            _closeSearch();
            return;
          }
          context.read<ReadingProgressProvider>().commitCurrentPage(
            _currentPage,
          );
        },
        child: Scaffold(
          backgroundColor: colors.pageBackground,
          // The soft keyboard must overlay the reader, never resize it: with the
          // default (true) the body shrinks by the keyboard inset and the Mushaf
          // page is squashed while searching.
          resizeToAvoidBottomInset: false,
          appBar: _autoScrollViewActive
              ? _immersiveAppBar(colors)
              : _appBar(colors),
          // No bottomNavigationBar: the Mushaf page uses the full screen height.
          body: _body(colors),
        ),
      ),
    );
  }

  /// The reader's own bar, wrapped so Auto Scroll's view can fade it out of
  /// the way and back — the bar's reserved height never changes, only
  /// whether it is drawn and able to take a touch, so nothing else in the
  /// layout has to react to it coming and going.
  PreferredSizeWidget _immersiveAppBar(MushafColors colors) {
    final bar = _appBar(colors);
    return PreferredSize(
      preferredSize: bar.preferredSize,
      child: AnimatedOpacity(
        duration: AppMotion.duration(context, AppMotion.standard),
        curve: AppMotion.enter,
        opacity: _isTopBarVisible ? 1 : 0,
        child: IgnorePointer(ignoring: !_isTopBarVisible, child: bar),
      ),
    );
  }

  PreferredSizeWidget _appBar(MushafColors colors) {
    final onBar = colors.onReaderBar;
    return AppBar(
      backgroundColor: colors.readerBar,
      foregroundColor: onBar,
      // Keep the system bars in step with the theme so the reader is dark edge
      // to edge.
      systemOverlayStyle:
          (Theme.of(context).brightness == Brightness.dark
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark)
              .copyWith(
                statusBarColor: colors.readerBar,
                systemNavigationBarColor: colors.pageBackground,
              ),
      titleSpacing: _isSearchOpen ? 0 : null,
      // Exits search only — the reader itself stays put. Outside search the
      // slot falls back to the Scaffold's own back button.
      leading: _isSearchOpen
          ? IconButton(
              icon: const Icon(Icons.arrow_back),
              tooltip: 'Close search',
              onPressed: _closeSearch,
            )
          : null,
      title: _isSearchOpen ? _searchTitle(onBar) : _pageTitle(onBar),
      // A hairline under the bar showing how far through the Mushaf the reader
      // is. It rides on the bar rather than over the page, so the sheet itself
      // stays uninterrupted, and it fills from the right to match the Mushaf's
      // own direction.
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(AppSizes.hairline),
        child: _ReadingProgressBar(
          progress: _currentPage / Mushaf.pageCount,
          color: onBar,
        ),
      ),
      // The bar keeps its actions while searching, so the reader's controls
      // stay where they were.
      actions: [
        // The clear button occupies a fixed-width slot whether or not it is
        // visible. Adding and removing the button as text comes and goes would
        // shift every other action sideways on the first keystroke.
        if (_isSearchOpen)
          SizedBox(
            width: AppSizes.minTapTarget,
            child: _searchField.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.clear),
                    tooltip: 'Clear',
                    onPressed: _clearSearch,
                  ),
          ),
        // Only present for the life of a session — see _AutoScrollSpeedButton
        // — so the bar carries no speed control at all outside Auto Scroll,
        // the same as before speed was ever adjustable. Placed just before
        // the Auto Scroll button itself, so the two read as one group.
        if (!_isSearchOpen && _autoScrollViewActive)
          _AutoScrollSpeedButton(
            speed: _autoScrollSpeed,
            onPressed: _cycleAutoScrollSpeed,
          ),
        // The reader's one control for the whole feature: from the paginated
        // view a tap starts a session and shows Auto Scroll's view in the
        // same motion — see _toggleAutoScroll.
        if (!_isSearchOpen)
          _AutoScrollButton(
            isActive: _autoScrollViewActive,
            onPressed: _toggleAutoScroll,
          ),
        if (!_isSearchOpen && !_autoScrollViewActive)
          IconButton(
            icon: const Icon(Icons.language),
            tooltip: 'Translation',
            onPressed: () => showTranslationPicker(context),
          ),
        _BookmarkAction(pageNumber: _currentPage),
        ReaderMenuButton(onSelected: _onMenuSelected),
      ],
    );
  }

  Widget _searchTitle(Color onBar) {
    final style = Theme.of(
      context,
    ).textTheme.bodyLarge?.copyWith(color: onBar, height: 1.2);

    return TextField(
      controller: _searchField,
      focusNode: _searchFocus,
      autofocus: true,
      textInputAction: TextInputAction.search,
      style: style,
      cursorColor: onBar,
      decoration: InputDecoration(
        hintText: 'Search the Quran',
        hintStyle: style?.copyWith(color: onBar.withValues(alpha: 0.5)),
        border: InputBorder.none,
        // The bar already frames the field; the theme's outlined default would
        // draw a box inside a box.
        isCollapsed: true,
      ),
      onChanged: _onSearchChanged,
      onSubmitted: _runSearch,
    );
  }

  /// The Surah name and page number, exactly as normal reading shows them —
  /// unchanged by Auto Scroll. Juz' is not repeated here in either mode: the
  /// paginated view already prints it in [QuranPageMetadata]'s own margin,
  /// and Auto Scroll's bar keeps the same layout that view does rather than
  /// growing a second, bar-only place for it.
  Widget _pageTitle(Color onBar) {
    final textTheme = Theme.of(context).textTheme;
    final repository = context.read<QuranMetadataRepository>();
    final surah = repository.getSurahForPage(_currentPage);
    final captionStyle = textTheme.bodySmall?.copyWith(
      // 0.7 of the bar's ink rather than a fixed grey, so the caption
      // keeps the same relationship to the title in both themes.
      color: onBar.withValues(alpha: 0.7),
      height: 1.2,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          surah.arabicName,
          textDirection: TextDirection.rtl,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.titleMedium?.copyWith(color: onBar),
        ),
        Text('page $_currentPage', style: captionStyle),
      ],
    );
  }

  Widget _body(MushafColors colors) {
    final repository = context.read<QuranMetadataRepository>();

    // bottom: false — when the keyboard appears the system inset collapses
    // MediaQuery.padding.bottom to zero, and a bottom-aware SafeArea would grow
    // the page by that amount, showing up as a small jump. The page simply owns
    // the full height instead.
    //
    // The two gap catchers below sit *outside* this SafeArea on purpose — see
    // their own doc comment for why the edge zones inside it are not, on
    // their own, enough once a side carries an inset.
    final safeArea = MediaQuery.paddingOf(context);

    return Stack(
      children: [
        Positioned.fill(
          child: SafeArea(
            bottom: false,
            child: ColoredBox(
              color: colors.pageBackground,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: _autoScrollViewActive
                        ? _continuousBody(repository)
                        : _paginatedBody(repository),
                  ),
                  // Physical edge zones. These use tap-only recognizers, so a
                  // horizontal drag still reaches the PageView behind them.
                  //
                  // Absent in Auto Scroll's view along with the PageView they
                  // belong to: there is no leaf here for them to turn.
                  if (!_isSearchOpen && !_autoScrollViewActive) ...[
                    _EdgeTapZone(
                      alignment: Alignment.centerLeft,
                      width: _tapZoneWidth,
                      // Labelled in Mushaf terms, not screen terms: toward the
                      // left edge is the previous page however the device is
                      // laid out.
                      label: 'Previous page',
                      onTap: _canGoPrevious ? _goToPreviousPage : null,
                    ),
                    _EdgeTapZone(
                      alignment: Alignment.centerRight,
                      width: _tapZoneWidth,
                      label: 'Next page',
                      onTap: _canGoNext ? _goToNextPage : null,
                    ),
                  ],
                  // Results drop down from the bar and are capped in height,
                  // so the Mushaf page stays visible behind them. With an
                  // empty query nothing is shown at all — only the bar
                  // changes.
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: _resultsPanel(repository),
                  ),
                ],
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
        if (!_isSearchOpen && safeArea.left > 0)
          _EdgeGestureGapCatcher(
            alignment: Alignment.centerLeft,
            width: safeArea.left,
            onTap: !_autoScrollViewActive && _canGoPrevious
                ? _goToPreviousPage
                : null,
            onDoubleTap: _autoScrollViewActive
                ? () {
                    _flashDoubleTapArrow(_DoubleTapDirection.left);
                    _decreaseAutoScrollSpeed();
                  }
                : null,
          ),
        if (!_isSearchOpen && safeArea.right > 0)
          _EdgeGestureGapCatcher(
            alignment: Alignment.centerRight,
            width: safeArea.right,
            onTap: !_autoScrollViewActive && _canGoNext ? _goToNextPage : null,
            onDoubleTap: _autoScrollViewActive
                ? () {
                    _flashDoubleTapArrow(_DoubleTapDirection.right);
                    _increaseAutoScrollSpeed();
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
        if (_autoScrollViewActive && _doubleTapArrowSide != null)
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
      ],
    );
  }

  /// The reader as it has always been: one leaf turned at a time.
  Widget _paginatedBody(QuranMetadataRepository repository) {
    // The Mushaf coming to rest is when a leaf the reader has turned away from
    // may safely be returned to its top: at the moment the page *number*
    // changed, half of the outgoing leaf was still on screen and resetting it
    // then would be a visible snap.
    return NotificationListener<ScrollEndNotification>(
      onNotification: (_) {
        _settleIdlePages();
        // False: the notification is only being observed, and the reader has
        // no ancestor waiting on it.
        return false;
      },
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
        onPageChanged: _onPageChanged,
        // index is 0-based, page numbers are 1-based: index i always maps to
        // page i + 1, keeping the Mushaf order 1 -> 604 regardless of reading
        // direction.
        itemBuilder: (context, index) {
          final page = repository.getPage(index + 1);
          // Surah, Juz' and page number all come from the database record for
          // this page, so the margins stay in step with the scan they frame.
          return QuranPageMetadata(
            key: ValueKey(page.pageNumber),
            pageNumber: page.pageNumber,
            surahName: repository.getSurahForPage(page.pageNumber).arabicName,
            juzNumber: page.juzNumber,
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
              // Excluded from the same edge strip _EdgeTapZone owns for
              // turning pages — see _AyahTapGestureRecognizer's own doc for
              // why this can't just race a second tap recognizer there.
              onTapAt: (fraction) => _ayahLayerKeyFor(
                page.pageNumber,
              ).currentState?.handleTapAt(fraction),
              tapExclusionWidth: _tapZoneWidth,
              child: AyahHighlightLayer(
                key: _ayahLayerKeyFor(page.pageNumber),
                pageNumber: page.pageNumber,
                child: QuranPageImage(pageNumber: page.pageNumber),
              ),
            ),
          );
        },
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
  Widget _continuousBody(QuranMetadataRepository repository) {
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
                // A single tap in the middle pauses or resumes the session
                // where it stands; a double tap in either edge strip changes
                // the pace. One detector for both, rather than a second one
                // stacked over just the edges: two separate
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
                  child: ListView.builder(
                    controller: _continuousScrollController,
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
                                  .arabicName,
                              juzNumber: page.juzNumber,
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
                                  child: QuranPageImage(
                                    pageNumber: page.pageNumber,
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
          label: 'Decrease auto-scroll speed',
          onActivate: _decreaseAutoScrollSpeed,
        ),
        _AutoScrollSpeedZoneSemantics(
          alignment: Alignment.centerRight,
          width: _tapZoneWidth,
          label: 'Increase auto-scroll speed',
          onActivate: _increaseAutoScrollSpeed,
        ),
      ],
    );
  }

  /// The results panel, faded and slid in from under the bar rather than
  /// snapped into place: a full-width sheet that simply exists on the next
  /// frame reads as a glitch, and the slide says where it came from.
  Widget _resultsPanel(QuranMetadataRepository repository) {
    final showResults = _isSearchOpen && _searchField.text.trim().isNotEmpty;

    return AnimatedSwitcher(
      duration: AppMotion.duration(context, AppMotion.standard),
      reverseDuration: AppMotion.duration(context, AppMotion.fast),
      switchInCurve: AppMotion.enter,
      switchOutCurve: AppMotion.exit,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, -0.04),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: !showResults
          ? const SizedBox.shrink()
          : ConstrainedBox(
              key: const ValueKey('results'),
              constraints: BoxConstraints(
                maxHeight:
                    MediaQuery.sizeOf(context).height * _resultsHeightFraction,
              ),
              child: QuranSearchResults(
                results: _searchResults,
                isSearching: _isSearching,
                surahs: repository.getSurahs(),
                onSelect: _onSelectResult,
              ),
            ),
    );
  }
}

/// The reader's position in the Mushaf, as a hairline under the top bar.
///
/// It fills from the right because the Mushaf does: on page 1 the line is a
/// sliver at the right edge and it grows leftward toward 604, matching the
/// direction the reader is already turning pages in.
class _ReadingProgressBar extends StatelessWidget {
  /// 0..1 through the Mushaf.
  final double progress;

  /// The bar's own ink, tinted down — this is an indicator, not a control.
  final Color color;

  const _ReadingProgressBar({required this.progress, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSizes.hairline,
      child: Align(
        // Explicit, so the fill's anchor never follows the ambient direction.
        alignment: Alignment.centerRight,
        child: TweenAnimationBuilder<double>(
          // A jump from the index or a search hit slides the line to its new
          // length instead of teleporting; a swipe advances it by so little
          // that the animation is invisible either way.
          duration: AppMotion.duration(context, AppMotion.slow),
          curve: AppMotion.enter,
          tween: Tween<double>(end: progress.clamp(0.0, 1.0)),
          builder: (context, value, _) => FractionallySizedBox(
            widthFactor: value,
            child: ColoredBox(color: color.withValues(alpha: 0.35)),
          ),
        ),
      ),
    );
  }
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

    return IconButton(
      tooltip: isBookmarked ? 'Remove bookmark' : 'Add bookmark',
      // The outline and the filled mark occupy the same space, so swapping
      // them outright is a flicker with no direction. Crossfading through a
      // slight scale reads as the same mark filling in.
      icon: AnimatedSwitcher(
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
        child: Icon(
          isBookmarked ? Icons.bookmark : Icons.bookmark_border,
          key: ValueKey(isBookmarked),
        ),
      ),
      onPressed: () => _toggle(context),
    );
  }
}

/// The reader's one Auto Scroll control, for the top bar's action row. One
/// tap starts a session and shows its view; one tap ends it and returns to
/// the paginated view. Pausing and resuming within a session is a different
/// gesture — a tap on the middle of the page — that this button plays no
/// part in.
///
/// [Icons.swipe_vertical] is the glyph on purpose: it reads directly as
/// "the page scrolls", rather than borrowing the book glyph already used by
/// the menu ([Icons.menu_book_outlined]).
///
/// A single tap is the whole of this control's gesture surface — no long
/// press to hold: speed is instead its own button shown beside this one
/// throughout a session (see [_AutoScrollSpeedButton]) so it works without
/// ever holding anything down.
class _AutoScrollButton extends StatelessWidget {
  final bool isActive;
  final VoidCallback onPressed;

  const _AutoScrollButton({required this.isActive, required this.onPressed});

  /// The active pill behind the glyph. Enough to read as a lit control
  /// against the bar in both themes, not enough to compete with the page.
  static const double _pillAlpha = 0.16;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    // One node for the button and its state, so a screen reader announces
    // "Auto-scroll, on" rather than reading the control and its state as two
    // separate things.
    return MergeSemantics(
      child: Semantics(
        toggled: isActive,
        child: IconButton(
          tooltip: isActive ? 'Exit auto-scroll' : 'Auto-scroll',
          // Null when inactive, so the app bar's own foreground colour comes
          // through and the button matches the bookmark and menu beside it.
          style: IconButton.styleFrom(
            backgroundColor: isActive
                ? scheme.primary.withValues(alpha: _pillAlpha)
                : null,
            foregroundColor: isActive ? scheme.primary : null,
          ),
          // Filled when on, outlined when off — a difference in shape, so
          // the state does not rest on the accent colour alone.
          icon: AnimatedSwitcher(
            duration: AppMotion.duration(context, AppMotion.press),
            switchInCurve: AppMotion.enter,
            switchOutCurve: AppMotion.exit,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.85, end: 1).animate(animation),
                child: child,
              ),
            ),
            child: Icon(
              isActive ? Icons.swipe_vertical : Icons.swipe_vertical_outlined,
              key: ValueKey(isActive),
            ),
          ),
          onPressed: () {
            HapticFeedback.lightImpact();
            onPressed();
          },
        ),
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

  final VoidCallback? onTap;

  const _EdgeTapZone({
    required this.alignment,
    required this.width,
    required this.label,
    required this.onTap,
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
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: onTap,
          child: SizedBox(width: width, height: double.infinity),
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
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: onTap,
          onDoubleTap: onDoubleTap,
          child: SizedBox(width: width, height: double.infinity),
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
              ? Icons.keyboard_double_arrow_left
              : Icons.keyboard_double_arrow_right,
          color: Colors.white,
          size: 36,
        ),
      ),
    );
  }
}

/// The reader's one place to see and change Auto Scroll's current pace,
/// shown in the bar beside [_AutoScrollButton] for the whole of a session —
/// the control [_AutoScrollButton]'s own tap alone cannot reach, and the
/// reason speed no longer needs a long press to set. A tap cycles onward
/// through every stop on [_AutoScrollSpeed] — 1x -> 1.5x -> 2x -> 1x — so
/// the one button reaches all three without needing the room three side by
/// side would take in the bar; the edge double tap reaches the same stops
/// directly, from whichever side asks for slower or faster.
class _AutoScrollSpeedButton extends StatelessWidget {
  final _AutoScrollSpeed speed;
  final VoidCallback onPressed;

  const _AutoScrollSpeedButton({required this.speed, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: Semantics(
        button: true,
        label: 'Auto-scroll speed, ${speed.label}',
        hint: 'Double tap to change speed',
        child: Material(
          color: scheme.primary.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            // No haptic of its own — _setAutoScrollSpeed already fires one,
            // and it is reached from here the same as from the edge double
            // tap.
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: AnimatedSwitcher(
                duration: AppMotion.duration(context, AppMotion.press),
                switchInCurve: AppMotion.enter,
                switchOutCurve: AppMotion.exit,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween<double>(
                      begin: 0.85,
                      end: 1,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: Text(
                  speed.label,
                  key: ValueKey(speed),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
