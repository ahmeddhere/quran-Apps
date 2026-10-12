import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../../hadith/presentation/hadith_reader_colors.dart';

/// The dhikr counter — a wide ink-brown capsule at the foot of the Adkar
/// reader, in the Hadith reader's [HadithReaderColors.buttonFill], with a
/// small round reset button beside it.
///
/// The capsule fills from its leading edge (the right, on this RTL page) as
/// the count climbs toward [target], like a string of beads being told — a
/// band of its own ink, translucent over the fill, since the theme's accent
/// is the same navy as the capsule and would not show — and is full, with
/// a check, once the target is met. The count and icon are always drawn in
/// [HadithReaderColors.onButtonFill], so they read on every state. Tapping
/// anywhere on it counts; a long press takes one back.
///
/// The count itself never animates: it is tapped dozens of times a Dua, and
/// a number that eases into place on every tap reads as lag. Only the fill
/// moves, briefly, because it is what shows the state changing.
///
/// [target] is null for the handful of duas hisnmuslim.com leaves with no
/// specified repeat count — the capsule then shows a plain running tally
/// with no fill, since there is nothing to measure progress against.
class AdkarCounterBar extends StatefulWidget {
  final int count;
  final int? target;
  final VoidCallback onCount;
  final VoidCallback? onUndo;
  final VoidCallback? onReset;

  const AdkarCounterBar({
    super.key,
    required this.count,
    required this.target,
    required this.onCount,
    required this.onUndo,
    required this.onReset,
  });

  static const double height = 64;

  @override
  State<AdkarCounterBar> createState() => _AdkarCounterBarState();
}

class _AdkarCounterBarState extends State<AdkarCounterBar> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);

    final target = widget.target;
    final complete = target != null && widget.count >= target;
    final progress = target == null
        ? 0.0
        : target <= 0
        ? 1.0
        : (widget.count / target).clamp(0.0, 1.0);

    final ink = colors.onButtonFill;
    final radius = BorderRadius.circular(AdkarCounterBar.height / 2);

    final capsule = Semantics(
      button: true,
      label: target == null ? '${widget.count}' : '${widget.count} / $target',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.onCount,
        onLongPress: widget.onUndo,
        child: AnimatedScale(
          scale: _pressed ? 0.97 : 1,
          duration: AppMotion.duration(context, AppMotion.press),
          curve: AppMotion.enter,
          child: ClipRRect(
            borderRadius: radius,
            child: SizedBox(
              height: AdkarCounterBar.height,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: colors.buttonFill),
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: progress),
                    duration: AppMotion.duration(context, AppMotion.standard),
                    curve: AppMotion.enter,
                    builder: (context, value, _) => FractionallySizedBox(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: value,
                      child: ColoredBox(
                        color: ink.withValues(alpha: complete ? 0.28 : 0.18),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xl,
                    ),
                    child: Row(
                      children: [
                        Text(
                          '${widget.count}',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: ink,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (target != null) ...[
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            '/ $target',
                            textDirection: TextDirection.ltr,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: ink.withValues(alpha: 0.7),
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                        const Spacer(),
                        AnimatedSwitcher(
                          duration: AppMotion.duration(
                            context,
                            AppMotion.standard,
                          ),
                          switchInCurve: AppMotion.enter,
                          switchOutCurve: AppMotion.exit,
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
                                opacity: animation,
                                child: ScaleTransition(
                                  scale: Tween(
                                    begin: 0.8,
                                    end: 1.0,
                                  ).animate(animation),
                                  child: child,
                                ),
                              ),
                          child: Icon(
                            complete
                                ? FlutterRemix.check_line
                                : FlutterRemix.fingerprint_line,
                            key: ValueKey(complete),
                            color: ink.withValues(alpha: complete ? 1 : 0.55),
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
      ),
    );

    return Row(
      children: [
        Expanded(child: capsule),
        const SizedBox(width: AppSpacing.md),
        _ResetButton(colors: colors, onPressed: widget.onReset),
      ],
    );
  }
}

class _ResetButton extends StatelessWidget {
  final HadithReaderColors colors;
  final VoidCallback? onPressed;

  const _ResetButton({required this.colors, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: AdkarCounterBar.height,
      child: IconButton(
        onPressed: onPressed,
        tooltip: context.l10n.adkarResetDhikr,
        style: IconButton.styleFrom(
          backgroundColor: colors.chipFill,
          foregroundColor: colors.onChipFill,
          disabledBackgroundColor: colors.chipFill.withValues(alpha: 0.6),
          disabledForegroundColor: colors.onSurfaceMuted.withValues(
            alpha: 0.35,
          ),
        ),
        icon: const Icon(FlutterRemix.refresh_line),
      ),
    );
  }
}
