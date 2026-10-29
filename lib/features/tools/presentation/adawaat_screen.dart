import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_transitions.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../adkar/presentation/adkar_categories_screen.dart';
import '../../hijri_calendar/presentation/hijri_calendar_screen.dart';
import '../../qibla/presentation/qibla_screen.dart';
import '../../subac/group/presentation/group_subac_start_screen.dart';
import '../../subac/group/presentation/group_subac_strings.dart';
import '../../tasbih/presentation/tasbih_screen.dart';
import 'widgets/tool_card.dart';

/// Adawaat — the reader's standalone tools: Tasbih, Adkar (Hisnul Muslim),
/// the Hijri calendar, Qibla direction and group Subac. Reached from the Library's
/// Adawaat card (see `ToolsScreen`), which is where this grid used to sit
/// directly.
///
/// Translation is deliberately not one of these cards: it is reached only
/// from an ayah's long-press menu (Tarjuma) — see [AyahTranslationScreen].
class AdawaatScreen extends StatelessWidget {
  const AdawaatScreen({super.key});

  static Future<void> show(BuildContext context) {
    return Navigator.of(
      context,
    ).push(FadeThroughPageRoute(builder: (_) => const AdawaatScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.libraryTools)),
      body: SheetBody(
        child: SafeArea(
          top: false,
          bottom: false,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.lg,
              AppSpacing.xl,
              AppSpacing.lg + bottomInset,
            ),
            children: [
              SectionHeader(
                context.l10n.toolsQuickActions,
                padding: const EdgeInsetsDirectional.only(
                  bottom: AppSpacing.md,
                ),
              ),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                childAspectRatio: 0.9,
                children: [
                  ToolCard(
                    icon: FlutterRemix.checkbox_blank_circle_line,
                    label: context.l10n.tasbihTitle,
                    onTap: () => TasbihScreen.show(context),
                  ),
                  ToolCard(
                    icon: FlutterRemix.book_2_line,
                    label: context.l10n.adkarTitle,
                    onTap: () => AdkarCategoriesScreen.show(context),
                  ),
                  // Hisnul Muslim and Tasbih are deliberately not repeated
                  // here: they are already this grid's Adkar and Tasbih
                  // cards above. The Hijri Calendar and Qibla cards below
                  // open their own real screens.
                  ToolCard(
                    icon: FlutterRemix.calendar_2_line,
                    label: context.l10n.calendarTitle,
                    onTap: () => HijriCalendarScreen.show(context),
                  ),
                  ToolCard(
                    icon: FlutterRemix.compass_3_line,
                    label: context.l10n.qiblaLabel,
                    onTap: () => QiblaScreen.show(context),
                  ),
                  ToolCard(
                    icon: FlutterRemix.group_line,
                    label: GroupSubacStrings.of(context).title,
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => const GroupSubacStartScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
