import 'dart:async';

import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/reader_chrome_tokens.dart';
import '../../../core/theme/reading_typography.dart';
import '../../../core/utils/arabic_text.dart';
import '../../../core/widgets/app_menu_sheet.dart';
import '../../../core/widgets/draggable_player.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../activity/presentation/activity_provider.dart';
import '../../audio/presentation/widgets/now_playing_top_bar.dart';
import '../../quran/presentation/widgets/glass_app_bar.dart';
import '../../quran/presentation/widgets/immersive_quick_actions.dart';
import '../../quran/presentation/widgets/quran_search_results.dart';
import '../../quran/presentation/widgets/reader_bottom_nav.dart';
import '../../quran/presentation/widgets/reader_top_bar.dart';
import '../../settings/presentation/widgets/app_bar_theme_toggle.dart';
import '../data/hadith_audio_controller.dart';
import '../domain/hadith.dart';
import '../domain/hadith_baab.dart';
import '../domain/hadith_book.dart';
import '../domain/hadith_chapter.dart';
import '../domain/hadith_markup.dart';
import '../domain/hadith_metadata.dart';
import '../domain/hadith_scholarly.dart';
import 'hadith_baab_list_screen.dart';
import 'hadith_bookmark_provider.dart';
import 'hadith_bookmarks_screen.dart';
import 'hadith_number_lookup.dart';
import 'hadith_provider.dart';
import 'hadith_reader_colors.dart';
import 'hadith_reader_pages.dart';
import 'hadith_screen.dart';
import 'hadith_search_screen.dart';
import 'hadith_takhrij.dart';
import 'hadith_toc_screen.dart';
import 'isnad_parser.dart';
import 'widgets/go_to_hadith_number_dialog.dart';
import 'widgets/hadith_audio_player_bar.dart';
import 'widgets/hadith_book_search_sheet.dart';
import 'widgets/hadith_bottom_nav.dart';
import 'widgets/hadith_bottom_sheet.dart';
import 'widgets/hadith_list_tile.dart';
import 'widgets/hadith_range_sheet.dart';
import 'widgets/hadith_structured_text.dart';
import 'widgets/hadith_tool_contents.dart';
import 'widgets/hadith_tools_layer.dart';
import 'widgets/narrator_info_sheet.dart';
import 'widgets/narrator_span.dart';

/// One hadith, read in full — the last step of Nine Books → Chapters →
/// Hadith Detail. Swipeable across [book]'s *whole* hadith list, not just
/// the chapter [initialHadithId] was opened from: finishing the last
/// hadith of a chapter and swiping once more continues straight into the
/// next chapter's first hadith, rather than stopping — a book is one
/// continuous read, not a stack of separate chapter readers.
class HadithPage extends StatefulWidget {
  final HadithBook book;
  final int initialHadithId;

  /// How to leave the Hadith feature and switch to a different Mushaf-reader
  /// destination — this is what the reader's own [ReaderBottomNav] fires,
  /// exactly like the Mushaf reader's Tools/Sessions/Fiqh screens already
  /// do. Threaded here from `QuranReaderScreen._openHadith` through every
  /// screen leading to this one — see `HadithScreen`.
  final ValueChanged<ReaderDestination> onSwitchDestination;

  /// Open on the title page of the Baab (or Kitab) [initialHadithId] opens,
  /// when it is that section's first hadith — what entering a Baab or Kitab
  /// from its list does. A hadith reached any other way (search, bookmark,
  /// a saved position) opens on the hadith itself.
  final bool openAtSectionStart;

  const HadithPage({
    super.key,
    required this.book,
    required this.initialHadithId,
    required this.onSwitchDestination,
    this.openAtSectionStart = false,
  });

  static Future<void> show(
    BuildContext context, {
    required HadithBook book,
    required int initialHadithId,
    required ValueChanged<ReaderDestination> onSwitchDestination,
    bool openAtSectionStart = false,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HadithPage(
          book: book,
          initialHadithId: initialHadithId,
          onSwitchDestination: onSwitchDestination,
          openAtSectionStart: openAtSectionStart,
        ),
      ),
    );
  }

  @override
  State<HadithPage> createState() => _HadithPageState();
}

typedef _BookData = (
  List<Hadith> hadiths,
  List<HadithChapter> chapters,
  HadithReaderPages pages,
);

class _HadithPageState extends State<HadithPage> {
  late final Future<_BookData> _load;

  @override
  void initState() {
    super.initState();
    _load = _loadBook(context.read<HadithProvider>(), widget.book);
  }

  /// The book's hadith and Kitabs, and every Kitab's Baabs — what laying
  /// the book out with a title page per Baab needs (each list memoized by
  /// the provider).
  static Future<_BookData> _loadBook(
    HadithProvider provider,
    HadithBook book,
  ) async {
    final (hadiths, chapters) = await (
      provider.hadithsForBook(book),
      provider.chaptersFor(book),
    ).wait;
    final baabs = await Future.wait(chapters.map(provider.baabsFor));
    final pages = HadithReaderPages.build(
      hadiths: hadiths,
      chaptersById: {for (final c in chapters) c.id: c},
      baabsByChapter: {
        for (final (i, chapter) in chapters.indexed) chapter.id: baabs[i],
      },
    );
    return (hadiths, chapters, pages);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: FutureBuilder<_BookData>(
        future: _load,
        builder: (context, snapshot) {
          final data = snapshot.data;
          if (data == null) {
            return Scaffold(
              backgroundColor: HadithReaderColors.of(context).surface,
              body: const LoadingView(),
            );
          }
          final (hadiths, chapters, pages) = data;
          final found = hadiths.indexWhere(
            (h) => h.id == widget.initialHadithId,
          );
          final initialIndex = found < 0 ? 0 : found;
          final initialPage = hadiths.isEmpty
              ? 0
              : widget.openAtSectionStart
              ? pages.sectionStartPage(initialIndex)
              : pages.pageOfHadith[initialIndex];
          return _HadithReader(
            book: widget.book,
            hadiths: hadiths,
            chapters: chapters,
            chaptersById: {for (final c in chapters) c.id: c},
            pages: pages,
            initialPage: initialPage,
            onSwitchDestination: widget.onSwitchDestination,
          );
        },
      ),
    );
  }
}

class _HadithReader extends StatefulWidget {
  final HadithBook book;
  final List<Hadith> hadiths;
  final List<HadithChapter> chapters;
  final Map<int, HadithChapter> chaptersById;

  /// The book as the reader pages through it: a title page before each
  /// Baab (or Baab-less Kitab), then its hadith one per page.
  final HadithReaderPages pages;
  final int initialPage;
  final ValueChanged<ReaderDestination> onSwitchDestination;

