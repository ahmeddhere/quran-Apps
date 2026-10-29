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
import '../../../core/utils/keep_screen_awake.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../audio/presentation/widgets/now_playing_top_bar.dart';
import '../../quran/presentation/widgets/immersive_quick_actions.dart';
import '../../quran/presentation/widgets/reader_bottom_nav.dart';
import '../data/hadith_audio_controller.dart';
import '../domain/hadith.dart';
import '../domain/hadith_baab.dart';
import '../domain/hadith_book.dart';
import '../domain/hadith_chapter.dart';
import '../domain/hadith_metadata.dart';
import '../domain/hadith_scholarly.dart';
import 'hadith_baab_list_screen.dart';
import 'hadith_number_lookup.dart';
import 'hadith_provider.dart';
import 'hadith_reader_colors.dart';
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
import 'widgets/hadith_range_sheet.dart';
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

  const HadithPage({
    super.key,
    required this.book,
    required this.initialHadithId,
    required this.onSwitchDestination,
  });

  static Future<void> show(
    BuildContext context, {
    required HadithBook book,
    required int initialHadithId,
    required ValueChanged<ReaderDestination> onSwitchDestination,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HadithPage(
          book: book,
          initialHadithId: initialHadithId,
          onSwitchDestination: onSwitchDestination,
        ),
      ),
    );
  }

  @override
  State<HadithPage> createState() => _HadithPageState();
}

class _HadithPageState extends State<HadithPage> {
  late final Future<(List<Hadith>, List<HadithChapter>)> _load;

