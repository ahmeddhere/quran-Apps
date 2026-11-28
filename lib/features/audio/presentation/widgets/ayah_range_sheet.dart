import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../../quran/domain/quran_metadata_repository.dart';
import '../../../quran/domain/surah.dart';
import '../../../quran/presentation/quran_labels.dart';
import '../../data/playback_state_repository.dart';
import '../../domain/ayah_position.dart';
import '../../domain/playback_speed.dart';

/// What the sheet hands back. [range] is null for Reset.
class AyahRangeChoice {
  const AyahRangeChoice({
    this.range,
    this.setRepeat = 1,
    this.eachRepeat = 1,
    this.speed = 1.0,
    this.onlyRange = true,
  });

  final (AyahPosition, AyahPosition)? range;
  final int setRepeat;
  final int eachRepeat;
  final double speed;
  final bool onlyRange;
}

/// The mini player's "Ayah range" picker, after Quran Android's: a From tile
/// and a To tile with one pair of wheels editing whichever is selected, then
/// how many times to play the set and each verse, the speed, and whether to
/// stop at the end of the range.
///
/// Pops with an [AyahRangeChoice] on Play (`range` null on Reset). Dismissing
/// the sheet changes nothing.
class AyahRangeSheet extends StatefulWidget {
  const AyahRangeSheet({
    super.key,
    required this.initialFirst,
    this.initialLast,
    this.setRepeat = 1,
    this.eachRepeat = 1,
    this.speed = 1.0,
    this.applyLabel,
    this.footnote,
    this.rangeOnly = false,
  });

  final AyahPosition initialFirst;
  final AyahPosition? initialLast;
  final int setRepeat;
  final int eachRepeat;
  final double speed;

  /// The apply button's label; "Apply" when null.
  final String? applyLabel;

  /// A small line under the buttons (e.g. a credit), or nothing.
  final String? footnote;

  /// Just From / To and the apply button — no repeats, speed, "only this
  /// range" or Reset, for a range that is not played (Tasmee').
  final bool rangeOnly;

  /// Null when dismissed without choosing.
  static Future<AyahRangeChoice?> show(
    BuildContext context, {
    required AyahPosition first,
    AyahPosition? last,
    int setRepeat = 1,
    int eachRepeat = 1,
    double speed = 1.0,
    String? applyLabel,
    String? footnote,
    bool rangeOnly = false,
  }) {
    return showModalBottomSheet<AyahRangeChoice>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AyahRangeSheet(
        initialFirst: first,
        initialLast: last,
        setRepeat: setRepeat,
        eachRepeat: eachRepeat,
        speed: speed,
        applyLabel: applyLabel,
        footnote: footnote,
        rangeOnly: rangeOnly,
      ),
      sheetAnimationStyle: AnimationStyle(
        duration: AppMotion.duration(context, AppMotion.slow),
        reverseDuration: AppMotion.duration(context, AppMotion.standard),
        curve: AppMotion.enter,
        reverseCurve: AppMotion.exit,
      ),
    );
  }

  @override
  State<AyahRangeSheet> createState() => _AyahRangeSheetState();
}

class _AyahRangeSheetState extends State<AyahRangeSheet> {
  static const _infinite = PlaybackStateRepository.infiniteAyahRepeat;
  static const _repeats = [_infinite, 1, 2, 3, 5];
  static String _repeatText(int v, AppLocalizations l10n) =>
      v == _infinite ? '∞' : localizeDigits('$v', l10n);

  late final List<Surah> _surahs;
  late AyahPosition _from;
  late AyahPosition _to;
  bool _editingTo = false;
  late int _setRepeat = widget.setRepeat;
  late int _eachRepeat = widget.eachRepeat;
  late double _speed = widget.speed;
  bool _onlyRange = true;

  @override
  void initState() {
    super.initState();
    _surahs = context.read<QuranMetadataRepository>().getSurahs();
    _from = widget.initialFirst;
    _to = widget.initialLast ?? widget.initialFirst;
  }

  AyahPosition get _active => _editingTo ? _to : _from;

  Surah _surah(int number) => _surahs.firstWhere((s) => s.number == number);

  bool _before(AyahPosition a, AyahPosition b) =>
      a.surah < b.surah || (a.surah == b.surah && a.ayah < b.ayah);

  /// Edits the selected end; the other end follows if the two would cross.
  void _set(AyahPosition value) => setState(() {
    if (_editingTo) {
      _to = value;
      if (_before(_to, _from)) _from = _to;
    } else {
      _from = value;
      if (_before(_to, _from)) _to = _from;
    }
  });

