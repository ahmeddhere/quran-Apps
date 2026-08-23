import 'package:flutter/material.dart';

import '../../../../core/widgets/app_menu_sheet.dart';

/// Actions offered by the Mushaf index's overflow menu.
enum IndexMenuAction { search, goToPage, darkMode, settings }

/// The index's ⋮ button and the menu it opens.
///
/// The same sheet the reader's own ⋮ button opens, carrying the actions
/// the index has: "the menu" is one thing wherever it is reached from, so a
/// reader who learned to find Dark Mode in the reader finds it in the same
/// place — and looking the same — here.
///
/// Bookmarks is the one reader action missing, and deliberately: the index
/// already shows them as a tab of their own, so a menu row leading to the same
/// list would be a second door onto a room already in view.
///
/// Like the reader's button, this reports the chosen action through
/// [onSelected] and does nothing itself, leaving the index screen the one place
/// that knows what searching or toggling the theme means.
class IndexMenuButton extends StatelessWidget {
  final ValueChanged<IndexMenuAction> onSelected;

  const IndexMenuButton({super.key, required this.onSelected});

  List<AppMenuSection> _sections(BuildContext context) {
    // Read from the sheet's own context, so flipping the switch re-runs this
    // and the row shows the new state without the sheet closing.
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return [
      AppMenuSection(
        title: 'Navigate',
        entries: [
          AppMenuEntry(
            icon: Icons.search,
            label: 'Search',
            // The index searches its own contents — Surah names and page
            // numbers — where the reader's search runs over the verses
            // themselves, so the two rows say what each one actually finds.
            description: 'Find a surah by name or number',
            onSelected: () => onSelected(IndexMenuAction.search),
          ),
          AppMenuEntry(
            icon: Icons.menu_book_outlined,
            label: 'Go to page…',
            description: 'Jump to a page, surah or verse',
            onSelected: () => onSelected(IndexMenuAction.goToPage),
          ),
        ],
      ),
      AppMenuSection(
        title: 'Display',
        entries: [
          AppMenuEntry(
            // The glyph tracks the state alongside the switch, so the row
            // reads correctly at a glance and for anyone who cannot separate
            // the switch's two positions by colour alone.
            icon: isDark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
            label: 'Dark Mode',
            description: 'Invert the page for low light',
            toggled: isDark,
            onSelected: () => onSelected(IndexMenuAction.darkMode),
          ),
        ],
      ),
      AppMenuSection(
        entries: [
          AppMenuEntry(
            icon: Icons.settings_outlined,
            label: 'Settings',
            description: 'All display and audio preferences',
            onSelected: () => onSelected(IndexMenuAction.settings),
          ),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'More',
      icon: const Icon(Icons.more_vert),
      onPressed: () => showAppMenu(context, sectionsBuilder: _sections),
    );
  }
}
