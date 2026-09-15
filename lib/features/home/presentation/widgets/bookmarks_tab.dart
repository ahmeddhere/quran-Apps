import 'package:flutter/material.dart';

import '../../../tags/presentation/widgets/saved_view.dart';

/// Saved bookmarks and tags.
///
/// [SavedView] carries the list, its header and both ways of deleting, and is
/// also what the reader's own Bookmarks screen shows — this tab is only the
/// index's way in to it.
class BookmarksTab extends StatelessWidget {
  final ValueChanged<int> onOpenPage;

  const BookmarksTab({super.key, required this.onOpenPage});

  @override
  Widget build(BuildContext context) => SavedView(onOpenPage: onOpenPage);
}
