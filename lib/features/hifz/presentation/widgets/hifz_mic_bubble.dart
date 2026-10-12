import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../data/hifz_controller.dart';

/// The one Hifz control on screen besides the audio player bar: a round mic
/// that appears when it is the reader's turn to recite, pulsing while it
/// listens — tap it to end the turn early. Between turns it briefly shows
/// how the try went (✓ green, or ↻ amber when the teacher will recite the
/// ayah again), and while the speech model is first downloaded, its progress.
/// Hidden while the teacher recites: the player bar shows that.
class HifzMicBubble extends StatelessWidget {
  const HifzMicBubble({super.key});

  static const double size = 64;

  @override
  Widget build(BuildContext context) {
    final hifz = context.watch<HifzController>();
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);

    final Widget? bubble = switch (hifz.phase) {
      _ when hifz.isPaused => null,
      HifzPhase.preparing => _Bubble(
          color: scheme.primary,
          tooltip: l10n.hifzPillLoadingModel,
          caption: hifz.modelProgress == null
              ? l10n.hifzPillLoadingModel
              : l10n.hifzPillDownloadingModel((hifz.modelProgress! * 100).round()),
          child: CircularProgressIndicator(
            value: hifz.modelProgress,
            strokeWidth: 3,
            color: scheme.onPrimary,
          ),
        ),
      HifzPhase.student => _Bubble(
          color: scheme.error,
          tooltip: l10n.hifzDoneTurn,
          caption: l10n.hifzStudentTurn(hifz.current!.ayah.ayah),
          pulse: true,
          onTap: () => unawaited(hifz.finishTurn()),
          child: Icon(FlutterRemix.mic_fill, color: scheme.onError, size: 30),
        ),
      HifzPhase.checking => _Bubble(
          color: scheme.error,
          tooltip: l10n.hifzChecking,
          child: CircularProgressIndicator(strokeWidth: 3, color: scheme.onError),
        ),
      HifzPhase.feedback => hifz.current!.passed
          ? _Bubble(
              color: colors.success,
              tooltip: l10n.hifzWellDone,
              caption: l10n.hifzWellDone,
              child: Icon(FlutterRemix.check_line, color: colors.onSuccess, size: 32),
            )
          : _Bubble(
              color: colors.warning,
              tooltip: hifz.repeatsAyah ? l10n.hifzListenAgain : l10n.hifzMovingOn,
              caption: hifz.repeatsAyah ? l10n.hifzListenAgain : l10n.hifzMovingOn,
              child: Icon(
                hifz.repeatsAyah ? FlutterRemix.restart_line : FlutterRemix.arrow_left_line,
                color: colors.onWarning,
                size: 30,
              ),
            ),
      _ => null,
    };

    return AnimatedSwitcher(
      duration: AppMotion.duration(context, AppMotion.standard),
      switchInCurve: AppMotion.enter,
      switchOutCurve: AppMotion.exit,
      transitionBuilder: (child, animation) => ScaleTransition(
        scale: animation,
        child: FadeTransition(opacity: animation, child: child),
      ),
      child: bubble ?? const SizedBox.shrink(key: ValueKey('none')),
    );
  }
}

class _Bubble extends StatefulWidget {
  final Color color;
  final String tooltip;
  final String? caption;
  final bool pulse;
  final VoidCallback? onTap;
  final Widget child;

  const _Bubble({
    required this.color,
    required this.tooltip,
    this.caption,
    this.pulse = false,
    this.onTap,
    required this.child,
  });

  @override
  State<_Bubble> createState() => _BubbleState();
}

class _BubbleState extends State<_Bubble> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void initState() {
    super.initState();
    _syncPulse();
  }

  @override
  void didUpdateWidget(_Bubble old) {
    super.didUpdateWidget(old);
    _syncPulse();
  }

  void _syncPulse() {
    final reduceMotion = WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    if (widget.pulse && !reduceMotion) {
      if (!_pulse.isAnimating) _pulse.repeat();
    } else {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const size = HifzMicBubble.size;
    return Column(
      key: ValueKey(widget.tooltip),
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: size * 1.6,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // A ring that grows and fades from the mic while it listens.
              AnimatedBuilder(
                animation: _pulse,
                builder: (context, _) => _pulse.value == 0
                    ? const SizedBox.shrink()
                    : Container(
                        width: size * (1 + 0.6 * _pulse.value),
                        height: size * (1 + 0.6 * _pulse.value),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: widget.color.withValues(alpha: 0.35 * (1 - _pulse.value)),
                        ),
                      ),
              ),
              Tooltip(
                message: widget.tooltip,
                child: Material(
                  color: widget.color,
                  shape: const CircleBorder(),
                  elevation: 6,
                  shadowColor: Colors.black.withValues(alpha: 0.35),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: widget.onTap,
                    child: SizedBox.square(
                      dimension: size,
                      child: Center(
                        child: SizedBox.square(dimension: 30, child: Center(child: widget.child)),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (widget.caption != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Text(
              widget.caption!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(color: widget.color, fontWeight: FontWeight.w700),
            ),
          ),
      ],
    );
  }
}
