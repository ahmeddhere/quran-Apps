import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/accent_tile.dart';
import '../../../../core/widgets/status_pill.dart';
import '../../../../l10n/l10n.dart';

/// A single quick-action card: the app's [AccentTile] over a label, on a
/// card that lifts off the page, with a small [StatusPill] in the corner
/// marking an active toggle. Shared by the Library's own row (Duruus,
/// Muxaadaraat, Adawaat — see `ToolsScreen`) and the Adawaat grid (see
/// `AdawaatScreen`), so both read as the same kind of entry.
///
/// Every card wears the same accent. The grid used to give each tool its own
/// scheme colour, which only told the reader that four tools were different
/// from one another — something their icons and names already say.
class ToolCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const ToolCard({
    super.key,
    required this.icon,
    required this.label,
    this.active = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.medium,
        side: BorderSide(
          color: active ? scheme.primary : scheme.outlineVariant,
          width: active ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Stack(
            children: [
              Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AccentTile(
                      child: Icon(
                        icon,
                        size: AppIconSize.listInline,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                  ],
                ),
              ),
              if (active)
                PositionedDirectional(
                  top: 0,
                  end: 0,
                  child: StatusPill(
                    label: context.l10n.toolsOn,
                    tone: StatusTone.primary,
                    filled: true,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
