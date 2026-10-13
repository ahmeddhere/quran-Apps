import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../data/hifz_controller.dart';

/// The one Macalin control on screen besides the audio player bar: a round
/// mic that appears when it is the reader's turn to recite, its halo growing
/// with their voice so they can see it hears them — tap it to end the turn
/// early. Between turns it briefly shows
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
          level: hifz.voiceLevel,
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
  /// The voice level (0..1) the halo follows; no halo when null.
  final ValueListenable<double>? level;
  final VoidCallback? onTap;
  final Widget child;

  const _Bubble({
    required this.color,
    required this.tooltip,
    this.caption,
    this.level,
    this.onTap,
    required this.child,
  });

  @override
  State<_Bubble> createState() => _BubbleState();
}

class _BubbleState extends State<_Bubble> {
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
              // A halo that grows with the reader's voice, so they can see
              // the mic hears them. Under reduced motion it stays a still
              // ring: listening, without the movement.
              if (widget.level case final level?)
                ValueListenableBuilder<double>(
                  valueListenable: level,
                  builder: (context, value, _) {
                    final still = MediaQuery.disableAnimationsOf(context);
                    final grow = still ? 0.25 : 0.12 + 0.55 * value;
                    return Container(
                      width: size * (1 + grow),
                      height: size * (1 + grow),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: widget.color.withValues(alpha: 0.18 + 0.2 * (still ? 0.5 : value)),
                      ),
                    );
                  },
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
