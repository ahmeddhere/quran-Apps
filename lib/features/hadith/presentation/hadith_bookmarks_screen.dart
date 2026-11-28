import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/accent_tile.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../quran/presentation/widgets/reader_bottom_nav.dart';
import '../domain/hadith.dart';
import '../domain/hadith_book.dart';
import 'hadith_bookmark_provider.dart';
import 'hadith_page.dart';
import 'hadith_provider.dart';
import 'hadith_takhrij.dart';
import 'widgets/hadith_bottom_nav.dart';

/// The reader's saved hadiths — the Hadith side's own Bookmarks page, built
/// the way the Quran's is (see `SavedView` and `BookmarkListTile`): a
/// section per collection, a row per hadith with a bookmark tile, tap to
/// open it, swipe or ✕ to remove it, and Clear all with Undo.
///
/// Reached from the bookmark button on the Nine Books screen.
class HadithBookmarksScreen extends StatefulWidget {
  /// Threaded through to `HadithPage` — see `HadithSearchScreen`.
  final ValueChanged<ReaderDestination> onSwitchDestination;

  /// The reader's own `HadithBottomNav`, floated over the foot of the page
  /// when opened from inside `HadithPage` — see
  /// `HadithSearchScreen.bottomNav`. Null from the Nine Books.
  final Widget? bottomNav;

  const HadithBookmarksScreen({
    super.key,
    required this.onSwitchDestination,
    this.bottomNav,
  });

  static Future<void> show(
    BuildContext context, {
    required ValueChanged<ReaderDestination> onSwitchDestination,
    Widget? bottomNav,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HadithBookmarksScreen(
          onSwitchDestination: onSwitchDestination,
          bottomNav: bottomNav,
        ),
      ),
    );
  }

  @override
  State<HadithBookmarksScreen> createState() => _HadithBookmarksScreenState();
}

class _HadithBookmarksScreenState extends State<HadithBookmarksScreen> {
  List<Hadith>? _hadiths;

  /// The bookmarks [_hadiths] was read for — re-read when they change (a
  /// bookmark removed here, or added in a reader opened from here).
  Object? _loadedFor;

  void _reload(HadithBookmarkProvider bookmarks) {
    final list = bookmarks.bookmarks;
    if (identical(list, _loadedFor) || !bookmarks.isLoaded) return;
    _loadedFor = list;
    unawaited(
      bookmarks.hadiths().then((hadiths) {
        if (!mounted || !identical(list, _loadedFor)) return;
        setState(() => _hadiths = hadiths);
      }),
    );
  }

  HadithBook? _book(int bookId) {
    for (final book in context.read<HadithProvider>().books) {
      if (book.id == bookId) return book;
    }
    return null;
  }

  void _open(Hadith hadith) {
    final book = _book(hadith.bookId);
    if (book == null) return;
    HadithPage.show(
      context,
      book: book,
      initialHadithId: hadith.id,
      onSwitchDestination: widget.onSwitchDestination,
    );
  }

