import 'package:flutter/material.dart';

import '../../tags/presentation/widgets/saved_view.dart';

/// The bookmarks-and-tags list as a screen of its own, opened from the reader.
///
/// It exists so that saving a page and going back to a page or tagged ayah
/// saved earlier are both reachable *while reading*, without leaving the
/// Mushaf for the index and finding your way back in.
///
/// It does not open the reader itself. Tapping a bookmark or a tagged ayah
/// pops this route with the page number, and the reader that pushed it turns
/// to that page — so the reader stays a single screen with a single position,
/// rather than stacking a second copy of itself on top of the first every
/// time a saved ayah is followed.
class BookmarksScreen extends StatelessWidget {
  const BookmarksScreen({super.key});

  /// Opens the screen and resolves to the page the reader should turn to, or
  /// null if it was dismissed without choosing one.
  static Future<int?> show(BuildContext context) {
    return Navigator.of(
      context,
    ).push<int>(MaterialPageRoute(builder: (_) => const BookmarksScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bookmarks')),
      body: SavedView(onOpenPage: (page) => Navigator.of(context).pop(page)),
    );
  }
}
