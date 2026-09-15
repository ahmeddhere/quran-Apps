import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../bookmarks/domain/bookmark.dart';
import '../../../bookmarks/domain/page_bookmark_factory.dart';
import '../../../bookmarks/presentation/bookmark_provider.dart';
import '../../../bookmarks/presentation/widgets/bookmark_list_tile.dart';
import '../../../quran/domain/quran_metadata_repository.dart';
import '../../domain/ayah_tag.dart';
import '../../domain/tag.dart';
import '../../domain/tag_repository.dart';
import '../tag_provider.dart';
import 'tag_section.dart';

/// One tag, and every ayah filed under it — what [_SavedViewState] loads one
/// of per tag to build the "Ayah Bookmarks" section.
typedef _TagGroup = ({Tag tag, List<AyahTag> ayahs});

/// Everything the reader has saved: bookmarked pages under "Last page", and
/// every tag under "Ayah Bookmarks" — each as its own collapsible section,
/// holding the ayahs filed under it. One scrolling list rather than two tabs,
/// so a tag is seen for what it is, a way of grouping bookmarks, instead of a
/// second, separate kind of saved thing living behind its own tab.
///
/// Shared between the Mushaf index's own tab and the reader's Bookmarks
/// screen — the same reason `BookmarksView` used to be shared before this
/// replaced it — so the two can never drift into showing different things.
class SavedView extends StatefulWidget {
  /// Called with the page a tapped bookmark or tagged ayah points at.
  final ValueChanged<int> onOpenPage;

  const SavedView({super.key, required this.onOpenPage});

  @override
  State<SavedView> createState() => _SavedViewState();
}

class _SavedViewState extends State<SavedView> {
  late Future<List<_TagGroup>> _tagGroupsFuture;

  @override
  void initState() {
    super.initState();
    _reloadTagGroups();
  }

  /// Re-queries every tag and its ayahs from storage — the tag graph is not
  /// held reactively anywhere (see `TagProvider`'s own doc for why), so
  /// anything that can change it refreshes this explicitly rather than
  /// relying on a listener to notice.
  void _reloadTagGroups() {
    _tagGroupsFuture = _loadTagGroups();
  }

  Future<List<_TagGroup>> _loadTagGroups() async {
    final repository = context.read<TagRepository>();
    final tags = await repository.getTags();
    final groups = <_TagGroup>[];
    for (final tag in tags) {
      groups.add((tag: tag, ayahs: await repository.getAyahsForTag(tag.id!)));
    }
    return groups;
  }

  // ---- "Last page" ----------------------------------------------------

  void _removeBookmark(Bookmark bookmark) {
    context.read<BookmarkProvider>().remove(bookmark.pageNumber);
  }

  Future<void> _clearAllBookmarks() async {
    final provider = context.read<BookmarkProvider>();
    final saved = provider.bookmarks.toList();
    if (saved.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear all bookmarks?'),
        content: Text(
          'This removes ${_count(saved.length, 'bookmark')} from every '
          'Surah. You can undo it straight after.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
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
    unawaited(HapticFeedback.mediumImpact());
    await provider.clearAll();
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Cleared ${_count(saved.length, 'bookmark')}'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => provider.restoreAll(saved),
          ),
        ),
      );
  }

  // ---- "Ayah Bookmarks" -------------------------------------------------

  Future<void> _untagAyah(Tag tag, AyahTag ayahTag) async {
    await context.read<TagRepository>().untagAyah(
      tagId: tag.id!,
      surahId: ayahTag.surahId,
      ayahNumber: ayahTag.ayahNumber,
    );
    if (!mounted) return;
    setState(_reloadTagGroups);
  }

  Future<void> _deleteTag(Tag tag) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete "${tag.name}"?'),
        content: const Text(
          'This removes the tag and every ayah link saved under it. Your '
          'bookmarks are not affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await context.read<TagProvider>().deleteTag(tag.id!);
    if (!mounted) return;
    setState(_reloadTagGroups);
  }

  // ---- errors -------------------------------------------------------------

  void _reportBookmarkError(String message) {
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
    final bookmarkProvider = context.watch<BookmarkProvider>();
    final metadata = context.read<QuranMetadataRepository>();
    final bookmarks = bookmarkProvider.bookmarks;

    final bookmarkError = bookmarkProvider.errorMessage;
    if (bookmarkError != null) _reportBookmarkError(bookmarkError);

    return FutureBuilder<List<_TagGroup>>(
      future: _tagGroupsFuture,
      builder: (context, snapshot) {
        final groups = snapshot.data ?? const <_TagGroup>[];
        final stillLoading = snapshot.connectionState != ConnectionState.done;

        if (!stillLoading && bookmarks.isEmpty && groups.isEmpty) {
          return const EmptyState(
            icon: FlutterRemix.bookmark_line,
            title: 'Nothing saved yet',
            subtitle:
                'Bookmark a page from the reader, or long-press an ayah and '
                'tag it, and it will show up here.',
          );
        }

        return ListView(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewPaddingOf(context).bottom,
          ),
          children: [
            if (bookmarks.isNotEmpty) ...[
              _SectionHeader(
                title: 'Last page',
                trailing: bookmarks.length > 1
                    ? TextButton(
                        onPressed: _clearAllBookmarks,
                        child: const Text('Clear all'),
                      )
                    : null,
              ),
              for (final bookmark in bookmarks)
                BookmarkListTile(
                  key: ValueKey('bookmark_${bookmark.pageNumber}'),
                  bookmark: bookmark,
                  surah: PageBookmarkFactory.surahFor(
                    bookmark.surahId,
                    metadata,
                  ),
                  onTap: () => widget.onOpenPage(bookmark.pageNumber),
                  onRemove: () => _removeBookmark(bookmark),
                ),
            ],
            if (groups.isNotEmpty) ...[
              const _SectionHeader(title: 'Ayah Bookmarks'),
              for (final group in groups)
                TagSection(
                  key: ValueKey('tag_section_${group.tag.id}'),
                  tag: group.tag,
                  ayahs: group.ayahs,
                  metadata: metadata,
                  onOpenPage: widget.onOpenPage,
                  onRemoveAyah: (ayahTag) => _untagAyah(group.tag, ayahTag),
                  onDeleteTag: () => _deleteTag(group.tag),
                ),
            ],
          ],
        );
      },
    );
  }
}

String _count(int count, String noun) =>
    count == 1 ? '1 $noun' : '$count ${noun}s';

/// A plain section label — "Last page", "Ayah Bookmarks" — with room for one
/// trailing action, unlike `BookmarksView`'s old header this replaces there
/// is no running count: with both kinds of saved thing sharing the page, a
/// count next to one heading read as belonging to the whole list.
class _SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const _SectionHeader({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                letterSpacing: 0.4,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
