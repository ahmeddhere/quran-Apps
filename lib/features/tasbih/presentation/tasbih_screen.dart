import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../domain/tasbih_dhikr.dart';
import 'tasbih_provider.dart';
import 'widgets/tasbih_dial.dart';

/// The dhikr counter: pick a phrase, tap the dial to count, watch loops,
/// lifetime total and streak build up. All progress is per-device and
/// offline — see [TasbihRepositoryImpl].
class TasbihScreen extends StatelessWidget {
  const TasbihScreen({super.key});

  static Future<void> show(BuildContext context) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const TasbihScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TasbihProvider>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(FlutterRemix.list_check_2),
          tooltip: context.l10n.tasbihChooseDhikr,
          onPressed: () => _showDhikrListSheet(context, provider),
        ),
        title: Text(context.l10n.tasbihTitle),
        actions: [
          IconButton(
            icon: const Icon(FlutterRemix.settings_3_line),
            tooltip: context.l10n.commonSettings,
            onPressed: () => _showSettingsSheet(context, provider),
          ),
          IconButton(
            icon: const Icon(FlutterRemix.close_line),
            tooltip: context.l10n.commonClose,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: SheetBody(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.lg,
              AppSpacing.xl,
              AppSpacing.xxl,
            ),
            children: [
              Text(
                provider.activeDhikr.nameIn(context),
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _StatColumn(
                    label: context.l10n.tasbihLoops,
                    value: '${provider.loops}',
                  ),
                  _StatColumn(
                    label: context.l10n.tasbihTotalCount,
                    value:
                        '${provider.loops * provider.target + provider.count}',
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _StatPill(
                    icon: FlutterRemix.fire_fill,
                    iconColor: Colors.deepOrange,
                    label: '${provider.streak}',
                    background: Colors.deepOrange.withValues(alpha: 0.12),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  _StatPill(
                    icon: FlutterRemix.trophy_fill,
                    iconColor: scheme.tertiary,
                    label:
                        '${provider.milestoneProgress} / ${TasbihProvider.milestoneStep}',
                    background: scheme.tertiary.withValues(alpha: 0.12),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxl),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _QuickAction(
                    icon: FlutterRemix.refresh_line,
                    label: context.l10n.commonReset,
                    onTap: () => _confirmReset(context, provider),
                  ),
                  _QuickAction(
                    icon: provider.vibrateEnabled
                        ? FlutterRemix.volume_vibrate_line
                        : FlutterRemix.smartphone_line,
                    label: context.l10n.tasbihVibrate,
                    active: provider.vibrateEnabled,
                    onTap: () => provider.setVibrateEnabled(
                      value: !provider.vibrateEnabled,
                    ),
                  ),
                  _QuickAction(
                    icon: provider.soundEnabled
                        ? FlutterRemix.volume_up_line
                        : FlutterRemix.volume_mute_line,
                    label: context.l10n.tasbihSound,
                    active: provider.soundEnabled,
                    onTap: () =>
                        provider.setSoundEnabled(value: !provider.soundEnabled),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxl),
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: provider.presets.length + 1,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    if (index == provider.presets.length) {
                      return _AddDhikrChip(
                        onTap: () => _showAddDhikrDialog(context, provider),
                      );
                    }
                    final dhikr = provider.presets[index];
                    final selected = dhikr.id == provider.activeDhikr.id;
                    return _DhikrChip(
                      label: dhikr.nameIn(context),
                      selected: selected,
                      onTap: () => provider.selectDhikr(dhikr.id),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.xxxl),
              TasbihDial(
                count: provider.count,
                target: provider.target,
                onTap: () => _handleTap(context, provider),
                onLongPress: provider.decrement,
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                context.l10n.tasbihHint,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleTap(BuildContext context, TasbihProvider provider) {
    final loopCompleted = provider.increment();
    if (loopCompleted) {
      unawaited(_celebrateLoop(provider));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.tasbihLoopComplete(
              provider.activeDhikr.nameIn(context),
              provider.target,
            ),
          ),
          duration: const Duration(seconds: 1),
        ),
      );
    } else {
      if (provider.vibrateEnabled) unawaited(HapticFeedback.selectionClick());
      if (provider.soundEnabled) {
        unawaited(SystemSound.play(SystemSoundType.click));
      }
    }
  }

  /// A loop finishing is a bigger moment than an ordinary tap, so it gets a
  /// stronger, unmistakable cue rather than the same single tick every tap
  /// already gives: a heavier vibration pattern and two clicks in quick
  /// succession instead of one.
  Future<void> _celebrateLoop(TasbihProvider provider) async {
    if (provider.vibrateEnabled) {
      unawaited(HapticFeedback.heavyImpact());
      unawaited(HapticFeedback.vibrate());
    }
    if (provider.soundEnabled) {
      await SystemSound.play(SystemSoundType.click);
      await Future.delayed(const Duration(milliseconds: 120));
      await SystemSound.play(SystemSoundType.click);
    }
  }

  Future<void> _confirmReset(
    BuildContext context,
    TasbihProvider provider,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.tasbihResetQuestion),
        content: Text(
          context.l10n.tasbihResetBody(provider.activeDhikr.nameIn(context)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(context.l10n.commonReset),
          ),
        ],
      ),
    );
    if (confirmed ?? false) provider.reset();
  }

  void _showDhikrListSheet(BuildContext context, TasbihProvider provider) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final dhikr in provider.presets)
                ListTile(
                  title: Text(dhikr.nameIn(context)),
                  subtitle: Text(
                    dhikr.translation.isEmpty || _isArabic(context)
                        ? context.l10n.tasbihTarget(dhikr.defaultTarget)
                        : dhikr.translation,
                  ),
                  trailing: dhikr.id == provider.activeDhikr.id
                      ? Icon(
                          FlutterRemix.check_line,
                          color: Theme.of(sheetContext).colorScheme.primary,
                        )
                      : null,
                  onTap: () {
                    provider.selectDhikr(dhikr.id);
                    Navigator.of(sheetContext).pop();
                  },
                ),
              ListTile(
                leading: const Icon(FlutterRemix.add_line),
                title: Text(context.l10n.tasbihAddCustom),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _showAddDhikrDialog(context, provider);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _showSettingsSheet(BuildContext context, TasbihProvider provider) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              0,
              AppSpacing.xl,
              AppSpacing.xl,
            ),
            child: Consumer<TasbihProvider>(
              builder: (context, provider, _) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      provider.activeDhikr.nameIn(context),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(context.l10n.tasbihVibrateOnTap),
                      value: provider.vibrateEnabled,
                      onChanged: (value) =>
                          provider.setVibrateEnabled(value: value),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(context.l10n.tasbihSoundOnTap),
                      value: provider.soundEnabled,
                      onChanged: (value) =>
                          provider.setSoundEnabled(value: value),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      context.l10n.tasbihTargetForDhikr,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(FlutterRemix.subtract_line),
                          onPressed: provider.target > 1
                              ? () => provider.setTarget(provider.target - 1)
                              : null,
                        ),
                        Expanded(
                          child: Text(
                            '${provider.target}',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(FlutterRemix.add_line),
                          onPressed: () =>
                              provider.setTarget(provider.target + 1),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Future<void> _showAddDhikrDialog(
    BuildContext context,
    TasbihProvider provider,
  ) async {
    final transliterationController = TextEditingController();
    final arabicController = TextEditingController();
    final targetController = TextEditingController(text: '33');

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.l10n.tasbihAddCustom),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: transliterationController,
              decoration: InputDecoration(labelText: context.l10n.tasbihPhrase),
              textCapitalization: TextCapitalization.sentences,
            ),
            TextField(
              controller: arabicController,
              decoration: InputDecoration(
                labelText: context.l10n.tasbihArabicOptional,
              ),
              textDirection: TextDirection.rtl,
            ),
            TextField(
              controller: targetController,
              decoration: InputDecoration(
                labelText: context.l10n.tasbihTargetCount,
              ),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(context.l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(context.l10n.commonAdd),
          ),
        ],
      ),
    );

    if (saved ?? false) {
      final label = transliterationController.text.trim();
      if (label.isEmpty) return;
      final target = int.tryParse(targetController.text.trim()) ?? 33;
      await provider.addCustomDhikr(
        transliteration: label,
        arabicText: arabicController.text.trim(),
        target: target < 1 ? 33 : target,
      );
    }
  }
}

