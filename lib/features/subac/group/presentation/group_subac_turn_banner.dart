import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Whose turn it is and on which ayah — filled when it is this phone's turn,
/// a quiet wash when someone else is reciting.
class GroupSubacTurnBanner extends StatelessWidget {
  /// "Your turn" or "Cali's turn".
  final String turn;

  /// The ayah being recited, e.g. "Al-Mulk, ayah 3".
  final String ayah;

  final bool isMine;

  const GroupSubacTurnBanner({
    super.key,
    required this.turn,
    required this.ayah,
    required this.isMine,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    final background = isMine ? colors.actionFill : colors.tint;
    final ink = isMine ? colors.onActionFill : theme.colorScheme.onSurface;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(turn, style: theme.textTheme.titleLarge?.copyWith(color: ink)),
            const SizedBox(height: 4),
            Text(ayah, style: theme.textTheme.bodyMedium?.copyWith(color: ink)),
          ],
        ),
      ),
    );
  }
}
