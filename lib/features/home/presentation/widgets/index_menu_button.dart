import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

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
            icon: FlutterRemix.search_line,
            label: 'Search',
            // The index searches its own contents — Surah names and page
            // numbers — where the reader's search runs over the verses
            // themselves, so the two rows say what each one actually finds.
            description: 'Find a surah by name or number',
            onSelected: () => onSelected(IndexMenuAction.search),
          ),
          AppMenuEntry(
            icon: FlutterRemix.book_2_line,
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
            icon: isDark ? FlutterRemix.moon_line : FlutterRemix.sun_line,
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
            icon: FlutterRemix.settings_3_line,
            label: 'Settings',
            description: 'All display preferences',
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
      icon: const Icon(FlutterRemix.more_2_fill),
      onPressed: () => showAppMenu(context, sectionsBuilder: _sections),
    );
  }
}