  const _HadithReader({
    required this.book,
    required this.hadiths,
    required this.chapters,
    required this.chaptersById,
    required this.pages,
    required this.initialPage,
    required this.onSwitchDestination,
  });

  @override
  State<_HadithReader> createState() => _HadithReaderState();
}

class _HadithReaderState extends State<_HadithReader> {
  late final PageController _controller;

  /// The page on screen — a hadith, or a Baab's title page.
  late int _page;

  /// The hadith on screen or, on a title page, the one it leads into.
  late int _index;

  /// Whether the page on screen is a Baab's (or Kitab's) title page, where
  /// the hadith tools, bookmark and listen button stand down.
  bool get _onTitlePage =>
      widget.pages.pages.isNotEmpty &&
      widget.pages.pages[_page] is HadithReaderSectionPage;

  /// Turns to hadith [index]'s own page — no animation.
  void _showHadith(int index) {
    final page = widget.pages.pageOfHadith[index];
    if (page != _page && _controller.hasClients) _controller.jumpToPage(page);
  }

  /// Held from `initState` so `dispose` can still reach the provider after
  /// this subtree is detached, where a `context.read` is no longer allowed.
  late final HadithProvider _provider;
  late final ActivityProvider? _activity;

  late final AppLifecycleListener _lifecycle;

  /// The app-wide hadith player, or null in a test that provided none (the
  /// reader then shows no audio controls). Not owned here: what plays keeps
  /// playing after this reader closes.
  HadithAudioController? _audio;

  /// Whether [HadithAudioPlayerBar] is up — tracked so the reader rebuilds
  /// only when the bar comes or goes, never on every position tick.
  bool _audioBarShown = false;

  /// Whether the explanations' timings were there at the last build — they
  /// can arrive from the server while the reader is open.
  bool _hadExplanations = false;

  /// Whether the reader's lower chrome — the bottom nav and the headphone
  /// button or player — is on screen. It fades after [_chromeIdleDelay] with
  /// no touch; a tap toggles it (Back brings it back) and restarts the
  /// countdown. The top bar and the study tools stay put. Same rule as the
  /// Quran reader's chrome controller.
  bool _chromeVisible = true;

  static const Duration _chromeIdleDelay = Duration(seconds: 5);
  Timer? _chromeAutoHideTimer;

  /// Fingers currently down anywhere on the screen. While any is down the
  /// chrome stays up, so a scroll or long press never loses it mid-gesture.
  int _chromePointersDown = 0;

  void _showChrome() {
    if (!_chromeVisible) setState(() => _chromeVisible = true);
    _restartChromeAutoHide();
  }

  void _restartChromeAutoHide() {
    _cancelChromeAutoHide();
    if (_chromePointersDown > 0) return;
    _chromeAutoHideTimer = Timer(_chromeIdleDelay, () {
      _chromeAutoHideTimer = null;
      if (!mounted || _chromePointersDown > 0 || !_chromeVisible) return;
      setState(() => _chromeVisible = false);
    });
  }

  void _cancelChromeAutoHide() {
    _chromeAutoHideTimer?.cancel();
    _chromeAutoHideTimer = null;
  }

  void _onScreenPointerDown(PointerDownEvent _) {
    _chromePointersDown++;
    // Holds visible chrome up mid-gesture, but never reveals hidden chrome:
    // only a tap does that (see [_toggleChrome]), else the tap that follows
    // this pointer-down would hide it again straight away.
    _cancelChromeAutoHide();
  }

  /// A plain tap on the page: hides the chrome if it is showing, brings it
  /// back (with a fresh idle countdown) if it is hidden — on every tap.
  void _toggleChrome() {
    // As in the Mushaf: a tap on the page while searching ends the search.
    if (_searchActive) return _closeSearch();
    if (_chromeVisible) {
      _cancelChromeAutoHide();
      setState(() => _chromeVisible = false);
    } else {
      _showChrome();
    }
  }

  void _onScreenPointerUp(PointerEvent _) {
    if (_chromePointersDown > 0) _chromePointersDown--;
    if (_chromePointersDown == 0) _restartChromeAutoHide();
  }

  /// The tap in progress on the page, read from raw pointer events: the
  /// text's [SelectionArea] claims taps for itself, so a [GestureDetector]
  /// around it would never hear one. Null once the pointer has moved too far
  /// (a swipe or a drag-select) or lifted.
  ({Offset position, Duration time, int pointer})? _tapDown;

  /// Set when the tap landed on something of its own — a narrator's name —
  /// so it opens that and leaves the chrome as it is.
  bool _tapClaimed = false;

  /// Longer than this is a long press, which selects text.
  static const Duration _tapTimeout = Duration(milliseconds: 400);

  void _onPagePointerDown(PointerDownEvent event) {
    _tapDown = _tapDown == null
        ? (
            position: event.position,
            time: event.timeStamp,
            pointer: event.pointer,
          )
        // A second finger: a pinch or the like, not a tap.
        : null;
  }

  void _onPagePointerMove(PointerMoveEvent event) {
    final down = _tapDown;
    if (down == null || down.pointer != event.pointer) return;
    if ((event.position - down.position).distance > kTouchSlop) {
      _tapDown = null;
    }
  }

  void _onPagePointerUp(PointerUpEvent event) {
    final down = _tapDown;
    _tapDown = null;
    if (down == null || down.pointer != event.pointer) return;
    if (event.timeStamp - down.time > _tapTimeout) return;
    _tapClaimed = false;
    // After this pointer-up has been handled in full — a narrator's name
    // answers it in the same dispatch — so a claimed tap is known by then.
    scheduleMicrotask(() {
      if (!mounted) return;
      if (_tapClaimed) {
        _tapClaimed = false;
        return;
      }
      _toggleChrome();
    });
  }

  /// Fades [child] out and slides it [hiddenOffset] away while the chrome is
  /// hidden, and lets taps through to the page under it.
  Widget _chrome(BuildContext context, Widget child, {Offset? hiddenOffset}) {
    final duration = AppMotion.duration(context, AppMotion.standard);
    return IgnorePointer(
      ignoring: !_chromeVisible,
      child: AnimatedSlide(
        duration: duration,
        curve: Curves.easeOut,
        offset: _chromeVisible
            ? Offset.zero
            : (hiddenOffset ?? const Offset(0, 0.15)),
        child: AnimatedOpacity(
          duration: duration,
          curve: Curves.easeOut,
          opacity: _chromeVisible ? 1 : 0,
          child: child,
        ),
      ),
    );
  }

  /// Searching this book from the top bar, as the Mushaf reader searches: the
  /// pill turns into a field in place, and its results drop down under the
  /// bar, over the page.
  bool _searchActive = false;
  final TextEditingController _searchField = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  static const Duration _searchDelay = Duration(milliseconds: 300);
  Timer? _searchDebounce;