bool _isArabic(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar';

extension on TasbihDhikr {
  /// The name this dhikr goes by in the interface language: its Arabic
  /// script in Arabic (falling back to the typed phrase for a custom dhikr
  /// saved without Arabic), the transliteration in Somali and English.
  String nameIn(BuildContext context) =>
      _isArabic(context) && arabicText.isNotEmpty
      ? arabicText
      : transliteration;
}

class _StatColumn extends StatelessWidget {
  final String label;
  final String value;

  const _StatColumn({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          value,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _StatPill extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color background;
  final String label;

  const _StatPill({
    required this.icon,
    required this.iconColor,
    required this.background,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.large,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: AppIconSize.small, color: iconColor),
          const SizedBox(width: AppSpacing.xs),
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: iconColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Material(
          color: active
              ? scheme.primary.withValues(alpha: 0.12)
              : scheme.surfaceContainerHighest,
          shape: const CircleBorder(),
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Icon(
                icon,
                size: AppIconSize.appBar,
                color: active ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _DhikrChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DhikrChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primary : scheme.surface,
      borderRadius: AppRadius.large,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.large,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            borderRadius: AppRadius.large,
            border: Border.all(
              color: selected
                  ? Colors.transparent
                  : scheme.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: selected ? scheme.onPrimary : scheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _AddDhikrChip extends StatelessWidget {
  final VoidCallback onTap;

  const _AddDhikrChip({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      borderRadius: AppRadius.large,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.large,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: AppRadius.large,
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          child: Icon(
            FlutterRemix.add_line,
            size: AppIconSize.listInline,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
