import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/l10n.dart';
import '../../hifz/presentation/widgets/hifz_word_marks.dart'
    show macalinYellow;
import '../../settings/data/app_settings.dart';

/// Opens "How Subac AI works": the rules of a listened session, one icon and
/// one short sentence each, then "Got it".
Future<void> showSubacRules(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _SubacRulesSheet(),
  );
}

/// Shows the rules the first time Subac AI starts, and never again unless the
/// reader opens them from Settings. A no-op when the reader has switched AI
/// listening off — then Subac works as it always has.
Future<void> showSubacRulesFirstTime(
  BuildContext context,
  AppSettings settings,
) async {
  if (!settings.getSubacAiListening() || settings.getSubacRulesSeen()) return;
  await settings.setSubacRulesSeen();
  if (!context.mounted) return;
  await showSubacRules(context);
}

class _SubacRulesSheet extends StatelessWidget {
  const _SubacRulesSheet();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);

    final rules = <(Widget, String)>[
      (
        _Dot(
          background: scheme.primaryContainer,
          child: Icon(
            FlutterRemix.headphone_line,
            color: scheme.onPrimaryContainer,
          ),
        ),
        l10n.subacRuleListen,
      ),
      (
        _Dot(
          background: scheme.error,
          child: Icon(FlutterRemix.mic_fill, color: scheme.onError),
        ),
        l10n.subacRuleRecite,
      ),
      (
        _Dot(
          background: colors.success.withValues(alpha: 0.35),
          child: Icon(FlutterRemix.check_line, color: colors.success),
        ),
        l10n.subacRuleRight,
      ),
      (
        _Dot(
          background: scheme.error.withValues(alpha: 0.30),
          child: Icon(FlutterRemix.eye_off_line, color: scheme.error),
        ),
        l10n.subacRuleWrong,
      ),
      (
        _Dot(
          background: macalinYellow.withValues(alpha: 0.35),
          child: const Icon(FlutterRemix.restart_line, color: macalinYellow),
        ),
        l10n.subacRuleAgain,
      ),
      (
        _Dot(
          background: scheme.surfaceContainerHighest,
          child: Icon(
            FlutterRemix.lightbulb_line,
            color: scheme.onSurfaceVariant,
          ),
        ),
        l10n.subacRuleHint,
      ),
    ];

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xxl,
          0,
          AppSpacing.xxl,
          AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.subacRulesTitle,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            for (final (icon, text) in rules)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: Row(
                  children: [
                    icon,
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(text, style: theme.textTheme.bodyLarge),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.subacRulesGotIt),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A round, tinted place for one rule's icon.
class _Dot extends StatelessWidget {
  final Color background;
  final Widget child;

  const _Dot({required this.background, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: IconTheme.merge(data: const IconThemeData(size: 22), child: child),
    );
  }
}
