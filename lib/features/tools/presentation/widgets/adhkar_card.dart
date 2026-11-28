import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/accent_tile.dart';
import '../../../../l10n/l10n.dart';
import '../../../adkar/domain/adhkar_routine.dart';
import '../../../adkar/domain/adkar.dart';
import '../../../adkar/presentation/adkar_provider.dart';
import '../../../adkar/presentation/adkar_reader_screen.dart';

/// The Library's Adhkar entry: two cards side by side — Morning and
/// Evening — each opening its list straight into the reader (see
/// [AdhkarRoutine] and `AdkarReaderScreen.dailyAdhkar`).
///
/// The button for the current time of day wears the accent border, the way
/// an active `ToolCard` does, so the card always points at what to say now.
class AdhkarCard extends StatelessWidget {
  const AdhkarCard({super.key});

  @override
  Widget build(BuildContext context) {
    final current = AdhkarRoutine.forTime(DateTime.now());

    return Row(
      children: [
        for (final routine in AdhkarRoutine.values) ...[
          if (routine != AdhkarRoutine.values.first)
            const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _RoutineButton(
              routine: routine,
              highlighted: routine == current,
            ),
          ),
        ],
      ],
    );
  }
}

class _RoutineButton extends StatelessWidget {
  final AdhkarRoutine routine;
  final bool highlighted;

  const _RoutineButton({required this.routine, required this.highlighted});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final category = context.select<AdkarProvider, AdkarCategory?>(
      (provider) => provider.routine(routine),
    );
    final morning = routine == AdhkarRoutine.morning;
    final label = morning ? l10n.adhkarMorning : l10n.adhkarEvening;

    return Semantics(
      button: true,
      label: '$label, ${routine.arabicName}',
      excludeSemantics: true,
      child: Card(
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.medium,
          side: BorderSide(
            color: highlighted ? scheme.primary : scheme.outlineVariant,
            width: highlighted ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('adhkar-${routine.name}'),
          onTap: category == null
              ? null
              : () => unawaited(
                  AdkarReaderScreen.show(
                    context,
                    category: category,
                    dailyAdhkar: true,
                  ),
                ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                AccentTile(
                  // Pre-coloured glyphs, same set and sizing as ToolCard's.
                  child: SvgPicture.asset(
                    'assets/Tools_Icons/SVG/'
                    '${theme.brightness == Brightness.dark ? 'dark' : 'light'}'
                    '/ic_${morning ? 'morning' : 'evening'}_filled.svg',
                    width: AppIconSize.appBar,
                    height: AppIconSize.appBar,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        routine.arabicName,
                        textDirection: TextDirection.rtl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
