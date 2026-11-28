import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_transitions.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../activity/presentation/activity_report_screen.dart';
import '../../adkar/presentation/adkar_categories_screen.dart';
import '../../hijri_calendar/presentation/hijri_calendar_screen.dart';
import '../../prayer_times/presentation/prayer_times_screen.dart';
import '../../qibla/presentation/qibla_screen.dart';
import '../../quran/presentation/widgets/reader_bottom_nav.dart';
import '../../tasbih/presentation/tasbih_screen.dart';
import 'widgets/adhkar_card.dart';
import 'widgets/tool_card.dart';

/// Adawaat — the reader's standalone tools, one card each: Tasbih, Adkar
/// (Hisnul Muslim), the Hijri calendar, Prayer Times (Awqaat as-Salaat),
/// Qibla direction and, last, the
/// Activity Report, then the Adhkar card's
/// Morning and Evening lists (see [AdhkarCard]). The bottom nav's own Tools
/// destination, [ReaderDestination.adawaat]. Thaakiratal Yowm (the day's
/// reminder) lives in the Library, see `ToolsScreen`.
///
/// Translation is deliberately not one of these cards: it is reached only
/// from an ayah's long-press menu (Tarjuma) — see [AyahTranslationScreen].
class AdawaatScreen extends StatelessWidget {
  /// Where the bottom nav sends the reader.
  final ValueChanged<ReaderDestination> onSwitchDestination;

  const AdawaatScreen({super.key, required this.onSwitchDestination});

  static Future<void> show(
    BuildContext context, {
    required ValueChanged<ReaderDestination> onSwitchDestination,
  }) {
    return Navigator.of(context).push(
      FadeThroughPageRoute(
        builder: (_) => AdawaatScreen(onSwitchDestination: onSwitchDestination),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.libraryTools)),
      body: SheetBody(
        child: SafeArea(
          top: false,
          bottom: false,
          child: Stack(
            children: [
              _content(context),
              Align(
                alignment: Alignment.bottomCenter,
                child: ReaderBottomNav(
                  visible: true,
                  selected: ReaderDestination.adawaat,
                  onSelected: (destination) {
                    if (destination == ReaderDestination.adawaat) return;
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

  Widget _content(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg + ReaderBottomNav.heightOf(context),
      ),
      children: [
        SectionHeader(
          context.l10n.toolsQuickActions,
          padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.md),
        ),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          // Without this the grid pads itself for the system's bottom inset,
          // leaving a gap above the Adhkar cards.
          padding: EdgeInsets.zero,
          mainAxisSpacing: AppSpacing.sm,
          crossAxisSpacing: AppSpacing.sm,
          childAspectRatio: 0.9,
          children: [
            ToolCard(
              svgName: 'ic_tasbih_filled',
              label: context.l10n.tasbihTitle,
              onTap: () => TasbihScreen.show(context),
            ),
            ToolCard(
              svgName: 'ic_adkar_filled',
              label: context.l10n.adkarTitle,
              onTap: () => AdkarCategoriesScreen.show(context),
            ),
            // Hisnul Muslim and Tasbih are deliberately not repeated
            // here: they are already this grid's Adkar and Tasbih
            // cards above. The Hijri Calendar and Qibla cards below
            // open their own real screens.
            ToolCard(
              svgName: 'ic_hijri_calendar_filled',
              label: context.l10n.calendarTitle,
              onTap: () => HijriCalendarScreen.show(context),
            ),
            ToolCard(
              svgName: 'ic_prayer_times_filled',
              label: context.l10n.prayerTimesTitle,
              onTap: () => PrayerTimesScreen.show(context),
            ),
            ToolCard(
              svgName: 'ic_qibla_filled',
              label: context.l10n.qiblaLabel,
              onTap: () => QiblaScreen.show(context),
            ),
            ToolCard(
              svgName: 'ic_activity_filled',
              label: context.l10n.toolsReport,
              onTap: () => ActivityReportScreen.show(context),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        const AdhkarCard(),
      ],
    );
  }
}
