import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/widgets/app_menu_sheet.dart';

/// Actions offered by the reader's index menu.
///
/// The last three arrived when the top bar was cut to four actions. Auto
/// Scroll, its speed and Translation Mode used to be icons in the bar — three
/// unlabelled glyphs among seven, two of which only appeared in certain
/// modes, so the bar's contents moved around under the reader's thumb. As
/// rows they get a name, a line saying what they do, and a switch showing
/// whether they are on, which is more than the glyphs ever managed.
enum ReaderMenuAction {
  search,
  goToPage,
  tools,
  autoScroll,
  autoScrollSpeed,
  translation,
  translationPicker,
  darkMode,
  settings,
  audio,
  memorize,
}

/// Opens the reader's menu.
///
/// A function rather than the button it used to hang off. The menu is reached
/// from the top bar's leading button now — see `ReaderTopBar` — which is
/// drawn by the bar itself so that it is the same size and the same ink as
/// the three actions at the other end; a widget that drew its own [IconButton]
/// could not be.
///
/// The caller reports the reader's current state through [autoScrollActive],
/// [translationActive] and [autoScrollSpeedLabel] so the rows can show it,
/// and receives the chosen action through [onSelected]. Nothing here acts on
/// a choice itself, so the reader screen stays the one place that knows what
/// any of them mean.
Future<void> showReaderMenu(
  BuildContext context, {
  required ValueChanged<ReaderMenuAction> onSelected,
  required bool autoScrollActive,
  required bool translationActive,
  required String autoScrollSpeedLabel,
  required bool subacActive,
}) {
  return showAppMenu(
    context,
    sectionsBuilder: (context) => _sections(
      context,
      onSelected: onSelected,
      autoScrollActive: autoScrollActive,
      translationActive: translationActive,
      autoScrollSpeedLabel: autoScrollSpeedLabel,
      subacActive: subacActive,
    ),
  );
}

List<AppMenuSection> _sections(
  BuildContext context, {
  required ValueChanged<ReaderMenuAction> onSelected,
  required bool autoScrollActive,
  required bool translationActive,
  required String autoScrollSpeedLabel,
  required bool subacActive,
}) {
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
          description: 'Find a verse anywhere in the Mushaf',
          onSelected: () => onSelected(ReaderMenuAction.search),
        ),
        AppMenuEntry(
          icon: FlutterRemix.book_2_line,
          label: 'Go To Page',
          description: 'Jump to a page, surah or verse',
          onSelected: () => onSelected(ReaderMenuAction.goToPage),
        ),
        // Grouped with the other two rather than given a section of its own:
        // the whole tool catalogue — Bookmarks among them — is one more way
        // of moving through the Mushaf, which is what this heading covers.
        AppMenuEntry(
          icon: FlutterRemix.tools_line,
          label: 'Tools',
          description: 'Bookmarks, search, reciters and more',
          onSelected: () => onSelected(ReaderMenuAction.tools),
        ),
      ],
    ),
    AppMenuSection(
      title: 'Reading Mode',
      entries: [
        // Hidden while the translation view is up: Auto Scroll and
        // Translation Mode are mutually exclusive reading modes, the same
        // as the top bar's own icons once were — starting one always ended
        // the other, so there is nothing this row could sensibly do while
        // translation is the one showing.
        if (!translationActive)
          AppMenuEntry(
            icon: FlutterRemix.play_circle_line,
            label: 'Auto Scroll',
            description: 'Travel the Mushaf at a set pace',
            toggled: autoScrollActive,
            onSelected: () => onSelected(ReaderMenuAction.autoScroll),
          ),
        // Only while a session is running: a speed control for something that
        // is not moving has nothing to set. This is the row that replaces the
        // bar's speed button, which appeared and vanished in the same way and
        // shifted every icon beside it when it did.
        if (autoScrollActive)
          AppMenuEntry(
            icon: FlutterRemix.speed_line,
            label: 'Speed · $autoScrollSpeedLabel',
            description: 'Tap to step through the pace',
            onSelected: () => onSelected(ReaderMenuAction.autoScrollSpeed),
          ),
        AppMenuEntry(
          icon: FlutterRemix.translate,
          label: 'Translation',
          description: 'Read the meaning alongside the verse',
          toggled: translationActive,
          onSelected: () => onSelected(ReaderMenuAction.translation),
        ),
        // Only while the translation view is up, for the same reason the
        // speed row is only shown during an Auto Scroll session: choosing
        // *which* translation means nothing while none is being read. This
        // replaces the dropdown arrow the top bar grew beside its translate
        // icon whenever that view was showing.
        if (translationActive)
          AppMenuEntry(
            icon: FlutterRemix.translate_2,
            label: 'Change translation',
            description: 'Pick a different edition',
            onSelected: () => onSelected(ReaderMenuAction.translationPicker),
          ),
      ],
    ),
    AppMenuSection(
      title: 'Display',
      entries: [
        AppMenuEntry(
          // The glyph tracks the state alongside the switch, so the row reads
          // correctly at a glance and for anyone who cannot separate the
          // switch's two positions by colour alone.
          icon: isDark ? FlutterRemix.moon_line : FlutterRemix.sun_line,
          label: 'Dark Mode',
          description: 'Invert the page for low light',
          toggled: isDark,
          onSelected: () => onSelected(ReaderMenuAction.darkMode),
        ),
      ],
    ),
    AppMenuSection(
      title: 'More',
      entries: [
        AppMenuEntry(
          icon: FlutterRemix.headphone_line,
          label: 'Audio',
          description: 'Reciters and downloaded recitation',
          onSelected: () => onSelected(ReaderMenuAction.audio),
        ),
        AppMenuEntry(
          icon: FlutterRemix.repeat_2_line,
          label: 'Memorize',
          description: 'Start or end a Subac session',
          toggled: subacActive,
          onSelected: () => onSelected(ReaderMenuAction.memorize),
        ),
      ],
    ),
    AppMenuSection(
      entries: [
        AppMenuEntry(
          icon: FlutterRemix.settings_3_line,
          label: 'Settings',
          description: 'All display preferences',
          onSelected: () => onSelected(ReaderMenuAction.settings),
        ),
      ],
    ),
  ];
}
