import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../quran/domain/quran_metadata_repository.dart';
import '../../domain/bookmark.dart';
import '../../domain/page_bookmark_factory.dart';
import '../bookmark_provider.dart';
import 'bookmark_list_tile.dart';

/// The bookmarks list itself — header, rows, empty state and the two ways to
/// delete.
///
/// Split out from any one screen because the same list is both a tab of the
/// Mushaf index and a screen the reader opens mid-session. One widget means
/// the two can never drift into being two different bookmark lists.
class BookmarksView extends StatefulWidget {
  /// Called with the page a tapped bookmark points at.
  final ValueChanged<int> onOpenPage;

  const BookmarksView({super.key, required this.onOpenPage});

  @override
  State<BookmarksView> createState() => _BookmarksViewState();
}

class _BookmarksViewState extends State<BookmarksView> {
  /// Pages already shown at least once. A row is only animated in when its
  /// page is *not* in here, so bookmarks that were already saved when the list
  /// opened — and rows scrolled back into view — are simply painted.
  Set<int> _seen = const {};
  bool _seeded = false;

  // ---- deleting -----------------------------------------------------------

  void _remove(Bookmark bookmark) {
    context.read<BookmarkProvider>().remove(bookmark.pageNumber);
  }

  /// Clearing the whole list is the one action here that cannot be discovered
  /// by accident *and* undone by accident, so it is confirmed first — and still
  /// offered back afterwards, because a confirmed mistake is still a mistake.
  Future<void> _clearAll() async {
    final provider = context.read<BookmarkProvider>();
    final saved = provider.bookmarks.toList();
    if (saved.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear all bookmarks?'),
        content: Text(
          'This removes ${_bookmarkCount(saved.length)} from every Surah. '
          'You can undo it straight after.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          // Error-coloured, because the label alone does not say that this is
          // the destructive one of the two buttons.
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Clear all'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    // A little heavier than a page turn: this one emptied a list.
    unawaited(HapticFeedback.mediumImpact());
    await provider.clearAll();
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Cleared ${_bookmarkCount(saved.length)}'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => provider.restoreAll(saved),
          ),
        ),
      );
  }

  // ---- errors -------------------------------------------------------------

  /// Surfaces a failed write once, after the frame that reported it.
  ///
  /// The list has already rolled itself back by this point, so the message is
  /// the only thing telling the reader that what they just did did not stick.
  void _reportError(String message) {
    final provider = context.read<BookmarkProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
      provider.clearError();
    });
  }

  // ---- build --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BookmarkProvider>();
    final metadata = context.read<QuranMetadataRepository>();
    final bookmarks = provider.bookmarks;

    final error = provider.errorMessage;
    if (error != null) _reportError(error);

    // Everything present on the first build was already saved before the list
    // opened; only what arrives afterwards is animated in.
    final pages = {for (final bookmark in bookmarks) bookmark.pageNumber};
    final arriving = _seeded ? pages.difference(_seen) : const <int>{};
    _seen = pages;
    _seeded = true;

    return AnimatedSwitcher(
      duration: AppMotion.duration(context, AppMotion.standard),
      switchInCurve: AppMotion.enter,
      switchOutCurve: AppMotion.exit,
      child: bookmarks.isEmpty
          ? const EmptyState(
              key: ValueKey('empty'),
              icon: Icons.bookmark_border,
              title: 'No bookmarks yet',
              subtitle:
                  'Tap the bookmark icon while reading to save a page, '
                  'and it will be waiting here.',
            )
          : Column(
              key: const ValueKey('list'),
              children: [
                _ListHeader(count: bookmarks.length, onClearAll: _clearAll),
                const Divider(height: 1),
                Expanded(
                  child: ListView.separated(
                    // Clears the gesture bar, so the last row is not sitting
                    // under it and can be swiped away like any other.
                    padding: EdgeInsets.only(
                      bottom: MediaQuery.viewPaddingOf(context).bottom,
                    ),
                    itemCount: bookmarks.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final bookmark = bookmarks[index];
                      return BookmarkListTile(
                        // Keyed on the page, which the table's unique index
                        // guarantees is one to a bookmark. Keeping the key
                        // stable is what stops a saved row from re-running its
                        // entrance every time the list rebuilds.
                        key: ValueKey('row_${bookmark.pageNumber}'),
                        bookmark: bookmark,
                        surah: PageBookmarkFactory.surahFor(
                          bookmark.surahId,
                          metadata,
                        ),
                        animateIn: arriving.contains(bookmark.pageNumber),
                        onTap: () => widget.onOpenPage(bookmark.pageNumber),
                        onRemove: () => _remove(bookmark),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

String _bookmarkCount(int count) =>
    count == 1 ? '1 bookmark' : '$count bookmarks';

/// The strip above the list: how many are saved, and the way to remove them
/// all.
///
/// Clear-all lives here rather than in an app bar because this list appears in
/// two places — a tab under a shared bar, and a screen with its own — and an
/// action that moves depending on where you opened the list from is an action
/// people stop looking for.
class _ListHeader extends StatelessWidget {
  final int count;
  final VoidCallback onClearAll;

  const _ListHeader({required this.count, required this.onClearAll});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.xl,
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _bookmarkCount(count),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: onClearAll,
            icon: const Icon(Icons.delete_sweep_outlined, size: 20),
            label: const Text('Clear all'),
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
              // A text button's default 36dp height is under the minimum, and
              // this one sits next to nothing else that would forgive a miss.
              minimumSize: const Size(0, AppSizes.minTapTarget),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            ),
          ),
        ],
      ),
    );
  }
}