  @override
  void initState() {
    super.initState();
    final provider = context.read<HadithProvider>();
    _load = (
      provider.hadithsForBook(widget.book),
      provider.chaptersFor(widget.book),
    ).wait;
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: FutureBuilder<(List<Hadith>, List<HadithChapter>)>(
        future: _load,
        builder: (context, snapshot) {
          final data = snapshot.data;
          if (data == null) {
            return Scaffold(
              backgroundColor: HadithReaderColors.of(context).surface,
              body: const LoadingView(),
            );
          }
          final (hadiths, chapters) = data;
          final initialIndex = hadiths.indexWhere(
            (h) => h.id == widget.initialHadithId,
          );
          return _HadithReader(
            book: widget.book,
            hadiths: hadiths,
            chapters: chapters,
            chaptersById: {for (final c in chapters) c.id: c},
            initialIndex: initialIndex < 0 ? 0 : initialIndex,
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
  final int initialIndex;
  final ValueChanged<ReaderDestination> onSwitchDestination;

  const _HadithReader({
    required this.book,
    required this.hadiths,
    required this.chapters,
    required this.chaptersById,
    required this.initialIndex,
    required this.onSwitchDestination,
  });

  @override
  State<_HadithReader> createState() => _HadithReaderState();
}

class _HadithReaderState extends State<_HadithReader> {
  late final PageController _controller;
  late int _index;

  /// Held from `initState` so `dispose` can still reach the provider after
  /// this subtree is detached, where a `context.read` is no longer allowed.
  late final HadithProvider _provider;

  late final AppLifecycleListener _lifecycle;

  /// The app-wide hadith player, or null in a test that provided none (the
  /// reader then shows no audio controls). Not owned here: what plays keeps
  /// playing after this reader closes.
  HadithAudioController? _audio;

  /// Whether [HadithAudioPlayerBar] is up — tracked so the reader rebuilds
  /// only when the bar comes or goes, never on every position tick.
  bool _audioBarShown = false;

  /// Whether the reader's lower chrome — the bottom nav and the headphone
  /// button or player — is on screen. A tap on the page hides it for an
  /// unobstructed read, and the next tap (or Back) brings it back; the top
  /// bar and the study tools stay put.
  bool _chromeVisible = true;

  void _toggleChrome() => setState(() => _chromeVisible = !_chromeVisible);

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

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _controller = PageController(initialPage: _index);
    _provider = context.read<HadithProvider>();
    try {
      _audio = Provider.of<HadithAudioController?>(context, listen: false);
    } on ProviderNotFoundException {
      _audio = null;
    }
    _followedTrackId = _audio?.track?.hadith.id;
    _audio?.addListener(_onAudioChanged);
    _audioBarShown = _isAudioBarShown;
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
    // Written out now rather than left to the debounce: the provider outlives
    // this screen, but nothing after this point would flush the timer if the
    // app is backgrounded on the way out.
    unawaited(_provider.commitLastPosition());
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
      HadithAudioController.canPlay(widget.book, widget.hadiths[_index]);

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
    if (target != _index && _controller.hasClients) {
      _controller.jumpToPage(target);
    }
    unawaited(
      audio.play(
        widget.book,
        widget.hadiths[target],
        upcoming: widget.hadiths.skip(target + 1),
      ),
    );
  }

  /// The hadith the player last moved to — so the page follows the player
  /// on to the next hadith of a range or a repeat-free run, but never
  /// snaps back while the reader swipes on through a hadith still playing.
  int? _followedTrackId;

  void _onAudioChanged() {
    final shown = _isAudioBarShown;
    if (shown != _audioBarShown) setState(() => _audioBarShown = shown);
    final trackId = _audio?.track?.hadith.id;
    if (trackId == null || trackId == _followedTrackId) return;
    _followedTrackId = trackId;
    final index = widget.hadiths.indexWhere((h) => h.id == trackId);
    if (index >= 0 && index != _index && _controller.hasClients) {
      _controller.jumpToPage(index);
    }
  }

  /// The player's range button: the From → To sheet over this reader's
  /// hadiths, opened on the range already set (or the hadith playing), and
  /// what it chooses applied as the Mushaf player applies its own.
  Future<void> _openRange() async {
    final audio = _audio;
    if (audio == null || widget.hadiths.isEmpty) return;
    final range = audio.range;
    final own = range != null && identical(range.hadiths, widget.hadiths)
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
      ),
    );
  }

  /// Marks the hadith now on screen as the last one read — see
  /// `HadithProvider.updateLastPosition`, and `HadithScreen` for where
  /// it is read back.
  void _recordPosition() {
    if (widget.hadiths.isEmpty) return;
    _provider.updateLastPosition(widget.hadiths[_index]);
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
    if (index < 0 || index >= widget.hadiths.length || index == _index) {
      return;
    }
    // Only a neighbour is animated to. A jump across a book (a number, a
    // search hit, a session) can cross thousands of pages: animating that
    // fires `onPageChanged` — and a position write — for every hadith on
    // the way, and a touch mid-flight stops the page on whichever hadith it
    // was passing, i.e. the wrong one.
    if ((index - _index).abs() > 1) {
      _controller.jumpToPage(index);
      return;
    }
    _controller.animateToPage(
      index,
      duration: AppMotion.duration(context, AppMotion.slow),
      curve: AppMotion.enter,
    );
  }

  void _jumpToHadithId(int id) {
    final index = widget.hadiths.indexWhere((h) => h.id == id);
    _jumpTo(index);
  }

  void _onNavSelected(HadithDestination destination) {
    switch (destination) {
      case HadithDestination.home:
        // The Hadith tab's own home — the Nine Books — however many screens
        // (chapters, a hadith list, a search) are stacked between; see
        // [HadithScreen.routeName]. Not out to the Mushaf: leaving the
        // feature entirely is what the app-wide nav is for.
        Navigator.of(
          context,
        ).popUntil(ModalRoute.withName(HadithScreen.routeName));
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
  Widget _carriedNav(HadithDestination current) => HadithBottomNav(
    selected: current,
    onSelected: (destination) {
      if (destination == current) return;
      if (destination != HadithDestination.home) {
        final route = ModalRoute.of(context);
        Navigator.of(context).popUntil((r) => r == route);
      }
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
      onCreateFolder: _createFolder,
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
    for (final hadith in widget.hadiths) ?hadith.hadithNumber,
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
    final full = await _provider.hadithText(hadith);
    final arabicAfter = splitCompilerRemark(
      full.arabicAfter,
      widget.book.slug,
    ).narration;
    final translation =
        translationOf(hadith, widget.book.slug) ?? _nonEmpty(full.englishFull);
    final text = [
      arabicAfter == null
          ? hadith.arabicText
          : '${hadith.arabicText} $arabicAfter',
      ?translation,
      hadith.reference,
    ].join('\n\n');
    await SharePlus.instance.share(ShareParams(text: text));
  }

  void _createFolder() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.l10n.commonFeatureNotAvailable,
          textDirection: context.interfaceDirection,
        ),
      ),
    );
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

    // Reading a hadith is the same kind of minutes-long, hands-off look at
    // the screen the Mushaf reader already holds the wakelock for — see
    // `KeepScreenAwake`'s own doc. Held for exactly as long as this reader
    // is on screen, released the moment it's popped or the app is
    // backgrounded.
    return KeepScreenAwake(
      // While its own audio bar is up, the app-wide now-playing bar stays out.
      child: OwnNowPlayingPlayer(
        shown: _audioBarShown,
        // While the chrome is hidden, Back brings it back rather than
        // leaving the reader.
        child: PopScope(
          canPop: _chromeVisible,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) setState(() => _chromeVisible = true);
          },
          child: Scaffold(
            appBar: AppBar(
              // No title — the book name already leads the card itself, styled
              // to match the reference layout; showing it a second time in the
              // app bar would be pure duplication.
              actions: [
                IconButton(
                  icon: Icon(
                    showTranslation
                        ? FlutterRemix.global_fill
                        : FlutterRemix.global_line,
                  ),
                  tooltip: showTranslation
                      ? context.l10n.commonHideTranslation
                      : context.l10n.commonShowTranslation,
                  onPressed: () =>
                      context.read<HadithProvider>().toggleShowTranslation(),
                ),
              ],
            ),
            body: SheetBody(
              color: HadithReaderColors.of(context).surface,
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
                      itemCount: widget.hadiths.length,
                      onPageChanged: (index) {
                        setState(() => _index = index);
                        _recordPosition();
                      },
                      itemBuilder: (context, index) {
                        final hadith = widget.hadiths[index];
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
                              : (_canListenHere ? 48 + AppSpacing.md : 0),
                          onNarratorTap: (name) {
                            _tapClaimed = true;
                            unawaited(_openNarratorInfo(name));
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
                    Positioned(
                      left: ReaderChromeSizes.capsuleMargin,
                      right: ReaderChromeSizes.capsuleMargin,
                      // The same gap above the tools as the Mushaf's player
                      // keeps above its nav.
                      bottom:
                          HadithBottomNav.heightOf(context) +
                          HadithToolsLayer.barHeight +
                          ReaderChromeSizes.playerNavGap,
                      child: _chrome(
                        context,
                        HadithAudioPlayerBar(
                          controller: audio,
                          onPrevious: () => _playNeighbour(-1),
                          onNext: () => _playNeighbour(1),
                          onRange: () => unawaited(_openRange()),
                        ),
                      ),
                    )
                  else if (_audio case final audio? when _canListenHere)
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
                          onAudioTap: () => unawaited(
                            audio.play(
                              widget.book,
                              widget.hadiths[_index],
                              upcoming: widget.hadiths.skip(_index + 1),
                            ),
                          ),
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
                  // away, the tools settle onto the screen's foot.
                  Positioned.fill(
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
                      onOpenHadith: (hadith) => unawaited(_openHadith(hadith)),
                      onNarratorTap: (name) =>
                          unawaited(_openNarratorInfo(name)),
                      onNarratorSelected: _openNarratorProfile,
                      summary: _toolSummaryHadithId == widget.hadiths[_index].id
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
                ],
              ),
            ),
          ),
        ),
      ),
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
  final ValueChanged<String> onNarratorTap;

  const _HadithCard({
    super.key,
    required this.book,
    required this.hadith,
    required this.chapter,
    required this.showTranslation,
    this.audioBarInset = 0,
    required this.onNarratorTap,
  });

  @override
  Widget build(BuildContext context) {
    // The whole hadith as sunnah.com prints it: for ~9,200 hadiths the stored
    // `arabic_text` stops short, and the rest — the narration's closing
    // words, other narrators' wordings, then often the compiler's own remark
    // — sits in `sunnah_hadith_text.arabic_after`. The narration follows
    // straight on, never cut; the compiler's remark goes to شرح.
    return FutureBuilder<HadithFullText>(
      future: context.read<HadithProvider>().hadithText(hadith),
      builder: (context, snapshot) =>
          _content(context, snapshot.data ?? HadithFullText.none),
    );
  }

  Widget _content(BuildContext context, HadithFullText full) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final translation =
        translationOf(hadith, book.slug) ?? _nonEmpty(full.englishFull);
    // The narration only: a confirmed compiler's remark is shown once,
    // in شرح (see `splitCompilerRemark`).
    final arabicAfter = splitCompilerRemark(
      full.arabicAfter,
      book.slug,
    ).narration;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xl,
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
          SelectionArea(
            child: NarratorSpan(
              segments: [
                ...buildHadithSegments(hadith),
                if (arabicAfter != null)
                  IsnadSegment(' $arabicAfter', IsnadSegmentType.matn),
              ],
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

String? _nonEmpty(String? text) {
  final trimmed = text?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

/// Where this hadith sits, top of the page, in hierarchy order: Book,
/// Kitab, Baab, hadith number — titles only, as `assets/hadith.db` names
/// them (Kitab and Baab titles already open with "كتاب"/"باب"), one per line
/// in one card so the four read as a single breadcrumb. The Baab line is
/// absent where sunnah.com gives the Kitab no Baabs (Ahmad, Darimi, most of
/// Malik) — never invented.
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
    final numberLine = hadithNumberLine(hadith);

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
            style: theme.textTheme.titleMedium?.copyWith(
              color: colors.onChipFill,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (chapter != null) ...[
            // 2. Chapter (Kitab)
            const SizedBox(height: AppSpacing.xs),
            _ChapterHeading(chapter: chapter),
            // 3. Baab
            if (hadith.baabId case final baabId?)
              _BaabHeading(chapter: chapter, baabId: baabId),
          ],
          // 4. Hadith number — or, for an entry sunnah.com leaves
          // unnumbered, its reference as the only identifier it has.
          const SizedBox(height: AppSpacing.sm),
          Text(
            numberLine ?? hadith.reference,
            textDirection: numberLine == null
                ? TextDirection.ltr
                : TextDirection.rtl,
            textAlign: TextAlign.right,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onChipFill,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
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
