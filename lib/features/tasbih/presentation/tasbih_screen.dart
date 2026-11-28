import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../domain/tasbih_period.dart';
import 'tasbih_feedback.dart';
import 'tasbih_provider.dart';
import 'widgets/tasbih_dhikr_picker.dart';
import 'widgets/tasbih_dial.dart';
import 'widgets/tasbih_labels.dart';
import 'widgets/tasbih_step_picker.dart';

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

    final resets = tasbihResetsLabel(
      context,
      provider.period.nextStartAfter(provider.now),
      provider.now,
    );

    return _RefreshOnResume(
      provider: provider,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(context.l10n.tasbihTitle),
          actions: [
            // Reset sits in the top bar so it is always in view, never
            // below the dial where it would need a scroll to reach.
            IconButton(
              icon: const Icon(FlutterRemix.restart_line),
              tooltip: context.l10n.commonReset,
              onPressed: provider.total == 0
                  ? null
                  : () => _confirmReset(context, provider),
            ),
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
            child: LayoutBuilder(
              builder: (context, constraints) {
                final info = _infoChildren(context, provider, resets);
                final dial = TasbihDial(
                  count: provider.count,
                  target: provider.target,
                  onTap: () => _handleTap(context, provider),
                  onLongPress: provider.decrement,
                );
                final hint = Text(
                  context.l10n.tasbihHint,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                );

                // Landscape: a square dial as wide as the screen would be
                // far taller than it, running off-screen so taps fell on
                // the list instead. Give the dial its own pane, sized to
                // the height, beside the scrolling info.
                if (constraints.maxWidth > constraints.maxHeight) {
                  return Row(
                    children: [
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          children: info,
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Column(
                            children: [
                              Expanded(child: Center(child: dial)),
                              const SizedBox(height: AppSpacing.sm),
                              hint,
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xl,
                    AppSpacing.xxxl,
                    AppSpacing.xl,
                    AppSpacing.xxl,
                  ),
                  children: [
                    ...info,
                    const SizedBox(height: AppSpacing.xxxl + AppSpacing.lg),
                    dial,
                    const SizedBox(height: AppSpacing.xxl),
                    hint,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// Everything above the dial: the phrase, its reset schedule, the stats
  /// and the dhikr picker.
  List<Widget> _infoChildren(
    BuildContext context,
    TasbihProvider provider,
    String? resets,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return [
      Text(
        provider.activeDhikr.nameIn(context),
        textAlign: TextAlign.center,
        style: theme.textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w800,
          color: scheme.primary,
        ),
      ),
      if (resets != null) ...[
        const SizedBox(height: AppSpacing.xs),
        Text(
          '${provider.period.label(context)} · $resets',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
      const SizedBox(height: AppSpacing.xxxl),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _StatColumn(
            label: context.l10n.tasbihLoops,
            value: '${provider.loops}',
          ),
          _StatColumn(
            label: context.l10n.tasbihTotalCount,
            value: '${provider.total}',
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.xl),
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
                '${_fmt(context, provider.lifetimeTotal)} / ${_fmt(context, provider.nextMilestone)}',
            background: scheme.tertiary.withValues(alpha: 0.12),
            onTap: () => _showMilestonesSheet(context),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.xxxl + AppSpacing.sm),
      TasbihDhikrField(
        provider: provider,
        onAddCustom: () => _showAddDhikrDialog(context, provider),
      ),
    ];
  }

  void _handleTap(BuildContext context, TasbihProvider provider) {
    final loopCompleted = provider.increment();
    final milestone = provider.lastMilestoneReached;
    if (milestone != null) {
      unawaited(_celebrateLoop(provider));
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.tasbihMilestoneReached(_fmt(context, milestone)),
            ),
            duration: const Duration(seconds: 3),
          ),
        );
    } else if (loopCompleted) {
      unawaited(_celebrateLoop(provider));
    }
  }

  /// A loop finishing is a bigger moment than an ordinary tap, so it gets a
  /// stronger, unmistakable cue rather than the same single tick every tap
  /// already gives: a heavier vibration pattern and two clicks in quick
  /// succession instead of one.
  Future<void> _celebrateLoop(TasbihProvider provider) async {
    if (provider.vibrateEnabled) unawaited(TasbihFeedback.vibrate());
    if (provider.soundEnabled) unawaited(TasbihFeedback.beep());
  }

  /// The trophy badge's detail: lifetime total, progress to the next rung,
  /// and the whole ladder with the rungs already passed ticked off.
  void _showMilestonesSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Consumer<TasbihProvider>(
          builder: (context, provider, _) {
            final theme = Theme.of(context);
            final scheme = theme.colorScheme;
            final next = provider.nextMilestone;
            final total = provider.lifetimeTotal;
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                0,
                AppSpacing.xl,
                AppSpacing.xl,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.tasbihLifetimeTotal,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    _fmt(context, total),
                    style: theme.textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ClipRRect(
                    borderRadius: AppRadius.large,
                    child: LinearProgressIndicator(
                      value: provider.milestoneFraction,
                      minHeight: 10,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    context.l10n.tasbihMilestoneNext(
                      _fmt(context, next - total),
                      _fmt(context, next),
                    ),
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Text(
                    context.l10n.tasbihMilestones,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  for (final m in TasbihProvider.milestones)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        total >= m
                            ? FlutterRemix.trophy_fill
                            : FlutterRemix.lock_line,
                        color: total >= m
                            ? scheme.tertiary
                            : scheme.onSurfaceVariant,
                      ),
                      title: Text(
                        _fmt(context, m),
                        style: TextStyle(
                          fontWeight: total >= m
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      trailing: total >= m
                          ? Icon(FlutterRemix.check_line, color: scheme.primary)
                          : null,
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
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

  /// Settings hold how a tap is felt and heard, and how much a tap adds to
  /// the active dhikr (each dhikr keeps its own). Targets live in each
  /// dhikr's editor and Reset sits on the counter itself.
  void _showSettingsSheet(BuildContext context, TasbihProvider provider) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.xl + MediaQuery.viewInsetsOf(sheetContext).bottom,
            ),
            child: Consumer<TasbihProvider>(
              builder: (context, provider, _) {
                final theme = Theme.of(context);
                final scheme = theme.colorScheme;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.xs,
                        0,
                        AppSpacing.xs,
                        AppSpacing.lg,
                      ),
                      child: Text(
                        context.l10n.commonSettings,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Material(
                      color: scheme.surfaceContainerLowest,
                      borderRadius: AppRadius.large,
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          _SettingSwitch(
                            icon: FlutterRemix.smartphone_line,
                            title: context.l10n.tasbihVibrateOnTap,
                            value: provider.vibrateEnabled,
                            onChanged: (value) =>
                                provider.setVibrateEnabled(value: value),
                          ),
                          Divider(
                            height: 1,
                            indent: AppSpacing.lg + 40 + AppSpacing.md,
                            color: scheme.outlineVariant,
                          ),
                          _SettingSwitch(
                            icon: FlutterRemix.volume_up_line,
                            title: context.l10n.tasbihSoundOnTap,
                            value: provider.soundEnabled,
                            onChanged: (value) =>
                                provider.setSoundEnabled(value: value),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.tasbihCountPerTap,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            provider.activeDhikr.nameIn(context),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            context.l10n.tasbihCountPerTapHint,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TasbihStepPicker(
                      key: ValueKey(provider.activeDhikr.id),
                      value: provider.step,
                      onChanged: (step) =>
                          provider.setStepFor(provider.activeDhikr.id, step),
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
    var period = TasbihPeriod.none;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.l10n.tasbihAddCustom),
        scrollable: true,
        content: StatefulBuilder(
          builder: (context, setDialogState) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: transliterationController,
                decoration: InputDecoration(
                  labelText: context.l10n.tasbihPhrase,
                ),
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
              const SizedBox(height: AppSpacing.lg),
              Text(
                context.l10n.tasbihResetSchedule,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              TasbihPeriodOptions(
                value: period,
                onChanged: (p) => setDialogState(() => period = p),
              ),
            ],
          ),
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
        period: period,
      );
    }
  }
}

String _fmt(BuildContext context, int n) => tasbihFmt(context, n);

/// Re-reads the counter when the app returns to the foreground, so a daily,
/// weekly or monthly reset that fell while the phone slept shows at once.
class _RefreshOnResume extends StatefulWidget {
  final TasbihProvider provider;
  final Widget child;

  const _RefreshOnResume({required this.provider, required this.child});

  @override
  State<_RefreshOnResume> createState() => _RefreshOnResumeState();
}

class _RefreshOnResumeState extends State<_RefreshOnResume> {
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: widget.provider.refresh);
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// One switch in the settings group: an icon in a tinted tile, the label,
/// and the switch — the whole row toggles it.
class _SettingSwitch extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SettingSwitch({
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xs,
      ),
      secondary: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: colors.tint,
          borderRadius: AppRadius.medium,
        ),
        child: Icon(icon, size: AppIconSize.listInline, color: colors.accent),
      ),
      title: Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      value: value,
      onChanged: onChanged,
    );
  }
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
  final VoidCallback? onTap;

  const _StatPill({
    required this.icon,
    required this.iconColor,
    required this.background,
    required this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: AppRadius.large,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.large,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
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
        ),
      ),
    );
  }
}
