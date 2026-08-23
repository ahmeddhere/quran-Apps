import 'package:flutter/material.dart';

import '../../../../core/widgets/app_menu_sheet.dart';

/// Actions offered by the reader's overflow menu.
enum ReaderMenuAction { search, goToPage, bookmarks, darkMode, settings }

/// The reader's ⋮ button and the menu it opens.
///
/// The menu is a bottom sheet ([showAppMenu]), not a dropdown hanging off this
/// button. The button lives in the top-right corner — the far corner from the
/// thumb holding the phone — and a menu that opens *there* has to be reached
/// for; one that opens at the bottom edge falls under the thumb already. The
/// sheet also has the width to give each action an icon and a line of
/// explanation, and the room to group them, neither of which a 40dp-row
/// dropdown had.
///
/// The button reports the chosen action through [onSelected] and does nothing
/// itself, so the reader screen stays the one place that knows what searching
/// or toggling the theme means.
class ReaderMenuButton extends StatelessWidget {
  final ValueChanged<ReaderMenuAction> onSelected;

  const ReaderMenuButton({super.key, required this.onSelected});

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
            description: 'Find a verse anywhere in the Mushaf',
            onSelected: () => onSelected(ReaderMenuAction.search),
          ),
          AppMenuEntry(
            icon: Icons.menu_book_outlined,
            label: 'Go To Page',
            description: 'Jump to a page, surah or verse',
            onSelected: () => onSelected(ReaderMenuAction.goToPage),
          ),
          // Grouped with the other two rather than given a section of its own:
          // returning to a saved page is a way of moving through the Mushaf,
          // which is what this heading covers.
          AppMenuEntry(
            icon: Icons.bookmarks_outlined,
            label: 'Bookmarks',
            description: 'Return to a page you saved',
            onSelected: () => onSelected(ReaderMenuAction.bookmarks),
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
            onSelected: () => onSelected(ReaderMenuAction.darkMode),
          ),
        ],
      ),
      AppMenuSection(
        entries: [
          AppMenuEntry(
            icon: Icons.settings_outlined,
            label: 'Settings',
            description: 'All display and audio preferences',
            onSelected: () => onSelected(ReaderMenuAction.settings),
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
