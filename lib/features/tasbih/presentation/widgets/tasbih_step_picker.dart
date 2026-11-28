import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import 'tasbih_labels.dart';

/// How much one tap adds: +1, +2, +3, +5, +10, or a number of the reader's
/// own. Reports each valid choice through [onChanged] at once.
class TasbihStepPicker extends StatefulWidget {
  final int value;
  final ValueChanged<int> onChanged;

  const TasbihStepPicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  static const quickSteps = [1, 2, 3, 5, 10];

  @override
  State<TasbihStepPicker> createState() => _TasbihStepPickerState();
}

class _TasbihStepPickerState extends State<TasbihStepPicker> {
  late final TextEditingController _controller;

  /// Whether the field is open for a number of the reader's own.
  late bool _custom;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.value}');
    _custom = !TasbihStepPicker.quickSteps.contains(widget.value);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _pick(int value) {
    HapticFeedback.selectionClick();
    setState(() {
      _custom = false;
      _controller.text = '$value';
    });
    widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final numberStyle = theme.textTheme.headlineSmall?.copyWith(
      fontWeight: FontWeight.w800,
      color: scheme.primary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final s in TasbihStepPicker.quickSteps)
              ChoiceChip(
                showCheckmark: false,
                label: Text('+${tasbihFmt(context, s)}'),
                selected: !_custom && widget.value == s,
                onSelected: (_) => _pick(s),
              ),
            ChoiceChip(
              showCheckmark: false,
              label: Text(context.l10n.tasbihCustomStep),
              selected: _custom,
              onSelected: (_) {
                HapticFeedback.selectionClick();
                setState(() => _custom = true);
              },
            ),
          ],
        ),
        if (_custom) ...[
          const SizedBox(height: AppSpacing.md),
          Center(
            child: SizedBox(
              width: 140,
              child: TextField(
                controller: _controller,
                autofocus: TasbihStepPicker.quickSteps.contains(widget.value),
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                style: numberStyle,
                decoration: InputDecoration(
                  isDense: true,
                  prefixText: '+',
                  prefixStyle: numberStyle,
                ),
                onChanged: (text) {
                  final v = int.tryParse(text.trim()) ?? 0;
                  if (v >= 1) widget.onChanged(v);
                },
              ),
            ),
          ),
        ],
      ],
    );
  }
}
