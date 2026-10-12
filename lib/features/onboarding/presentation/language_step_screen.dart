import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/l10n.dart';
import '../../../l10n/somali_fallback_localizations.dart';
import '../../settings/domain/app_language.dart';
import '../../settings/presentation/locale_provider.dart';
import 'onboarding_scaffold.dart';

/// First-launch step 2: pick the interface language. Nothing is saved until
/// Continue; the screen's own wording (and direction) follows the highlighted
/// language so the choice previews itself.
class LanguageStepScreen extends StatefulWidget {
  const LanguageStepScreen({super.key});

  @override
  State<LanguageStepScreen> createState() => _LanguageStepScreenState();
}

class _LanguageStepScreenState extends State<LanguageStepScreen> {
  AppLanguage? _selected;

  AppLanguage get _current =>
      _selected ??
      AppLanguage.fromCode(Localizations.localeOf(context).languageCode) ??
      AppLanguage.english;

  @override
  Widget build(BuildContext context) {
    final current = _current;
    return Localizations.override(
      context: context,
      locale: Locale(current.code),
      delegates: somaliFallbackDelegates,
      child: Builder(
        builder: (context) {
          final l10n = context.l10n;
          return OnboardingScaffold(
            icon: FlutterRemix.translate_2,
            title: l10n.onboardingLanguageTitle,
            subtitle: l10n.onboardingLanguageSubtitle,
            body: Column(
              children: [
                for (final language in AppLanguage.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: _LanguageOption(
                      language: language,
                      selected: language == current,
                      onTap: () => setState(() => _selected = language),
                    ),
                  ),
              ],
            ),
            footer: FilledButton(
              key: const ValueKey('language-continue'),
              onPressed: () =>
                  context.read<LocaleProvider>().setLanguage(current),
              child: Text(l10n.onboardingContinue),
            ),
          );
        },
      ),
    );
  }
}

class _LanguageOption extends StatelessWidget {
  final AppLanguage language;
  final bool selected;
  final VoidCallback onTap;

  const _LanguageOption({
    required this.language,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    final duration = AppMotion.duration(context, AppMotion.fast);

    return PressScale(
      child: Semantics(
        button: true,
        selected: selected,
        child: AnimatedContainer(
          key: ValueKey('language-${language.code}'),
          duration: duration,
          curve: AppMotion.enter,
          decoration: BoxDecoration(
            // The card, one step lighter than the sheet; the selected one
            // takes the system's tint wash and an accent outline.
            color: selected ? colors.tint : scheme.surfaceContainerLowest,
            borderRadius: AppRadius.medium,
            border: Border.all(
              color: selected ? colors.accent : scheme.outlineVariant,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: AppRadius.medium,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSizes.minTapTarget + AppSpacing.lg,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        language.nativeName,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(color: scheme.onSurface),
                      ),
                    ),
                    AnimatedOpacity(
                      duration: duration,
                      opacity: selected ? 1 : 0,
                      child: Icon(
                        FlutterRemix.check_line,
                        color: colors.accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
