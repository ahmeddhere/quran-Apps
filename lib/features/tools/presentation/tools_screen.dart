import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_transitions.dart';
import '../../../core/widgets/coming_soon_view.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../fiqh/presentation/fiqh_screen.dart';
import '../../quran/presentation/widgets/reader_bottom_nav.dart';
import 'widgets/daily_reminder_card.dart';
import 'widgets/tool_card.dart';

/// Maktabada (the Library) — the bottom nav's [ReaderDestination.tools]
/// destination. One compact row of three entries — Duruus (lessons),
/// Muxaadaraat (lectures) and Fiqh al-Shafi'i (see `FiqhScreen`) — then
/// Thaakiratal Yowm, the day's hadith or dua (see [DailyReminderCard]). The tools
/// themselves have their own bottom-nav slot, [ReaderDestination.adawaat].
class ToolsScreen extends StatelessWidget {
  final int currentPage;

  /// The reader's continuous scrolling Translation Mode and the callback
  /// that flips it — not surfaced as a card here at all, but still accepted
  /// so the reader's wiring into this screen doesn't have to change.
  final bool translationActive;
  final VoidCallback onToggleTranslation;

  /// The reader's Subac (memorisation) state and toggle — no longer
  /// surfaced as a card here, but still accepted so the reader's wiring
  /// into this screen doesn't have to change.
  final bool memorizeActive;
  final VoidCallback onToggleMemorize;

  /// Tapping a destination on the glass bottom nav other than the one this
  /// screen already is — see [ReaderBottomNav] in `reader_bottom_nav.dart`
  /// for why the bar rides along onto every screen it can lead to rather
  /// than only living on the Mushaf itself.
  final ValueChanged<ReaderDestination> onSwitchDestination;

  const ToolsScreen({
    super.key,
    required this.currentPage,
    required this.translationActive,
    required this.onToggleTranslation,
    required this.memorizeActive,
    required this.onToggleMemorize,
    required this.onSwitchDestination,
  });

  /// The reminder card's tallest; a longer reminder scrolls inside the card.
  static const double _reminderMaxHeight = 320;

  /// Opens the screen and resolves to the page the reader should turn to, or
  /// null if it was closed without choosing one.
  static Future<int?> show(
    BuildContext context, {
    required int currentPage,
    required bool translationActive,
    required VoidCallback onToggleTranslation,
    required bool memorizeActive,
    required VoidCallback onToggleMemorize,
    required ValueChanged<ReaderDestination> onSwitchDestination,
  }) {
    return Navigator.of(context).push<int>(
      FadeThroughPageRoute(
        builder: (_) => ToolsScreen(
          currentPage: currentPage,
          translationActive: translationActive,
          onToggleTranslation: onToggleTranslation,
          memorizeActive: memorizeActive,
          onToggleMemorize: onToggleMemorize,
          onSwitchDestination: onSwitchDestination,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.libraryTitle)),
      // Left/right only — top is already the AppBar's own safe area, and the
      // column's own bottom padding below already folds in the system's
      // bottom inset (see [ReaderBottomNav.heightOf]); a bottom SafeArea here
      // would pad for that inset a second time.
      body: SheetBody(
        child: SafeArea(
          top: false,
          bottom: false,
          child: Stack(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.lg,
                  AppSpacing.xl,
                  AppSpacing.lg + ReaderBottomNav.heightOf(context),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: EdgeInsets.zero,
                      crossAxisSpacing: AppSpacing.sm,
                      // The Adawaat grid's own proportions, so the cards
                      // read as the same kind of entry on both screens.
                      childAspectRatio: 0.9,
                      children: [
                        ToolCard(
                          svgName: 'ic_lessons_filled',
                          label: l10n.libraryLessons,
                          onTap: () => _ComingSoonScreen.show(
                            context,
                            icon: FlutterRemix.book_read_line,
                            title: l10n.libraryLessons,
                          ),
                        ),
                        ToolCard(
                          svgName: 'ic_lectures_filled',
                          label: l10n.libraryLectures,
                          onTap: () => _ComingSoonScreen.show(
                            context,
                            icon: FlutterRemix.mic_line,
                            title: l10n.libraryLectures,
                          ),
                        ),
                        ToolCard(
                          svgName: 'ic_fiqh_filled',
                          label: l10n.fiqhNavLabel,
                          onTap: () => FiqhScreen.show(
                            context,
                            onSwitchDestination: onSwitchDestination,
                          ),
                        ),
                      ],
                    ),
                    SectionHeader(
                      l10n.dailyReminderTitle,
                      padding: const EdgeInsetsDirectional.only(
                        top: AppSpacing.xl,
                        bottom: AppSpacing.md,
                      ),
                    ),
                    // Takes what height is left, up to its own cap; a
                    // longer reminder scrolls inside the card.
                    Flexible(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxHeight: _reminderMaxHeight,
                        ),
                        child: DailyReminderCard(
                          onSwitchDestination: onSwitchDestination,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: ReaderBottomNav(
                  visible: true,
                  selected: ReaderDestination.tools,
                  onSelected: (destination) {
                    if (destination == ReaderDestination.tools) return;
                    if (destination == ReaderDestination.quran) {
                      Navigator.of(context).pop();
                      return;
                    }
                    onSwitchDestination(destination);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Duruus and Muxaadaraat already have their slot in the Library but no
/// content behind them yet — the app's usual "not yet" placeholder (see
/// [ComingSoonView]) rather than a dead tap.
class _ComingSoonScreen extends StatelessWidget {
  final IconData icon;
  final String title;

  const _ComingSoonScreen({required this.icon, required this.title});

  static Future<void> show(
    BuildContext context, {
    required IconData icon,
    required String title,
  }) {
    return Navigator.of(context).push(
      FadeThroughPageRoute(
        builder: (_) => _ComingSoonScreen(icon: icon, title: title),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SheetBody(
        child: ComingSoonView(icon: icon, title: title),
      ),
    );
  }
}