  void _showMessage(String message, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), action: action));
  }

  Future<void> _remove(Hadith hadith) async {
    final failed = context.l10n.bookmarkRemoveFailed;
    // Gone from the list at once, so a swiped-away row is never rebuilt.
    setState(() => _hadiths = [...?_hadiths]..remove(hadith));
    try {
      await context.read<HadithBookmarkProvider>().remove(hadith.id);
    } catch (_) {
      if (mounted) _showMessage(failed);
    }
  }

  Future<void> _clearAll() async {
    final provider = context.read<HadithBookmarkProvider>();
    final saved = [...?_hadiths];
    if (saved.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.hadithClearAllSavedQuestion),
        content: Text(context.l10n.hadithClearAllBookmarksBody(saved.length)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.l10n.commonCancel),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(context.l10n.commonClearAll),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final l10n = context.l10n;
    unawaited(HapticFeedback.mediumImpact());
    try {
      await provider.clearAll();
    } catch (_) {
      if (mounted) _showMessage(l10n.bookmarkClearFailed);
      return;
    }
    if (!mounted) return;
    _showMessage(
      l10n.tagsClearedBookmarks(saved.length),
      action: SnackBarAction(
        label: l10n.commonUndo,
        onPressed: () => unawaited(
          provider.restore(saved).catchError((Object _) {
            if (mounted) _showMessage(l10n.bookmarkRestoreFailed);
          }),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bookmarks = context.watch<HadithBookmarkProvider>();
    _reload(bookmarks);
    final l10n = context.l10n;
    final hadiths = _hadiths;

    final Widget body;
    if (!bookmarks.isLoaded ||
        (hadiths == null && bookmarks.bookmarks.isNotEmpty)) {
      body = const LoadingView();
    } else if (hadiths == null || hadiths.isEmpty) {
      body = EmptyState(
        icon: FlutterRemix.bookmark_line,
        title: l10n.hadithBookmarksEmptyTitle,
        subtitle: l10n.hadithBookmarksEmptyHint,
      );
    } else {
      // One section per collection, in the Nine Books' own order; within
      // each, newest first.
      final books = context.read<HadithProvider>().books;
      final sections = <(String, List<Hadith>)>[
        for (final book in books)
          if (hadiths.where((h) => h.bookId == book.id).toList()
              case final inBook when inBook.isNotEmpty)
            (book.nameAr, inBook),
      ];
      body = Directionality(
        textDirection: TextDirection.rtl,
        child: ListView(
          padding: EdgeInsets.only(
            // Clear of the reader's bar, when one floats over the foot.
            bottom: widget.bottomNav == null
                ? MediaQuery.viewPaddingOf(context).bottom + AppSpacing.lg
                : HadithBottomNav.heightOf(context),
          ),
          children: [
            for (final (title, inBook) in sections) ...[
              _SectionHeader(title: title),
              for (final hadith in inBook)
                _SavedHadithRow(
                  key: ValueKey('hadith_bookmark_${hadith.id}'),
                  hadith: hadith,
                  onTap: () => _open(hadith),
                  onRemove: () => unawaited(_remove(hadith)),
                ),
            ],
          ],
        ),
      );
    }

    final canClear = (hadiths?.length ?? 0) > 1;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.hadithSavedTitle),
        actions: [
          if (canClear)
            IconButton(
              icon: const Icon(FlutterRemix.delete_bin_line),
              tooltip: l10n.commonClearAll,
              onPressed: _clearAll,
            ),
        ],
      ),
      body: SheetBody(
        child: Stack(
          children: [
            Positioned.fill(child: body),
            if (widget.bottomNav case final bar?)
              Align(alignment: Alignment.bottomCenter, child: bar),
          ],
        ),
      ),
    );
  }
}

/// A collection's Arabic name above its saved hadiths — the plain section
/// label `SavedView` heads its sections with, set right-to-left.
class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.sm,
      ),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// One saved hadith: the bookmark tile at the start (the right), its number
/// in the accent above the opening of its text, and the remove button at
/// the far end — or a swipe — to remove it. Arabic only, so it reads cleanly
/// right-to-left.
class _SavedHadithRow extends StatelessWidget {
  final Hadith hadith;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _SavedHadithRow({
    super.key,
    required this.hadith,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;

    // The glyph alone, on the side the swipe uncovers: no word, so nothing
    // Latin lands in the Arabic body.
    Widget swipeGround(AlignmentDirectional side) => ColoredBox(
      color: scheme.errorContainer,
      child: Align(
        alignment: side,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: Icon(
            FlutterRemix.delete_bin_line,
            color: scheme.onErrorContainer,
            semanticLabel: l10n.commonDelete,
          ),
        ),
      ),
    );

    return Dismissible(
      key: ValueKey('hadith_bookmark_dismiss_${hadith.id}'),
      // Either way (the default): the body is right-to-left whatever the
      // interface, so a reader used to either direction's "swipe to delete"
      // finds it works.
      onDismissed: (_) => onRemove(),
      background: swipeGround(AlignmentDirectional.centerStart),
      secondaryBackground: swipeGround(AlignmentDirectional.centerEnd),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.xl,
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AccentTile(
                  child: Icon(
                    FlutterRemix.bookmark_fill,
                    size: AppIconSize.listInline,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: MergeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // The Arabic number line only. A hadith with no
                        // number of its own (Muslim's introduction, say)
                        // goes without: its fallback, `reference`, is
                        // English ("Sahih Muslim") and would put Latin back
                        // into the Arabic list — and its book already heads
                        // the section.
                        if (hadithNumberLine(hadith) case final number?) ...[
                          Text(
                            number,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: scheme.primary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                        ],
                        Text(
                          hadith.arabicText,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurface,
                            height: 1.7,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(FlutterRemix.close_line),
                  iconSize: AppIconSize.listInline,
                  tooltip: l10n.bookmarkRemove,
                  color: scheme.onSurfaceVariant,
                  onPressed: onRemove,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