  /// Guards against a slow query for an old string landing after a fast one
  /// for what has since been typed.
  int _searchToken = 0;
  List<Hadith> _searchResults = const [];

  /// Whether [_searchResults] came from a number lookup: one number can recur
  /// across chapters, so those rows name theirs.
  bool _searchByNumber = false;
  bool _isSearching = false;

  void _openSearch() => setState(() => _searchActive = true);

  /// Folds the field back into the pill, discarding what was typed.
  void _closeSearch() {
    if (!_searchActive) return;
    _searchDebounce?.cancel();
    _searchToken++;
    _searchFocus.unfocus();
    _searchField.clear();
    setState(() {
      _searchActive = false;
      _searchResults = const [];
      _isSearching = false;
    });
  }

  void _onSearchChanged(String query) {
    _searchDebounce?.cancel();
    _searchToken++;
    final blank = query.trim().isEmpty;
    setState(() {
      if (blank) _searchResults = const [];
      _isSearching = !blank;
    });
    if (blank) return;
    _searchDebounce = Timer(_searchDelay, () => unawaited(_runSearch(query)));
  }

  Future<void> _runSearch(String query) async {
    final token = ++_searchToken;
    final (:results, :byNumber) = await searchInHadithBook(
      _provider,
      widget.book,
      query,
    );
    if (!mounted || token != _searchToken) return;
    setState(() {
      _searchResults = results;
      _searchByNumber = byNumber;
      _isSearching = false;
    });
  }

  void _selectSearchResult(Hadith hadith) {
    _closeSearch();
    _jumpToHadithId(hadith.id);
  }

