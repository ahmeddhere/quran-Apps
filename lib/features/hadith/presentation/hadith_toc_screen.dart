import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../quran/presentation/widgets/reader_bottom_nav.dart';
import '../domain/hadith_book.dart';
import '../domain/hadith_chapter.dart';
import 'hadith_provider.dart';
import 'hadith_reader_colors.dart';
import 'hadith_takhrij.dart';
import 'widgets/hadith_index_card.dart';
import 'widgets/hadith_section_nav.dart';

/// "فهرس الكتاب" — [book]'s chapters (كتب), as full-width rounded rows over
/// [book]'s own name as a breadcrumb.
///
/// Reached two ways, which is why [chapters] is optional: from the Nine
/// Books list, where nothing is loaded yet and this fetches it; and from
/// inside the reader (`HadithPage`), which already holds the book's
/// chapters in memory and hands them over instead of a second fetch.
/// [onSelected] is what differs between the two — see each call site.
class HadithTocScreen extends StatelessWidget {
  final HadithBook book;
  final List<HadithChapter>? chapters;
  final ValueChanged<HadithChapter> onSelected;

  /// Threaded through from whichever screen opened this one — see
  /// `HadithScreen`.
  final ValueChanged<ReaderDestination> onSwitchDestination;

  /// The Baab the reader is currently on, if opened from inside `HadithPage`
  /// — highlighted and auto-scrolled into view, mirroring how the Quran
  /// Fahras focuses the current Surah. Null from the Nine Books entry point,
  /// where there's no reading position yet.
  final int? currentChapterId;

  /// The bar at the foot of the screen in place of the app nav — the
  /// reader's own `HadithBottomNav` when opened from inside `HadithPage`, so
  /// the bar the reader tapped stays put rather than being swapped out.
  final Widget? bottomNav;

  const HadithTocScreen({
    super.key,
    required this.book,
    required this.onSelected,
    required this.onSwitchDestination,
    this.chapters,
    this.currentChapterId,
    this.bottomNav,
  });

