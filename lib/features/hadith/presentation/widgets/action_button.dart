import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_tokens.dart';
import '../hadith_reader_colors.dart';

/// One full-width, brown, rounded row of [HadithBottomSheet] — a
/// right-aligned label with an icon at its leading (screen-left in RTL)
/// edge, matching the reference design's menu buttons.
class ActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const ActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  void _select() {
    HapticFeedback.selectionClick();
    onTap();
  }

  @override
  Widget build(BuildContext context) {
    final colors = HadithReaderColors.of(context);

    return Material(
      color: colors.buttonFill,
      borderRadius: AppRadius.medium,
      child: InkWell(
        onTap: _select,
        borderRadius: AppRadius.medium,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  // A localized label: reads in the ambient (interface)
                  // direction, not pinned right-to-left.
                  textAlign: TextAlign.start,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: colors.onButtonFill,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Icon(icon, color: colors.onButtonFill, size: AppIconSize.appBar),
            ],
          ),
        ),
      ),
    );
  }
}