  Widget _searchResultsPanel(BuildContext context) => ReaderSearchPanel(
    isSearching: _isSearching,
    isEmpty: _searchResults.isEmpty,
    emptyMessage: context.l10n.commonNoResults,
    child: ListView.separated(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      itemCount: _searchResults.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final hadith = _searchResults[index];
        return HadithListTile(
          hadith: hadith,
          bookName: _searchByNumber
              ? widget.chaptersById[hadith.chapterId]?.displayTitle
              : null,
          onTap: () => _selectSearchResult(hadith),
        );
      },
    ),
  );

  /// The results' height: half the screen at most, as in the Mushaf, and
  /// never down behind the keyboard.
  double _searchPanelMaxHeight(BuildContext context) {
    final screen = MediaQuery.sizeOf(context).height;
    final free =
        screen -
        GlassAppBar.heightOf(context) -
        MediaQuery.viewInsetsOf(context).bottom;
    return free.clamp(0.0, screen * 0.5);
  }

  @override
  void initState() {
    super.initState();
    _restartChromeAutoHide();
    _page = widget.initialPage;
    _index = widget.pages.pages.isEmpty ? 0 : widget.pages.hadithIndexAt(_page);
    _controller = PageController(initialPage: _page);
    _provider = context.read<HadithProvider>();
    _activity = ActivityProvider.maybeOf(context);
    try {
      _audio = Provider.of<HadithAudioController?>(context, listen: false);
    } on ProviderNotFoundException {
      _audio = null;
    }
    _followedTrackId = _audio?.track?.hadith.id;
    _audio?.addListener(_onAudioChanged);
    _audioBarShown = _isAudioBarShown;
    _hadExplanations = _audio?.hasExplanations ?? false;
    // Backgrounding the app is the last moment a write is guaranteed to
    // land — the session's own copy of the position is still debounced.
    _lifecycle = AppLifecycleListener(
      onHide: () => unawaited(_provider.commitLastPosition()),
      onPause: () => unawaited(_provider.commitLastPosition()),
    );
    // Opening a hadith counts as reading it — a reader who opens one and
    // then leaves without swiping has still moved, and coming back should
    // return here rather than to wherever they were before.
    _recordPosition();
  }

  @override
  void dispose() {
    _cancelChromeAutoHide();
    _searchDebounce?.cancel();
    _searchField.dispose();
    _searchFocus.dispose();
    // Written out now rather than left to the debounce: the provider outlives
    // this screen, but nothing after this point would flush the timer if the
    // app is backgrounded on the way out.
    unawaited(_provider.commitLastPosition());
    _activity?.hadithLeft();
    _lifecycle.dispose();
    _controller.dispose();
    _audio?.removeListener(_onAudioChanged);
    super.dispose();
  }

  bool get _isAudioBarShown {
    final audio = _audio;
    return audio != null && HadithAudioPlayerBar.isShownFor(audio);
  }

  /// Whether the hadith on screen has a recording to play — what puts the
  /// floating headphone button up.
  bool get _canListenHere =>
      _audio != null &&
      widget.hadiths.isNotEmpty &&
      !_onTitlePage &&
      HadithAudioController.canPlay(widget.book, widget.hadiths[_index]);

  /// Whether the hadith on screen is explained in a recorded lesson — what
  /// puts the explanation in the headphone button's menu.
  bool get _canExplainHere =>
      widget.hadiths.isNotEmpty &&
      !_onTitlePage &&
      (_audio?.canExplain(widget.book, widget.hadiths[_index]) ?? false);

  /// The headphone button: the hadith itself or its explanation, chosen from
  /// the same menu the Mushaf's headphone opens. With only one of the two
  /// there is nothing to choose, so it just plays.
  void _openListenMenu() {
    final l10n = context.l10n;
    if (!_canListenHere || !_canExplainHere) {
      _listenHere(explanation: !_canListenHere);
      return;
    }
    unawaited(
      showAppMenu(
        context,
        sectionsBuilder: (_) => [
          AppMenuSection(
            entries: [
              AppMenuEntry(
                icon: FlutterRemix.play_circle_line,
                svgGlyph: 'assets/ayah-actions/tilawa',
                label: l10n.hadithTextAudio,
                onSelected: () => _listenHere(explanation: false),
              ),
              AppMenuEntry(
                icon: FlutterRemix.book_open_line,
                svgGlyph: 'assets/ayah-actions/tafsir',
                label: l10n.hadithExplanationSheikh,
                onSelected: () => _listenHere(explanation: true),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Plays the hadith on screen. The whole list goes with it, so playback
  /// carries on from hadith to hadith until Stop.
  void _listenHere({required bool explanation}) {
    unawaited(
      _audio?.play(
        widget.book,
        widget.hadiths[_index],
        playlist: widget.hadiths,
        explanation: explanation,
      ),
    );
  }

  /// Where the headphone button sits: a [AppSpacing.md] gap above the study
  /// tools, as the Mushaf's sits above its bottom nav.
  double _audioDockBottom(BuildContext context) =>
      HadithBottomNav.heightOf(context) +
      HadithToolsLayer.barHeight +
      AppSpacing.md;

  /// The mini player's previous/next: plays the recorded hadith [step]
  /// places from the one playing (or, with none, the one on screen) —
  /// skipping any with no recording — and turns the reader to it.
  void _playNeighbour(int step) {
    final audio = _audio;
    if (audio == null) return;
    // An explanation's neighbours are the player's to know: hadiths explained
    // together count as one. The page follows it.
    if (audio.track?.explanation ?? false) {
      unawaited(step > 0 ? audio.next() : audio.previous());
      return;
    }
    final playingId = audio.track?.hadith.id;
    final playingIndex = playingId == null
        ? -1
        : widget.hadiths.indexWhere((h) => h.id == playingId);
    var target = (playingIndex < 0 ? _index : playingIndex) + step;
    while (target >= 0 &&
        target < widget.hadiths.length &&
        !HadithAudioController.canPlay(widget.book, widget.hadiths[target])) {
      target += step;
    }
    if (target < 0 || target >= widget.hadiths.length) return;
    _showHadith(target);
    unawaited(
      audio.play(widget.book, widget.hadiths[target], playlist: widget.hadiths),
    );
  }

  /// The hadith the player last moved to — so the page follows the player
  /// on to the next hadith of a range or a repeat-free run, but never
  /// snaps back while the reader swipes on through a hadith still playing.
  int? _followedTrackId;

  void _onAudioChanged() {
    final shown = _isAudioBarShown;
    final explanations = _audio?.hasExplanations ?? false;
    if (shown != _audioBarShown || explanations != _hadExplanations) {
      setState(() {
        _audioBarShown = shown;
        _hadExplanations = explanations;
      });
    }
    final trackId = _audio?.track?.hadith.id;
    if (trackId == null || trackId == _followedTrackId) return;
    _followedTrackId = trackId;
    final index = widget.hadiths.indexWhere((h) => h.id == trackId);
    if (index >= 0 && index != _index) _showHadith(index);
  }

  /// The player's range button: the From → To sheet over this reader's
  /// hadiths, opened on the range already set (or the hadith playing), and
  /// what it chooses applied as the Mushaf player applies its own.
  Future<void> _openRange() async {
    final audio = _audio;
    if (audio == null || widget.hadiths.isEmpty) return;
    final range = audio.range;
    final explanation = audio.track?.explanation ?? false;
    final own =
        range != null &&
            range.explanation == explanation &&
            identical(range.hadiths, widget.hadiths)
        ? range
        : null;
    final playingId = audio.track?.hadith.id;
    final playing = widget.hadiths.indexWhere((h) => h.id == playingId);
    final choice = await HadithRangeSheet.show(
      context,
      hadiths: widget.hadiths,
      first: own?.first ?? (playing >= 0 ? playing : _index),
      last: own?.last,
      setRepeat: own?.setRepeat ?? 1,
      eachRepeat: audio.eachRepeat,
      speed: audio.speed,
      onlyRange: own?.onlyRange ?? true,
    );
    if (choice == null || !mounted) return;
    audio.setEachRepeat(choice.eachRepeat);
    unawaited(audio.setSpeed(choice.speed));
    final chosen = choice.range;
    if (chosen == null) {
      audio.clearRange();
      return;
    }
    await audio.playRange(
      HadithAudioRange(
        book: widget.book,
        hadiths: widget.hadiths,
        first: chosen.$1,
        last: chosen.$2,
        setRepeat: choice.setRepeat,
        onlyRange: choice.onlyRange,
        explanation: explanation,
      ),
    );
  }

  /// Marks the hadith now on screen as the last one read — see
  /// `HadithProvider.updateLastPosition`, and `HadithScreen` for where
  /// it is read back.
  void _recordPosition() {
    if (widget.hadiths.isEmpty) return;
    final hadith = widget.hadiths[_index];
    _provider.updateLastPosition(hadith);
    _activity?.hadithShown(hadith.bookId, hadith.hadithKey ?? '${hadith.id}');
    _loadToolSummary();
  }

  /// What each study tool holds for the hadith on screen — the tools bar's
  /// counts and dimmed tools. Kept only while it is that hadith's.
  HadithToolSummary? _toolSummary;
  int? _toolSummaryHadithId;

  void _loadToolSummary() {
    final hadith = widget.hadiths[_index];
    unawaited(
      _provider
          .toolSummary(
            hadith,
            chapter: widget.chaptersById[hadith.chapterId],
            bookSlug: widget.book.slug,
          )
          .then((summary) {
            if (!mounted || widget.hadiths[_index].id != hadith.id) return;
            setState(() {
              _toolSummary = summary;
              _toolSummaryHadithId = hadith.id;
            });
          }),
    );
  }

  void _jumpTo(int index) {
    if (index < 0 || index >= widget.hadiths.length) return;
    final page = widget.pages.pageOfHadith[index];
    if (page == _page) return;
    // Only a neighbour is animated to. A jump across a book (a number, a
    // search hit, a session) can cross thousands of pages: animating that
    // fires `onPageChanged` — and a position write — for every hadith on
    // the way, and a touch mid-flight stops the page on whichever hadith it
    // was passing, i.e. the wrong one.
    if ((page - _page).abs() > 1) {
      _controller.jumpToPage(page);
      return;
    }
    _controller.animateToPage(
      page,
      duration: AppMotion.duration(context, AppMotion.slow),
      curve: AppMotion.enter,
    );
  }

  void _jumpToHadithId(int id) {
    final index = widget.hadiths.indexWhere((h) => h.id == id);
    _jumpTo(index);
  }

  void _onNavSelected(HadithDestination destination) {
    _closeSearch();
    switch (destination) {
      case HadithDestination.home:
        // The Hadith tab's own home — the Nine Books — however many screens
        // (chapters, a hadith list, a search) are stacked between; see
        // [HadithScreen.routeName]. Not out to the Mushaf: leaving the
        // feature entirely is what the app-wide nav is for.
        final navigator = Navigator.of(context);
        if (HadithScreen.isOnStack) {
          navigator.popUntil(ModalRoute.withName(HadithScreen.routeName));
          return;
        }
        // Entered from outside the feature (the daily reminder card): there
        // are no Nine Books below to pop back to — popping until them would
        // empty the stack. Back to this reader (from Search or Saved, which
        // carry this bar), then the Nine Books in its place.
        final route = ModalRoute.of(context);
        navigator.popUntil((r) => r == route);
        unawaited(
          HadithScreen.showInPlaceOf(
            context,
            onSwitchDestination: widget.onSwitchDestination,
          ),
        );
      case HadithDestination.books:
        unawaited(_tableOfContents());
      case HadithDestination.search:
        unawaited(
          HadithSearchScreen.show(
            context,
            onSwitchDestination: widget.onSwitchDestination,
            bottomNav: _carriedNav(HadithDestination.search),
          ),
        );
      case HadithDestination.bookmarks:
        unawaited(
          HadithBookmarksScreen.show(
            context,
            onSwitchDestination: widget.onSwitchDestination,
            bottomNav: _carriedNav(HadithDestination.bookmarks),
          ),
        );
      case HadithDestination.more:
        unawaited(_openMenu());
    }
  }

  /// The reader's own bar, carried onto a screen it pushes from that bar
  /// (Books, Search) with [current] lit — so tapping a destination
  /// leaves the bar where it is rather than swapping it for the app nav.
  /// Tapping [current] again does nothing; any other destination comes back
  /// to this reader first and opens from here, so one pushed screen replaces
  /// another rather than stacking up.
  ///
  /// Books is the reading section — it is what stays lit on the reader — so
  /// from Search or Saved it just comes back to the reader, on the hadith
  /// that was being read; the chapter list is one more tap on Books there.
  Widget _carriedNav(HadithDestination current) => HadithBottomNav(
    selected: current,
    onSelected: (destination) {
      if (destination == current) return;
      if (destination != HadithDestination.home) {
        final route = ModalRoute.of(context);
        Navigator.of(context).popUntil((r) => r == route);
      }
      if (destination == HadithDestination.books) return;
      _onNavSelected(destination);
    },
  );

  Future<void> _openMenu() {
    final hadith = widget.hadiths[_index];
    return showHadithBottomSheet(
      context,
      onSearchInBook: _searchInBook,
      onTableOfContents: _tableOfContents,
      onGoToHadithNumber: _goToHadithNumber,
      onCopyTakhrij: () => _copyTakhrij(hadith),
      onShare: () => unawaited(_share(hadith)),
    );
  }

  Future<void> _searchInBook({String? initialQuery}) =>
      showHadithBookSearchSheet(
        context,
        book: widget.book,
        initialQuery: initialQuery,
        chaptersById: widget.chaptersById,
        onSelected: (hadith) => _jumpToHadithId(hadith.id),
      );

  /// Opens the Fahras (chapter index) — from the "Books" nav slot, the ⋮
  /// menu's "فهرس الكتاب", or the reading page's own chapter heading.
  ///
  /// Picking a chapter here opens it as a first tap on the book from the
  /// Nine Books does — its Baab list, or the reader at its first hadith (see
  /// `HadithBaabListScreen.openChapter`).
  Future<void> _tableOfContents() => HadithTocScreen.show(
    context,
    book: widget.book,
    chapters: widget.chapters,
    onSwitchDestination: widget.onSwitchDestination,
    currentChapterId: widget.hadiths[_index].chapterId,
    bottomNav: _carriedNav(HadithDestination.books),
    onSelected: (chapter) {
      Navigator.of(context).pop();
      _openChapter(chapter);
    },
  );

  /// Opens [chapter] — what picking a كتاب from the Fahras does: its Baab
  /// list, or the reader at its first hadith when sunnah.com gives it no
  /// Baabs.
  void _openChapter(HadithChapter chapter) {
    unawaited(
      HadithBaabListScreen.openChapter(
        context,
        book: widget.book,
        chapter: chapter,
        onSwitchDestination: widget.onSwitchDestination,
      ),
    );
  }

  /// Every hadith number this book carries — what the go-to dialog accepts.
  late final Set<int> _hadithNumbers = {
    for (final hadith in widget.hadiths) ...hadith.hadithNumbers,
  };

  /// Opens the hadith whose *displayed* number the reader types — see
  /// `resolveHadithNumber` for how a number repeated within the book is
  /// settled. One that recurs across chapters, none of them this one, opens
  /// the in-book search already listing every match, so the reader picks
  /// the hadith rather than the app guessing.
  Future<void> _goToHadithNumber() async {
    if (widget.hadiths.isEmpty) return;
    final number = await GoToHadithNumberDialog.show(
      context,
      numbers: _hadithNumbers,
    );
    if (!mounted || number == null) return;

    final target = resolveHadithNumber(
      widget.hadiths,
      number,
      currentChapterId: widget.hadiths[_index].chapterId,
    );
    if (target.index case final index?) return _jumpTo(index);
    if (target.isAmbiguous) {
      unawaited(_searchInBook(initialQuery: '$number'));
    }
  }

  /// Opens [hadith] — a narration tapped in the تخريج sheet — by its row
  /// id, never its number (lettered variants share one): a jump to its page
  /// within this book, otherwise a reader on its own book.
  Future<void> _openHadith(Hadith hadith) async {
    // By its stable key, re-resolved against the database — never by row id
    // alone, never by number (lettered variants share one).
    final key = hadith.hadithKey;
    if (key == null) return _showUnavailable();
    final resolved = await _provider.hadithByKey(key);
    if (!mounted) return;
    if (resolved == null) return _showUnavailable();
    if (resolved.bookId != widget.book.id) {
      return _openInOtherBook(bookId: resolved.bookId, hadithId: resolved.id);
    }
    final index = widget.hadiths.indexWhere((h) => h.hadithKey == key);
    if (index < 0) return _showUnavailable();
    _jumpTo(index);
  }

  /// Replaces this reader with one on [bookId], opened at [hadithId] —
  /// once the database confirms that row exists *and* belongs to that
  /// book, so a stale or mismatched id says so rather than opening the
  /// wrong hadith.
  Future<void> _openInOtherBook({
    required int bookId,
    required int hadithId,
  }) async {
    final book = _provider.books.where((b) => b.id == bookId).firstOrNull;
    final hadith = book == null ? null : await _provider.getHadith(hadithId);
    if (!mounted) return;
    if (book == null || hadith == null || hadith.bookId != book.id) {
      return _showUnavailable();
    }
    unawaited(
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => HadithPage(
            book: book,
            initialHadithId: hadith.id,
            onSwitchDestination: widget.onSwitchDestination,
          ),
        ),
      ),
    );
  }

  void _showUnavailable() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.l10n.hadithNoLongerAvailable,
          textDirection: context.interfaceDirection,
        ),
      ),
    );
  }

  Future<void> _copyTakhrij(Hadith hadith) async {
    final takhrij = HadithTakhrij.of(
      hadith,
      widget.book,
      widget.chaptersById[hadith.chapterId],
    );
    await Clipboard.setData(ClipboardData(text: takhrij.formatted));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.l10n.commonCopied,
          textDirection: context.interfaceDirection,
        ),
      ),
    );
  }

  Future<void> _share(Hadith hadith) async {
    final translation = translationOf(hadith, widget.book.slug);
    final text = [
      hadith.arabicText,
      ?translation,
      hadith.citation,
    ].join('\n\n');
    await SharePlus.instance.share(ShareParams(text: text));
  }

  /// A name tapped in the hadith text: the profile of the one narrator in
  /// this hadith's own chain whose written name it is — matched exactly
  /// first, then as the only chain name the tapped run contains. Anything
  /// less certain opens the "nothing on file" sheet, never a guess.
  Future<void> _openNarratorInfo(String name) async {
    final chain = await _provider.chainFor(widget.hadiths[_index]);
    if (!mounted) return;
    final tapped = ArabicText.normalize(name);
    Set<int> ids(bool Function(String written) matches) => {
      for (final link in chain)
        if (link.nameAsWritten case final written?
            when matches(ArabicText.normalize(written)))
          link.narratorId,
    };
    var found = ids((written) => written == tapped);
    if (found.length != 1) {
      found = ids((written) => written.isNotEmpty && tapped.contains(written));
    }
    if (found.length == 1) {
      return showNarratorProfileSheet(
        context,
        narratorId: found.single,
        fallbackName: name,
      );
    }
    return showNarratorInfoSheet(context, name);
  }

  void _openNarratorProfile(int narratorId) => unawaited(
    showNarratorProfileSheet(context, narratorId: narratorId, fallbackName: ''),
  );

  @override
  Widget build(BuildContext context) {
    final showTranslation = context.watch<HadithProvider>().showTranslation;

    // While its own audio bar is up, the app-wide now-playing bar stays out.
    return OwnNowPlayingPlayer(
      shown: _audioBarShown,
      // Back ends a search first; then, while the chrome is hidden, it brings
      // that back rather than leaving the reader.
      child: PopScope(
        canPop: _chromeVisible && !_searchActive,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          _searchActive ? _closeSearch() : _showChrome();
        },
        // Screen-wide and translucent: observes every touch (page, bars,
        // buttons) without stealing scrolls, taps or text selection.
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: _onScreenPointerDown,
          onPointerUp: _onScreenPointerUp,
          onPointerCancel: _onScreenPointerUp,
          child: Scaffold(
            extendBodyBehindAppBar: true,
            // The search's keyboard covers the page's foot rather than
            // pushing the tools and the nav up into the results.
            resizeToAvoidBottomInset: !_searchActive,
            appBar: GlassAppBar(
              // No title — the book name already leads the card itself. Laid
              // out like the Mushaf's bar: the search pill takes the room
              // between the actions, and the whole row once tapped.
              child: _searchActive
                  ? ReaderSearchRow(
                      hint: context.l10n.hadithSearchInThisBook,
                      controller: _searchField,
                      focusNode: _searchFocus,
                      onChanged: _onSearchChanged,
                      onSubmitted: _onSearchChanged,
                      onClose: _closeSearch,
                    )
                  : Row(
                      children: [
                        ReaderBarButton(
                          icon: showTranslation
                              ? FlutterRemix.global_fill
                              : FlutterRemix.global_line,
                          label: showTranslation
                              ? context.l10n.commonHideTranslation
                              : context.l10n.commonShowTranslation,
                          onPressed: () => context
                              .read<HadithProvider>()
                              .toggleShowTranslation(),
                        ),
                        if (HadithBookmarkProvider.maybeOf(context)
                            case final bookmarks?
                            when widget.hadiths.isNotEmpty && !_onTitlePage)
                          _BookmarkButton(
                            bookmarks: bookmarks,
                            hadith: widget.hadiths[_index],
                          ),
                        Expanded(
                          child: ReaderSearchPill(
                            label: context.l10n.hadithSearchInThisBook,
                            onTap: _openSearch,
                          ),
                        ),
                        const AppBarThemeToggle(),
                      ],
                    ),
            ),
            body: SheetBody(
              behindAppBar: true,
              color: HadithReaderColors.of(context).surface,
              // Clear of the system bars and display cut-outs at the sides —
              // in landscape the navigation buttons sit on one edge, and the
              // page's text and bars would run under them.
              child: SafeArea(
                top: false,
                bottom: false,
                child: Stack(
                  children: [
                    Listener(
                      key: const Key('hadith-reader-tap-area'),
                      behavior: HitTestBehavior.translucent,
                      onPointerDown: _onPagePointerDown,
                      onPointerMove: _onPagePointerMove,
                      onPointerUp: _onPagePointerUp,
                      onPointerCancel: (_) => _tapDown = null,
                      child: PageView.builder(
                        key: const Key('hadith-reader-page-view'),
                        controller: _controller,
                        itemCount: widget.pages.pages.length,
                        onPageChanged: (page) {
                          final index = widget.pages.hadithIndexAt(page);
                          final moved = index != _index;
                          setState(() {
                            _page = page;
                            _index = index;
                          });
                          if (moved) _recordPosition();
                        },
                        itemBuilder: (context, page) {
                          final entry = widget.pages.pages[page];
                          if (entry is HadithReaderSectionPage) {
                            return _SectionTitlePage(
                              key: ValueKey(('section', page)),
                              book: widget.book,
                              section: entry,
                              bottomInset: _audioBarShown
                                  ? HadithAudioPlayerBar.height + AppSpacing.sm
                                  : 0,
                            );
                          }
                          final hadith =
                              widget.hadiths[widget.pages.hadithIndexAt(page)];
                          return _HadithCard(
                            // One card per hadith row: moving to another hadith
                            // builds a fresh card, never re-labels this one.
                            key: ValueKey(hadith.id),
                            book: widget.book,
                            hadith: hadith,
                            chapter: widget.chaptersById[hadith.chapterId],
                            showTranslation: showTranslation,
                            audioBarInset: _audioBarShown
                                ? HadithAudioPlayerBar.height + AppSpacing.sm
                                : (_canListenHere || _canExplainHere
                                      ? 48 + AppSpacing.md
                                      : 0),
                            onNarratorTap: (name) {
                              _tapClaimed = true;
                              unawaited(_openNarratorInfo(name));
                            },
                            onNarratorSelected: (narratorId, name) {
                              _tapClaimed = true;
                              unawaited(
                                showNarratorProfileSheet(
                                  context,
                                  narratorId: narratorId,
                                  fallbackName: name,
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                    // The hadith's recording, laid out as the Mushaf reader lays
                    // out recitation: the floating headphone button at the
                    // bottom-left corner, just above the study tools, and in
                    // its place the mini player while a hadith is loading,
                    // playing or paused — Stop puts the button back. Under the
                    // tools layer, so an open tool sheet covers both like the
                    // page.
                    if (_audio case final audio? when _audioBarShown)
                      // Draggable up off the hadith it rests on; never over
                      // the top bar or down onto the tools and nav.
                      Positioned.fill(
                        left: ReaderChromeSizes.capsuleMargin,
                        right: ReaderChromeSizes.capsuleMargin,
                        child: DraggablePlayer(
                          positionKey: 'hadith',
                          // The same gap above the tools as the Mushaf's
                          // player keeps above its nav.
                          restBottom:
                              HadithBottomNav.heightOf(context) +
                              HadithToolsLayer.barHeight +
                              ReaderChromeSizes.playerNavGap,
                          minTop: GlassAppBar.heightOf(context),
                          child: _chrome(
                            context,
                            HadithAudioPlayerBar(
                              controller: audio,
                              onPrevious: () => _playNeighbour(-1),
                              onNext: () => _playNeighbour(1),
                              onRange: () => unawaited(_openRange()),
                            ),
                          ),
                        ),
                      )
                    else if (_canListenHere || _canExplainHere)
                      // Always on the left, whatever the interface language.
                      Positioned(
                        left: AppSpacing.sm,
                        bottom: _audioDockBottom(context),
                        child: Directionality(
                          textDirection: context.interfaceDirection,
                          child: ImmersiveQuickActions(
                            visible: _chromeVisible,
                            audioButtonKey: const Key('hadith-audio-button'),
                            audioTooltip: context.l10n.hadithAudioListen,
                            onAudioTap: _openListenMenu,
                            onAutoScrollTap: null,
                          ),
                        ),
                      ),
                    // The Hadith reader's own bar, not the app-wide one: while a
                    // hadith is being read, the destinations that matter are this
                    // feature's (books, search, my files) rather than
                    // Quran/Fiqh/Tools. It reads in the interface language's
                    // direction (RTL only in Arabic), not this page's RTL body.
                    // A Stack+Align overlay, not
                    // `Scaffold.bottomNavigationBar` — a floating capsule that the
                    // page passes behind, not a solid bar reserving its own space.
                    // The study tools (تخريج … ملاحظات), pinned just above the
                    // bottom nav; their sheets open over the page but never over
                    // either bar.
                    // Stays when a tap hides the rest: with the bottom nav
                    // away, the tools settle onto the screen's foot. Absent on a
                    // Baab's title page — there is no hadith there to study.
                    if (!_onTitlePage)
                      Positioned.fill(
                        // Its sheets open below the top bar, never behind it.
                        top: GlassAppBar.heightOf(context),
                        child: HadithToolsLayer(
                          bottomInset: _chromeVisible
                              ? HadithBottomNav.heightOf(context)
                              : MediaQuery.paddingOf(context).bottom,
                          target: HadithToolTarget(
                            book: widget.book,
                            hadith: widget.hadiths[_index],
                            chapter: widget
                                .chaptersById[widget.hadiths[_index].chapterId],
                          ),
                          // All five, always: a tool with no data for this hadith
                          // opens on a sheet that says so.
                          visibleTools: HadithTool.values.toSet(),
                          onOpenHadith: (hadith) =>
                              unawaited(_openHadith(hadith)),
                          onNarratorTap: (name) =>
                              unawaited(_openNarratorInfo(name)),
                          onNarratorSelected: _openNarratorProfile,
                          summary:
                              _toolSummaryHadithId == widget.hadiths[_index].id
                              ? _toolSummary
                              : null,
                        ),
                      ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: _chrome(
                        context,
                        hiddenOffset: const Offset(0, 1),
                        HadithBottomNav(
                          selected: HadithDestination.books,
                          onSelected: _onNavSelected,
                        ),
                      ),
                    ),
                    if (_searchActive && _searchField.text.trim().isNotEmpty)
                      Positioned(
                        left: ReaderChromeSizes.capsuleMargin,
                        right: ReaderChromeSizes.capsuleMargin,
                        top:
                            GlassAppBar.heightOf(context) -
                            ReaderChromeSizes.capsuleGap,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: _searchPanelMaxHeight(context),
                          ),
                          child: _searchResultsPanel(context),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A Baab's own page, read before its first hadith as a printed book sets
/// it: the Kitab's title where a new Kitab begins (else a quiet reminder of
/// it), the Baab's heading, and its tarjama in full. A Kitab with no Baabs
/// gets the same page with just its title.
class _SectionTitlePage extends StatelessWidget {
  /// [full] — a heading's full wording — as (whole title, the lines after
  /// it); [title] alone when there is no full wording.
  static (String, String?) _fullHeading(String? full, String title) {
    final lines = [
      for (final line in (full ?? '').split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ];
    if (lines.isEmpty) return (title, null);
    final rest = lines.skip(1).join('\n');
    return (
      lines.first.replaceFirst(RegExp(r'[\s.]+$'), ''),
      rest.isEmpty ? null : rest,
    );
  }

  final HadithBook book;
  final HadithReaderSectionPage section;

  /// Extra room at the foot of the page while the audio bar is up.
  final double bottomInset;

  const _SectionTitlePage({
    super.key,
    required this.book,
    required this.section,
    this.bottomInset = 0,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final baab = section.baabs.firstOrNull;
    // The heading in full: a title shortened for lists ("…") is read from
    // the full wording kept beside it, whose first line is the whole title
    // and whose further lines are the tarjama.
    final (heading, lead) = baab == null
        ? _fullHeading(
            section.chapter.introAr,
            hadithChapterHeading(section.chapter),
          )
        : baab.isUntitled
        ? (
            hadithBaabHeading(baab),
            (baab.introAr?.trim().isEmpty ?? true)
                ? null
                : baab.introAr!.trim(),
          )
        : _fullHeading(baab.introAr, hadithBaabHeading(baab));
    final intros = [
      ?lead,
      for (final b in section.baabs.skip(1))
        if (b.introAr?.trim() case final intro? when intro.isNotEmpty) intro,
    ];
    final padding = EdgeInsets.fromLTRB(
      AppSpacing.xl,
      AppSpacing.xl + GlassAppBar.heightOf(context),
      AppSpacing.xl,
      AppSpacing.xl + HadithBottomNav.heightOf(context) + bottomInset,
    );

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: padding,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (constraints.maxHeight - padding.vertical).clamp(
              0,
              double.infinity,
            ),
          ),
          child: Column(
            key: const Key('hadith-section-title-page'),
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                book.nameAr,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceMuted,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              // A Kitab's page carries its title alone; a Baab's page its
              // heading alone — the two never share a page.
              if (baab == null)
                Text(
                  heading,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                )
              else
                Text(
                  heading,
                  textAlign: TextAlign.center,
                  style: ReadingType.arabicTitle.copyWith(
                    color: colors.onSurface,
                  ),
                ),
              const SizedBox(height: AppSpacing.lg),
              Center(
                child: Container(
                  width: 56,
                  height: 2,
                  decoration: BoxDecoration(
                    color: colors.accent,
                    borderRadius: AppRadius.large,
                  ),
                ),
              ),
              for (final intro in intros) ...[
                const SizedBox(height: AppSpacing.lg),
                SelectionArea(
                  child: Text(
                    intro,
                    textAlign: TextAlign.justify,
                    style: ReadingType.arabic.copyWith(color: colors.onSurface),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Bookmarks the hadith on screen, or removes its bookmark — filled while it
/// is bookmarked, like the Mushaf reader's own bookmark button.
class _BookmarkButton extends StatelessWidget {
  final HadithBookmarkProvider bookmarks;
  final Hadith hadith;

  const _BookmarkButton({required this.bookmarks, required this.hadith});

  Future<void> _toggle(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final wasBookmarked = bookmarks.isBookmarked(hadith.id);
    try {
      await bookmarks.toggle(hadith);
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            wasBookmarked ? l10n.bookmarkRemoveFailed : l10n.bookmarkSaveFailed,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final saved = bookmarks.isBookmarked(hadith.id);
    return ReaderBarButton(
      icon: saved ? FlutterRemix.bookmark_fill : FlutterRemix.bookmark_line,
      label: saved
          ? context.l10n.bookmarkRemove
          : context.l10n.readerAddBookmark,
      onPressed: () => unawaited(_toggle(context)),
    );
  }
}

class _HadithCard extends StatelessWidget {
  final HadithBook book;
  final Hadith hadith;
  final HadithChapter? chapter;
  final bool showTranslation;

  /// Extra room at the foot of the page while the audio bar is up.
  final double audioBarInset;

  /// A name tapped in text with no markup — matched against the chain.
  final ValueChanged<String> onNarratorTap;

  /// A narrator the text itself marks, by id.
  final void Function(int narratorId, String name) onNarratorSelected;

  const _HadithCard({
    super.key,
    required this.book,
    required this.hadith,
    required this.chapter,
    required this.showTranslation,
    this.audioBarInset = 0,
    required this.onNarratorTap,
    required this.onNarratorSelected,
  });

  @override
  Widget build(BuildContext context) {
    // The edition's own structure — isnad, matn, the compiler's remark —
    // once its markup loads; the plain text until then.
    return FutureBuilder<HadithMarkup?>(
      future: context.read<HadithProvider>().markupFor(hadith),
      builder: (context, snapshot) => _content(context, snapshot.data),
    );
  }

  Widget _content(BuildContext context, HadithMarkup? markup) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final translation = translationOf(hadith, book.slug);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xl + GlassAppBar.heightOf(context),
        AppSpacing.xl,
        // Clear of both fixed bars, so the last line scrolls out from
        // under them.
        AppSpacing.xl +
            HadithToolsLayer.barHeight +
            HadithBottomNav.heightOf(context) +
            audioBarInset,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _HadithLocation(book: book, chapter: chapter, hadith: hadith),
          const SizedBox(height: AppSpacing.xl),
          if (markup != null)
            HadithStructuredText(
              markup: markup,
              bookSlug: book.slug,
              onNarratorTap: onNarratorSelected,
            )
          else
            SelectionArea(
              child: NarratorSpan(
                segments: buildHadithSegments(hadith),
                onNarratorTap: onNarratorTap,
                style: ReadingType.arabicStrong,
              ),
            ),
          if (showTranslation && translation != null) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              translation,
              textDirection: TextDirection.ltr,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colors.onSurface,
                height: 1.6,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Where this hadith sits, top of the page: the Book, one compact line of
/// facts (number, kind of report, volume and page, al-Albani's grading),
/// then the Kitab and Baab titles as the edition prints them. The Baab line
/// is absent where the Kitab has no Baabs — never invented.
class _HadithLocation extends StatelessWidget {
  final HadithBook book;
  final HadithChapter? chapter;
  final Hadith hadith;

  const _HadithLocation({
    required this.book,
    required this.chapter,
    required this.hadith,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final chapter = this.chapter;

    final facts = _facts(hadith);

    // One card: the book, one line of facts, then the Kitab and Baab
    // titles in full, however many lines they take.
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.chipFill,
        borderRadius: AppRadius.large,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Book
          Text(
            book.nameAr,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            style: theme.textTheme.titleLarge?.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          // 2. "مرفوع | مجلد : 1 | صفحة : 6 | حديث : 1" — each piece only
          // where the data gives it, the number last and in bold.
          if (facts.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text.rich(
              TextSpan(
                children: [
                  for (final (i, (label, value)) in facts.indexed) ...[
                    if (i > 0) const TextSpan(text: ' | '),
                    TextSpan(
                      text: label == null ? value : '$label : $value',
                      style: label == 'حديث'
                          ? const TextStyle(fontWeight: FontWeight.w700)
                          : null,
                    ),
                  ],
                ],
              ),
              key: const Key('hadith-facts'),
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurface,
              ),
            ),
          ],
          if (chapter != null) ...[
            // 3. Chapter (Kitab)
            const SizedBox(height: AppSpacing.xs),
            _ChapterHeading(chapter: chapter),
            // 4. Baab
            if (hadith.baabId case final baabId?)
              _BaabHeading(chapter: chapter, baabId: baabId),
          ],
        ],
      ),
    );
  }

  /// (label, value) pieces of the facts line, in reading order: the kind
  /// of report, the printed edition's volume and page, the hadith number.
  /// The grading lives in the حكم tool.
  static List<(String?, String)> _facts(Hadith hadith) {
    final page = hadith.volumePage?.split('/');
    return [
      if (hadith.hadithType case final type?) (null, type),
      if (page != null && page.length == 2) ...[
        ('مجلد', page[0]),
        ('صفحة', page[1]),
      ],
      // Every number the entry stores — "3993، 3994" for joined hadiths.
      if (hadith.numberLabel() case final n?) ('حديث', n),
    ];
  }
}

/// "باب N: …" — the Baab [baabId] names within [chapter], read from that
/// chapter's own Baabs (memoized by `HadithProvider.baabsFor`). Renders
/// nothing until they load, or if the id isn't among them.
class _BaabHeading extends StatelessWidget {
  final HadithChapter chapter;
  final int baabId;

  const _BaabHeading({required this.chapter, required this.baabId});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    return FutureBuilder<List<HadithBaab>>(
      future: context.read<HadithProvider>().baabsFor(chapter),
      builder: (context, snapshot) {
        final baab = snapshot.data?.where((b) => b.id == baabId).firstOrNull;
        if (baab == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Text(
            baab.displayTitle,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onChipFill,
            ),
          ),
        );
      },
    );
  }
}

/// The Kitab title — plain text, not a link: the chapter list (فهرس
/// الكتاب) is reached from the reader's own bottom bar.
class _ChapterHeading extends StatelessWidget {
  final HadithChapter chapter;

  const _ChapterHeading({required this.chapter});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    return Text(
      chapter.displayTitle,
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.right,
      style: theme.textTheme.titleSmall?.copyWith(
        color: colors.onChipFill,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
