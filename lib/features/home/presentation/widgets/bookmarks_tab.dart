import 'package:flutter/material.dart';

import '../../../bookmarks/presentation/widgets/bookmarks_view.dart';

/// Saved bookmarks, newest first.
///
/// The list, its header and both ways of deleting live in [BookmarksView],
/// which the reader's own Bookmarks screen also shows — this tab is only the
/// index's way in to it.
class BookmarksTab extends StatelessWidget {
  final ValueChanged<int> onOpenPage;

  const BookmarksTab({super.key, required this.onOpenPage});

  @override
  Widget build(BuildContext context) => BookmarksView(onOpenPage: onOpenPage);
}
