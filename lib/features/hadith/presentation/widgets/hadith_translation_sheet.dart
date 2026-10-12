import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/hadith.dart';

/// The sheet the long-press menu's Translate tile opens: the hadith's own
/// bundled English translation — sourced once from sunnah.com at build time
/// (see `Hadith.translationText`), not a per-language edition picker like
/// Quran's QuranEnc integration. Fully offline, since the text already
/// ships inside `assets/hadith.db`; no other language is bundled today.
Future<void> showHadithTranslationSheet(BuildContext context, Hadith hadith) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _HadithTranslationSheet(hadith: hadith),
    sheetAnimationStyle: AnimationStyle(
      duration: AppMotion.duration(context, AppMotion.slow),
      reverseDuration: AppMotion.duration(context, AppMotion.standard),
      curve: AppMotion.enter,
      reverseCurve: AppMotion.exit,
    ),
  );
}

class _HadithTranslationSheet extends StatelessWidget {
  final Hadith hadith;

  const _HadithTranslationSheet({required this.hadith});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final translation = hadith.translationText;

    return SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset + AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.lg,
                AppSpacing.xl,
                AppSpacing.sm,
              ),
              child: Text(
                context.l10n.commonTranslation,
                style: theme.textTheme.titleMedium,
              ),
            ),
            if (translation == null)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl,
                  vertical: AppSpacing.lg,
                ),
                child: EmptyState(
                  icon: Icons.translate_outlined,
                  title: context.l10n.hadithNoTranslation,
                  subtitle: context.l10n.hadithNoTranslationBody,
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl,
                  vertical: AppSpacing.sm,
                ),
                child: SingleChildScrollView(
                  child: Text(
                    translation,
                    textDirection: TextDirection.ltr,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurface,
                      height: 1.6,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
