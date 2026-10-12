import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../domain/hadith.dart';
import '../hadith_takhrij.dart';

/// One row of `HadithListScreen` — this chapter's hadiths, each carrying an
/// Arabic label ("حديث رقم N", the same number `hadith.reference` cites as
/// "Sahih al-Bukhari N") so the list reads Arabic-first the same way the
/// rest of the reader does. `HadithListTile` (English reference, "Narrated
/// X") is what the mixed Arabic/English search screen still uses — this is
/// its own, purely-Arabic sibling rather than a shared widget bent to fit
/// two different screens.
class HadithChapterListTile extends StatelessWidget {
  final Hadith hadith;
  final VoidCallback onTap;

  const HadithChapterListTile({
    super.key,
    required this.hadith,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              hadithNumberLine(hadith) ?? hadith.reference,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              hadith.arabicText,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