  static Future<void> show(
    BuildContext context, {
    required HadithBook book,
    required ValueChanged<HadithChapter> onSelected,
    required ValueChanged<ReaderDestination> onSwitchDestination,
    List<HadithChapter>? chapters,
    int? currentChapterId,
    Widget? bottomNav,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HadithTocScreen(
          book: book,
          onSelected: onSelected,
          onSwitchDestination: onSwitchDestination,
          chapters: chapters,
          currentChapterId: currentChapterId,
          bottomNav: bottomNav,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = HadithReaderColors.of(context);
    final preloaded = chapters;

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.hadithTableOfContents)),
      // The app nav rides along here as on every Hadith screen short of
      // the reader — see `HadithScreen`.
      // Only the body is pinned right-to-left, for its Arabic text: the
      // app bar is localized chrome and reads in the interface language's
      // own direction, like every other screen's.
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: SheetBody(
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.xl,
                      0,
                      AppSpacing.xl,
                      AppSpacing.md,
                    ),
                    child: Text(
                      '${book.nameAr} ‹',
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.right,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceMuted,
                      ),
                    ),
                  ),
                  Expanded(
                    child: preloaded != null
                        ? _ChapterList(
                            chapters: preloaded,
                            onSelected: onSelected,
                            currentChapterId: currentChapterId,
                          )
                        : FutureBuilder<List<HadithChapter>>(
                            future: context.read<HadithProvider>().chaptersFor(
                              book,
                            ),
                            builder: (context, snapshot) {
                              if (!snapshot.hasData) {
                                return const Center(
                                  child: CircularProgressIndicator(),
                                );
                              }
                              return _ChapterList(
                                chapters: snapshot.data!,
                                onSelected: onSelected,
                                currentChapterId: currentChapterId,
                              );
                            },
                          ),
                  ),
                ],
              ),
              Align(
                alignment: Alignment.bottomCenter,
                // ReaderBottomNav pins its own direction — see its doc comment.
                child:
                    bottomNav ??
                    HadithSectionNav(onSwitchDestination: onSwitchDestination),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChapterList extends StatefulWidget {
  final List<HadithChapter> chapters;
  final ValueChanged<HadithChapter> onSelected;
  final int? currentChapterId;

  const _ChapterList({
    required this.chapters,
    required this.onSelected,
    this.currentChapterId,
  });

  @override
  State<_ChapterList> createState() => _ChapterListState();
}

class _ChapterListState extends State<_ChapterList> {
  final Map<int, GlobalKey> _rowKeys = {};
  late final ScrollController _scrollController;

  /// Runs once: after that the user may have scrolled on purpose, and a
  /// later rebuild must not snap them back.
  bool _didAutoScroll = false;

  /// Whether the list is painted yet. [_autoScrollToCurrent] below settles
  /// the scroll position over several frames of `jumpTo` corrections, and
  /// each of those frames was visibly painted — the list looked like it was
  /// jumping/vibrating as it homed in. Staying invisible (but still laid
  /// out and scrolling, so the corrections can still measure real row
  /// extents) until a position is settled means the reveal is the *first*
  /// frame the reader ever sees, already in its final spot.
  bool _revealed = false;

  GlobalKey _keyFor(int chapterId) =>
      _rowKeys.putIfAbsent(chapterId, () => GlobalKey());

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    // Nothing to settle into — show immediately rather than waiting on a
    // target that will never resolve.
    _revealed = widget.currentChapterId == null;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// Bounds the jump-and-check loop in [_autoScrollToCurrent] — each round
  /// either lands the target row's [GlobalKey] a context or refines the
  /// jump, so this is generous slack rather than an expected count.
  int _autoScrollAttempts = 0;

  /// Homes in on the current chapter's row without laying out the rest of
  /// the (possibly ~100-row) list to get there.
  ///
  /// A hardcoded row-height guess to seed the initial scroll offset was
  /// tried first and dropped: titles are Arabic text of very different
  /// lengths across nine different books, so any single constant either
  /// overshot or undershot depending on the book, landing the jump chapters
  /// away from the real target. This instead reads
  /// [ScrollPosition.maxScrollExtent] — which a lazy sliver list keeps as a
  /// live estimate from whichever rows it has actually measured so far —
  /// and jumps to `maxScrollExtent * (index / count)`. Each jump measures a
  /// fresh neighbourhood of rows, so the estimate gets more accurate on
  /// every call; a few rounds converge on the real row regardless of how
  /// long that book's chapter titles run.
  void _autoScrollToCurrent() {
    if (_didAutoScroll) return;
    final targetId = widget.currentChapterId;
    if (targetId == null) return;
    final rowContext = _rowKeys[targetId]?.currentContext;
    if (rowContext != null) {
      _didAutoScroll = true;
      // Jump straight there, no visible scroll animation — the Baab must
      // already be on screen the instant the Fahras opens.
      Scrollable.ensureVisible(rowContext, alignment: 0.5);
      setState(() => _revealed = true);
      return;
    }
    if (_autoScrollAttempts++ >= 8 || !_scrollController.hasClients) {
      // Gave up without a context — reveal wherever the last jump landed
      // rather than staying hidden forever.
      setState(() => _revealed = true);
      return;
    }
    final position = _scrollController.position;
    final index = widget.chapters.indexWhere((c) => c.id == targetId);
    final lastIndex = widget.chapters.length - 1;
    if (index > 0 && lastIndex > 0 && position.maxScrollExtent > 0) {
      final target = (position.maxScrollExtent * index / lastIndex).clamp(
        0.0,
        position.maxScrollExtent,
      );
      _scrollController.jumpTo(target);
    } else {
      // Not found (or nothing to scale against) — nothing further to try.
      setState(() => _revealed = true);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _autoScrollToCurrent());
  }

  @override
  Widget build(BuildContext context) {
    if (widget.currentChapterId != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _autoScrollToCurrent(),
      );
    }

    return Opacity(
      opacity: _revealed ? 1 : 0,
      child: ListView.separated(
        controller: _scrollController,
        // Clear of the app nav floating over the foot of the screen.
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.sm,
          AppSpacing.xl,
          AppSpacing.sm + ReaderBottomNav.heightOf(context),
        ),
        itemCount: widget.chapters.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (context, index) {
          final chapter = widget.chapters[index];
          return KeyedSubtree(
            key: _keyFor(chapter.id),
            child: HadithIndexCard(
              title: hadithChapterHeading(chapter),
              isActive: chapter.id == widget.currentChapterId,
              onTap: () => widget.onSelected(chapter),
            ),
          );
        },
      ),
    );
  }
}
