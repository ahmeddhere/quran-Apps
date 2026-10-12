import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_transitions.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../quran/presentation/widgets/reader_bottom_nav.dart';
import '../domain/fiqh_level.dart';
import 'fiqh_labels.dart';
import 'fiqh_level_screen.dart';
import 'widgets/fiqh_bottom_nav.dart';
import 'widgets/fiqh_row.dart';

/// The Fiqh al-Shafi'i destination — the curriculum's levels, one card each.
/// Reached from the bottom nav's Fiqh slot; see [ReaderDestination.fiqh].
///
/// Levels → Books: tapping a level opens [FiqhLevelScreen] with that level's
/// books alone, so the stages never mix in one list.
///
/// Structured like `ToolsScreen`/`HadithScreen`: an [AppBar], a body, and the
/// same glass bottom nav riding along so every other destination stays one
/// tap away without first returning to the Mushaf.
class FiqhScreen extends StatelessWidget {
  /// Tapping a destination on the glass bottom nav other than Fiqh itself
  /// — see [ReaderBottomNav] for why the bar rides along onto every screen
  /// it can lead to rather than only living on the Mushaf itself.
  final ValueChanged<ReaderDestination> onSwitchDestination;

  const FiqhScreen({super.key, required this.onSwitchDestination});

  /// The name every `FiqhScreen` route carries, so a level screen's own
  /// bottom nav can `popUntil` back to it.
  static const routeName = '/fiqh';

  /// What every Fiqh screen pops back to — the levels list, or the root if
  /// the levels list is somehow not on the stack.
  static bool isFiqhRoot(Route<dynamic> route) =>
      route.settings.name == routeName || route.isFirst;

  static Future<void> show(
    BuildContext context, {
    required ValueChanged<ReaderDestination> onSwitchDestination,
  }) {
    return Navigator.of(context).push<void>(
      FadeThroughPageRoute(
        settings: const RouteSettings(name: routeName),
        builder: (_) => FiqhScreen(onSwitchDestination: onSwitchDestination),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.fiqhTitle)),
      body: SheetBody(
        child: SafeArea(
          top: false,
          bottom: false,
          child: Stack(
            children: [
              ListView(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.lg,
                  AppSpacing.xl,
                  AppSpacing.lg + ReaderBottomNav.heightOf(context),
                ),
                children: [
                  for (final level in FiqhLevel.all) ...[
                    FiqhRow(
                      number: level.number,
                      title: level.numberLabel(context.l10n),
                      subtitle: level.name(context.l10n),
                      onTap: () => FiqhLevelScreen.show(
                        context,
                        level: level,
                        onSwitchDestination: onSwitchDestination,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ],
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: FiqhBottomNav(onSwitchDestination: onSwitchDestination),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
