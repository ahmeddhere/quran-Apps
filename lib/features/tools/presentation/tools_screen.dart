import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/accent_tile.dart';
import '../../audio/presentation/audio_manager_screen.dart';
import '../../bookmarks/presentation/bookmarks_screen.dart';
import '../../quran/presentation/quran_search_screen.dart';
import '../../quran/presentation/widgets/page_picker_sheet.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../settings/presentation/theme_provider.dart';

/// Every tool the app offers, gathered onto one page — the bottom sheet menu's
/// "Bookmarks" row used to be the only door onto a saved page; this is the one
/// door onto everything else the reader can reach too.
///
/// Rows that lead to a page (Bookmarks, Search, Go to Page) pop this screen
/// with that page number, the same way [BookmarksScreen] pops with one — so
/// the reader underneath turns to it instead of a second reader stacking on
/// top. Rows that don't (Reciters, Settings, Dark Mode) simply run and leave
/// this screen open behind them.
class ToolsScreen extends StatelessWidget {
  final int currentPage;

  const ToolsScreen({super.key, required this.currentPage});

  /// Opens the screen and resolves to the page the reader should turn to, or
  /// null if it was closed without choosing one.
  static Future<int?> show(BuildContext context, {required int currentPage}) {
    return Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => ToolsScreen(currentPage: currentPage),
      ),
    );
  }

  Future<void> _openBookmarks(BuildContext context) async {
    final page = await BookmarksScreen.show(context);
    if (page != null && context.mounted) Navigator.of(context).pop(page);
  }

  Future<void> _openSearch(BuildContext context) async {
    final page = await QuranSearchScreen.show(context);
    if (page != null && context.mounted) Navigator.of(context).pop(page);
  }

  Future<void> _openGoToPage(BuildContext context) async {
    final page = await PagePickerSheet.show(context, currentPage: currentPage);
    if (page != null && context.mounted) Navigator.of(context).pop(page);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('Tools')),
      body: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.lg,
        ),
        children: [
          _ToolTile(
            icon: FlutterRemix.bookmark_3_line,
            label: 'Bookmarks & Tags',
            description: 'Return to a page or tagged ayah you saved',
            onTap: () => _openBookmarks(context),
          ),
          const SizedBox(height: AppSpacing.sm),
          _ToolTile(
            icon: FlutterRemix.search_line,
            label: 'Search',
            description: 'Find a verse anywhere in the Mushaf',
            onTap: () => _openSearch(context),
          ),
          const SizedBox(height: AppSpacing.sm),
          _ToolTile(
            icon: FlutterRemix.book_2_line,
            label: 'Go to Page',
            description: 'Jump to a page, surah or verse',
            onTap: () => _openGoToPage(context),
          ),
          const SizedBox(height: AppSpacing.sm),
          _ToolTile(
            icon: FlutterRemix.headphone_line,
            label: 'Reciters & Audio',
            description: 'Manage reciters and downloaded recitation',
            onTap: () => AudioManagerScreen.show(context),
          ),
          const SizedBox(height: AppSpacing.sm),
          _ToolTile(
            icon: isDark ? FlutterRemix.moon_line : FlutterRemix.sun_line,
            label: 'Dark Mode',
            description: 'Invert the page for low light',
            toggled: isDark,
            onTap: () => context.read<ThemeProvider>().toggleDarkMode(context),
          ),
          const SizedBox(height: AppSpacing.sm),
          _ToolTile(
            icon: FlutterRemix.settings_3_line,
            label: 'Settings',
            description: 'All display preferences',
            onTap: () => SettingsScreen.show(context),
          ),
        ],
      ),
    );
  }
}

class _ToolTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String description;
  final VoidCallback onTap;
  final bool? toggled;

  const _ToolTile({
    required this.icon,
    required this.label,
    required this.description,
    required this.onTap,
    this.toggled,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isOn = toggled == true;

    return Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
      borderRadius: AppRadius.medium,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.medium,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              AccentTile(child: Icon(icon, size: 20, color: scheme.primary)),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: isOn ? scheme.primary : scheme.onSurface,
                        fontWeight: isOn ? FontWeight.w600 : FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      description,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              if (toggled != null)
                Switch(value: toggled!, onChanged: (_) => onTap())
              else
                Icon(
                  FlutterRemix.arrow_right_s_line,
                  size: 18,
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
