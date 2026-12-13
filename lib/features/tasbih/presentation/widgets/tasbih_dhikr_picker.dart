import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/tasbih_dhikr.dart';
import '../../domain/tasbih_period.dart';
import '../tasbih_provider.dart';
import 'tasbih_beads.dart';
import 'tasbih_labels.dart';
import 'tasbih_step_picker.dart';

/// The closed picker on the main page: the active dhikr, its progress
/// toward its target, and a chevron. Tapping it opens every dhikr.
class TasbihDhikrField extends StatelessWidget {
  final TasbihProvider provider;
  final VoidCallback onAddCustom;

  const TasbihDhikrField({
    super.key,
    required this.provider,
    required this.onAddCustom,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final progress = provider.progressFor(provider.activeDhikr);
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.large,
        side: BorderSide(color: scheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showTasbihPicker(context, onAddCustom: onAddCustom),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  provider.activeDhikr.nameIn(context),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '${tasbihFmt(context, progress.count)} / '
                '${tasbihFmt(context, progress.target)}',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(FlutterRemix.arrow_down_s_line, color: scheme.primary),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the list of every dhikr with its progress and target.
Future<void> showTasbihPicker(
  BuildContext context, {
  required VoidCallback onAddCustom,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => _PickerSheet(
      onAddCustom: () {
        Navigator.of(sheetContext).pop();
        onAddCustom();
      },
    ),
  );
}

class _PickerSheet extends StatelessWidget {
  final VoidCallback onAddCustom;

  const _PickerSheet({required this.onAddCustom});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TasbihProvider>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final activeId = provider.activeDhikr.id;
    // Not started first, then started but short of target, then target
    // reached (or passed). Stable within each group: saved order kept.
    final ordered = [
      for (final rank in const [0, 1, 2])
        ...provider.presets.where(
          (d) => _progressRank(provider.progressFor(d)) == rank,
        ),
    ];

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              0,
              AppSpacing.xl,
              AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.tasbihMyAdhkar,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  context.l10n.tasbihPickerHint,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                for (final dhikr in ordered) ...[
                  _DhikrCard(
                    dhikr: dhikr,
                    progress: provider.progressFor(dhikr),
                    isActive: dhikr.id == activeId,
                    onSelect: () {
                      provider.selectDhikr(dhikr.id);
                      Navigator.of(context).pop();
                    },
                    onEdit: () => showTasbihEditSheet(context, dhikr),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                _AddCard(onTap: onAddCustom),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Where a dhikr sits in the picker: 0 not started, 1 under way,
/// 2 target reached — a count past the target still ranks 2.
int _progressRank(TasbihProgress p) {
  if (p.isComplete || (p.target > 0 && p.count >= p.target)) return 2;
  if (p.count > 0 || p.total > 0) return 1;
  return 0;
}

/// One dhikr: a miniature of the counter's bead dial with the count inside,
/// the name (and its Arabic on its own line when the interface is not
/// Arabic), then the target and schedule. The dhikr being counted is the
/// one card set in navy, so it is found at a glance.
class _DhikrCard extends StatelessWidget {
  final TasbihDhikr dhikr;
  final TasbihProgress progress;
  final bool isActive;
  final VoidCallback onSelect;
  final VoidCallback onEdit;

  const _DhikrCard({
    required this.dhikr,
    required this.progress,
    required this.isActive,
    required this.onSelect,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final isArabicUi = Localizations.localeOf(context).languageCode == 'ar';
    final showArabic = !isArabicUi && dhikr.arabicText.isNotEmpty;

    final background = isActive
        ? colors.actionFill
        : scheme.surfaceContainerLowest;
    final ink = isActive ? colors.onActionFill : scheme.onSurface;
    final muted = isActive
        ? colors.onActionFill.withValues(alpha: 0.75)
        : scheme.onSurfaceVariant;

    final details = <String>[
      context.l10n.tasbihOfTarget(progress.target),
      if (progress.period != TasbihPeriod.none) progress.period.label(context),
      if (progress.loops > 0) context.l10n.tasbihDoneTimes(progress.loops),
    ];

    return Semantics(
      selected: isActive,
      onLongPressHint: context.l10n.tasbihEditDhikr,
      child: Material(
        color: background,
        borderRadius: AppRadius.large,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onSelect,
          onLongPress: () {
            HapticFeedback.mediumImpact();
            onEdit();
          },
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                TasbihMiniDial(
                  fraction: progress.cycleFraction,
                  label: tasbihFmt(context, progress.count),
                  fillColor: isActive ? colors.onActionFill : colors.actionFill,
                  emptyColor: isActive
                      ? colors.onActionFill.withValues(alpha: 0.28)
                      : scheme.outlineVariant,
                  labelStyle: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dhikr.nameIn(context),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: ink,
                          height: 1.25,
                        ),
                      ),
                      if (showArabic)
                        Text(
                          dhikr.arabicText,
                          textDirection: TextDirection.rtl,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: muted,
                            height: 1.4,
                          ),
                        ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        details.join('  ·  '),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isActive) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Icon(
                    FlutterRemix.checkbox_circle_fill,
                    color: colors.onActionFill,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The last card in the list: an outline the same shape as a dhikr card,
/// so adding one reads as filling the next empty place on the shelf.
class _AddCard extends StatelessWidget {
  final VoidCallback onTap;

  const _AddCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.large,
        side: BorderSide(color: scheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.lg,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(FlutterRemix.add_line, color: scheme.primary),
              const SizedBox(width: AppSpacing.sm),
              Text(
                context.l10n.tasbihAddCustom,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the editor for [dhikr]'s target and reset schedule.
Future<void> showTasbihEditSheet(BuildContext context, TasbihDhikr dhikr) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _EditSheet(dhikr: dhikr),
  );
}

class _EditSheet extends StatefulWidget {
  final TasbihDhikr dhikr;

  const _EditSheet({required this.dhikr});

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  static const _quickTargets = [33, 99, 100, 300, 1000];

  late final TextEditingController _targetController;
  late TasbihPeriod _period;
  late int _step;

  @override
  void initState() {
    super.initState();
    final provider = context.read<TasbihProvider>();
    final progress = provider.progressFor(widget.dhikr);
    _targetController = TextEditingController(text: '${progress.target}');
    _period = progress.period;
    _step = provider.stepFor(widget.dhikr.id);
  }

  @override
  void dispose() {
    _targetController.dispose();
    super.dispose();
  }

  int get _target => int.tryParse(_targetController.text.trim()) ?? 0;

  void _setTarget(int value) {
    final v = value < 1 ? 1 : value;
    HapticFeedback.selectionClick();
    setState(() => _targetController.text = '$v');
  }

  Future<void> _save() async {
    final provider = context.read<TasbihProvider>();
    final navigator = Navigator.of(context);
    if (_target >= 1) await provider.setTargetFor(widget.dhikr.id, _target);
    await provider.setStepFor(widget.dhikr.id, _step);
    await provider.setPeriodFor(widget.dhikr.id, _period);
    navigator.pop();
  }

  Future<void> _delete() async {
    final provider = context.read<TasbihProvider>();
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.l10n.tasbihDeleteDhikr),
        content: Text(
          context.l10n.tasbihDeleteDhikrBody(widget.dhikr.nameIn(context)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(context.l10n.commonCancel),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(context.l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      await provider.deleteDhikr(widget.dhikr.id);
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final target = _target;
    final sectionStyle = theme.textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w700,
    );

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Delete sits beside the name, so it is in view without scrolling.
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.dhikr.nameIn(context),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (context.watch<TasbihProvider>().canDelete) ...[
                const SizedBox(width: AppSpacing.sm),
                IconButton(
                  tooltip: context.l10n.tasbihDeleteDhikr,
                  color: scheme.error,
                  icon: const Icon(FlutterRemix.delete_bin_line),
                  onPressed: _delete,
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),
          Text(context.l10n.tasbihTargetCount, style: sectionStyle),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              IconButton.filledTonal(
                iconSize: AppIconSize.appBar,
                tooltip: '−1',
                icon: const Icon(FlutterRemix.subtract_line),
                onPressed: target > 1 ? () => _setTarget(target - 1) : null,
              ),
              Expanded(
                child: TextField(
                  controller: _targetController,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  style: theme.textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: scheme.primary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              IconButton.filledTonal(
                iconSize: AppIconSize.appBar,
                tooltip: '+1',
                icon: const Icon(FlutterRemix.add_line),
                onPressed: () => _setTarget(target + 1),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final t in _quickTargets)
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(tasbihFmt(context, t)),
                  selected: target == t,
                  onSelected: (_) => _setTarget(t),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),
          Text(context.l10n.tasbihCountPerTap, style: sectionStyle),
          const SizedBox(height: AppSpacing.xs),
          Text(
            context.l10n.tasbihCountPerTapHint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TasbihStepPicker(
            value: _step,
            onChanged: (s) => setState(() => _step = s),
          ),
          const SizedBox(height: AppSpacing.xxl),
          Text(context.l10n.tasbihResetSchedule, style: sectionStyle),
          const SizedBox(height: AppSpacing.md),
          TasbihPeriodOptions(
            value: _period,
            onChanged: (p) => setState(() => _period = p),
          ),
          const SizedBox(height: AppSpacing.xxl),
          FilledButton(
            onPressed: target >= 1 ? _save : null,
            child: Text(context.l10n.commonSave),
          ),
        ],
      ),
    );
  }
}

/// No reset / Daily / Weekly / Monthly as one grouped list, each option
/// saying in plain words when the count starts over.
class TasbihPeriodOptions extends StatelessWidget {
  final TasbihPeriod value;
  final ValueChanged<TasbihPeriod> onChanged;

  const TasbihPeriodOptions({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: AppRadius.large,
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: ClipRRect(
        borderRadius: AppRadius.large,
        child: Column(
          children: [
            for (final p in TasbihPeriod.values) ...[
              if (p.index > 0) Divider(height: 1, color: scheme.outlineVariant),
              Semantics(
                selected: p == value,
                inMutuallyExclusiveGroup: true,
                child: InkWell(
                  onTap: () => onChanged(p),
                  child: AnimatedContainer(
                    duration: AppMotion.duration(context, AppMotion.fast),
                    color: p == value ? colors.tint : Colors.transparent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.md,
                    ),
                    child: Row(
                      children: [
                        _SelectBead(selected: p == value),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.label(context),
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  fontWeight: p == value
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                              Text(
                                p.hint(context),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The radio mark, drawn as a bead: a ring, filled at its centre when
/// chosen.
class _SelectBead extends StatelessWidget {
  final bool selected;

  const _SelectBead({required this.selected});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? colors.accent : scheme.outline,
          width: 2,
        ),
      ),
      child: AnimatedScale(
        scale: selected ? 1 : 0.5,
        duration: AppMotion.duration(context, AppMotion.fast),
        curve: AppMotion.enter,
        child: AnimatedOpacity(
          opacity: selected ? 1 : 0,
          duration: AppMotion.duration(context, AppMotion.fast),
          child: Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.accent,
            ),
          ),
        ),
      ),
    );
  }
}