  void _select(bool toEnd) {
    if (_editingTo == toEnd) return;
    setState(() => _editingTo = toEnd);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final active = _active;
    final surah = _surah(active.surah);

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: RangeEndTile(
                          label: l10n.audioRangeFrom,
                          value:
                              '${_surah(_from.surah).localizedName(l10n)} ${localizeDigits('${_from.ayah}', l10n)}',
                          selected: !_editingTo,
                          onTap: () => _select(false),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: RangeEndTile(
                          label: l10n.audioRangeTo,
                          value:
                              '${_surah(_to.surah).localizedName(l10n)} ${localizeDigits('${_to.ayah}', l10n)}',
                          selected: _editingTo,
                          onTap: () => _select(true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SizedBox(
                    height: 96,
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: RangeWheel(
                            key: ValueKey('surah-$_editingTo'),
                            initialIndex: active.surah - 1,
                            count: _surahs.length,
                            label: (i) =>
                                '${localizeDigits('${_surahs[i].number}', l10n)}. ${_surahs[i].localizedName(l10n)}',
                            onChanged: (i) =>
                                _set(AyahPosition(_surahs[i].number, 1)),
                          ),
                        ),
                        Expanded(
                          child: RangeWheel(
                            key: ValueKey('ayah-$_editingTo-${active.surah}'),
                            initialIndex: active.ayah - 1,
                            count: surah.ayahCount,
                            label: (i) => localizeDigits('${i + 1}', l10n),
                            onChanged: (i) =>
                                _set(AyahPosition(active.surah, i + 1)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!widget.rangeOnly) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: RangeCyclePill<int>(
                            label: l10n.audioRangeSetRepeat,
                            values: _repeats,
                            value: _setRepeat,
                            text: (v) => _repeatText(v, l10n),
                            onChanged: (v) => setState(() => _setRepeat = v),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: RangeCyclePill<int>(
                            label: l10n.audioRangeEachRepeat,
                            values: _repeats,
                            value: _eachRepeat,
                            text: (v) => _repeatText(v, l10n),
                            onChanged: (v) => setState(() => _eachRepeat = v),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: RangeCyclePill<double>(
                            label: l10n.audioRangeSpeed,
                            values: supportedPlaybackSpeeds,
                            value: _speed,
                            text: (v) => localizeDigits('$v×', l10n),
                            onChanged: (v) => setState(() => _speed = v),
                          ),
                        ),
                      ],
                    ),
                    CheckboxListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _onlyRange,
                      onChanged: (v) => setState(() => _onlyRange = v ?? true),
                      title: Text(l10n.audioRangeOnly),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.sm,
              AppSpacing.xl,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(
                    AyahRangeChoice(
                      range: (_from, _to),
                      setRepeat: _setRepeat,
                      eachRepeat: _eachRepeat,
                      speed: _speed,
                      onlyRange: _onlyRange,
                    ),
                  ),
                  child: Text(widget.applyLabel ?? l10n.audioRangeApply),
                ),
                if (!widget.rangeOnly)
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(
                      AyahRangeChoice(eachRepeat: _eachRepeat, speed: _speed),
                    ),
                    child: Text(l10n.commonReset),
                  ),
                if (widget.footnote != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    widget.footnote!,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One end of the range: a small label over "Surah ayah". The selected tile is
/// the one the wheels edit — outlined and tinted, nothing else changes.
class RangeEndTile extends StatefulWidget {
  const RangeEndTile({
    super.key,
    required this.label,
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String value;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<RangeEndTile> createState() => _RangeEndTileState();
}

class _RangeEndTileState extends State<RangeEndTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final radius = BorderRadius.circular(AppRadius.md);
    final selected = widget.selected;

    return AnimatedScale(
      scale: _pressed ? 0.97 : 1,
      duration: AppMotion.duration(context, AppMotion.press),
      curve: AppMotion.enter,
      child: AnimatedContainer(
        duration: AppMotion.duration(context, AppMotion.fast),
        curve: AppMotion.enter,
        decoration: BoxDecoration(
          borderRadius: radius,
          color: selected ? colors.tint : Colors.transparent,
          border: Border.all(
            color: selected ? colors.accent : theme.colorScheme.outlineVariant,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: widget.onTap,
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.label,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A scroll wheel over [count] rows, with a light tick per row passed.
class RangeWheel extends StatelessWidget {
  const RangeWheel({
    super.key,
    required this.initialIndex,
    required this.count,
    required this.label,
    required this.onChanged,
  });

  final int initialIndex;
  final int count;
  final String Function(int index) label;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CupertinoPicker(
      scrollController: FixedExtentScrollController(
        initialItem: initialIndex.clamp(0, count - 1),
      ),
      itemExtent: 34,
      magnification: 1.05,
      useMagnifier: true,
      squeeze: 1.1,
      selectionOverlay: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.symmetric(
            horizontal: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
        ),
      ),
      onSelectedItemChanged: (i) {
        HapticFeedback.selectionClick();
        onChanged(i);
      },
      children: [
        for (var i = 0; i < count; i++)
          Center(
            child: Text(
              label(i),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
      ],
    );
  }
}

/// A small pill showing a label over its current value; each tap steps to the
/// next value and wraps - the same pattern as the player's Repeat and speed
/// buttons.
class RangeCyclePill<T> extends StatelessWidget {
  const RangeCyclePill({
    super.key,
    required this.label,
    required this.values,
    required this.value,
    required this.text,
    required this.onChanged,
  });

  final String label;
  final List<T> values;
  final T value;
  final String Function(T value) text;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      type: MaterialType.transparency,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: AppRadius.pill,
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: InkWell(
          borderRadius: AppRadius.pill,
          onTap: () {
            final next = (values.indexOf(value) + 1) % values.length;
            HapticFeedback.selectionClick();
            onChanged(values[next]);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  text(value),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
