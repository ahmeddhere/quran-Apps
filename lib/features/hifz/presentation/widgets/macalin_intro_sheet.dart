import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';

const String _seenKey = 'macalin_intro_seen';

/// Shows "How Macalin works" the first time a reader starts a lesson, and
/// never again: three steps, in big plain words, and a "Got it". Resolves
/// when the sheet closes (or at once if it has been seen).
///
/// A reader who has never used a feature like this can understand it from
/// this alone, without a manual — and a returning reader never sees it.
Future<void> showMacalinIntroOnce(BuildContext context) async {
  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_seenKey) ?? false) return;
  } catch (e) {
    // Without storage the sheet would show every time; skip it rather than
    // nag.
    debugPrint('Macalin: intro flag unavailable: $e');
    return;
  }
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const MacalinIntroSheet(),
  );
  await prefs.setBool(_seenKey, true);
}

class MacalinIntroSheet extends StatelessWidget {
  const MacalinIntroSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.sm, AppSpacing.xl, AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.macalinIntroTitle,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            _Step(
              background: scheme.primaryContainer,
              foreground: scheme.onPrimaryContainer,
              icon: FlutterRemix.headphone_line,
              title: l10n.macalinListen,
              body: Text(l10n.macalinIntroListenBody),
            ),
            const SizedBox(height: AppSpacing.lg),
            _Step(
              background: scheme.errorContainer,
              foreground: scheme.onErrorContainer,
              icon: FlutterRemix.mic_line,
              title: l10n.macalinIntroSayTitle,
              body: Text(l10n.macalinIntroSayBody),
            ),
            const SizedBox(height: AppSpacing.lg),
            _Step(
              background: colors.successContainer,
              foreground: colors.onSuccessContainer,
              icon: FlutterRemix.mark_pen_line,
              title: l10n.macalinIntroSeeTitle,
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.macalinIntroSeeBody),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.lg,
                    runSpacing: AppSpacing.xs,
                    children: [
                      MacalinLegendDot(color: colors.success, label: l10n.macalinLegendRight),
                      MacalinLegendDot(color: colors.warning, label: l10n.macalinLegendAlmost),
                      MacalinLegendDot(color: scheme.error, label: l10n.macalinLegendPractice),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.macalinGotIt),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  final Color background;
  final Color foreground;
  final IconData icon;
  final String title;
  final Widget body;

  const _Step({
    required this.background,
    required this.foreground,
    required this.icon,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(color: background, shape: BoxShape.circle),
          child: Icon(icon, color: foreground, size: 28),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              DefaultTextStyle.merge(
                style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                child: body,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A coloured dot and its word, so a colour is never the only clue.
class MacalinLegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const MacalinLegendDot({super.key, required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
  }
}
