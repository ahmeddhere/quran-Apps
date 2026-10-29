import 'package:flutter/material.dart';

import '../../../../core/widgets/progress_gauge.dart';

/// A solid circular icon button, with a progress ring drawn around it while
/// [progress] is non-null — the same shape whether idle or in flight, so a
/// row's action button never jumps position when a download starts.
///
/// Used by the Audio Manager screens for every per-Surah and per-reciter
/// download/delete affordance, mirroring `ReaderReciterBar`'s own play
/// button (`_PlayButton`).
class CircularStatusIcon extends StatelessWidget {
  final IconData icon;
  final Color background;
  final Color foreground;

  /// 0..1, or null when nothing is in flight. `0` (rather than null) draws
  /// an indeterminate ring — a run that has started but not yet resolved its
  /// first file count.
  final double? progress;

  final VoidCallback? onTap;
  final double size;

  const CircularStatusIcon({
    super.key,
    required this.icon,
    required this.background,
    required this.foreground,
    this.progress,
    this.onTap,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    final isBusy = progress != null;

    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (isBusy)
            ProgressGauge(
              value: progress! > 0 ? progress : null,
              size: size,
              color: background,
              trackColor: background.withValues(alpha: 0.2),
              strokeWidth: 3,
              showValue: false,
            ),
          Material(
            color: background,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              // Disabled mid-run: a second tap would only start a competing
              // pass over the same files.
              onTap: isBusy ? null : onTap,
              child: SizedBox.square(
                dimension: size - 8,
                child: Icon(icon, color: foreground, size: size * 0.42),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
