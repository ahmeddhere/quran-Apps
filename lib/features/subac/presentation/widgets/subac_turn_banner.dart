import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../l10n/l10n.dart';
import '../../../audio/data/audio_download_controller.dart';
import '../../data/subac_controller.dart';
import '../../domain/subac_phase.dart';

/// [SubacTurnBanner] as a free-floating overlay the reader can drag anywhere
/// over the page, so it never has to sit on top of the ayah being recited —
/// its resting spot, bottom-centred, lands right on a page's closing lines.
///
/// Meant to fill the reader's Stack (`Positioned.fill`): only the pill itself
/// takes hits, so the page underneath still gets every tap and swipe around
/// it. [bottomInset] is the resting spot's distance from the bottom edge;
/// wherever the reader drags it stays relative to that, so it still moves
/// with the chrome as the bottom nav comes and goes.
class SubacFloatingBanner extends StatefulWidget {
  final double bottomInset;

  /// What floats — Subac's own [SubacTurnBanner] unless given; Hifz floats
  /// its mic bubble the same way.
  final Widget child;

  const SubacFloatingBanner({
    super.key,
    required this.bottomInset,
    this.child = const SubacTurnBanner(),
  });

  @override
  State<SubacFloatingBanner> createState() => _SubacFloatingBannerState();
}

class _SubacFloatingBannerState extends State<SubacFloatingBanner> {
  final _pillKey = GlobalKey();

  /// A notifier, not `setState`: a drag frame only has to move the pill's
  /// transform, never rebuild the layout around it.
  final _drag = ValueNotifier(Offset.zero);

  /// The pill's size as of the last drag. Measured in the drag handler, never
  /// in [build]: reading a render size while the tree is being built throws.
  /// Until the first drag [_drag] is zero, which needs no clamping.
  Size? _pillSize;

  /// Keeps the pill wholly on screen and clear of the system bars.
  Offset _clamp(Offset drag, BoxConstraints constraints) {
    final size = _pillSize;
    if (size == null) return drag;
    final padding = MediaQuery.viewPaddingOf(context);
    final maxDx = ((constraints.maxWidth - size.width) / 2).clamp(
      0.0,
      double.infinity,
    );
    final maxUp =
        (constraints.maxHeight - widget.bottomInset - size.height - padding.top)
            .clamp(0.0, double.infinity);
    final maxDown = (widget.bottomInset - padding.bottom).clamp(
      0.0,
      double.infinity,
    );
    return Offset(drag.dx.clamp(-maxDx, maxDx), drag.dy.clamp(-maxUp, maxDown));
  }

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // The pill is built once per layout and handed to the builder below
        // as its `child`, so drag frames never rebuild it.
        final pill = Center(
          child: GestureDetector(
            key: _pillKey,
            // Follows the finger from where it went down, rather than
            // jumping the touch slop's worth once the drag is recognised.
            dragStartBehavior: DragStartBehavior.down,
            onPanStart: (_) => _pillSize = _pillKey.currentContext?.size,
            onPanUpdate: (details) => _drag.value = _clamp(
              _clamp(_drag.value, constraints) + details.delta,
              constraints,
            ),
            // Its own layer: moving the pill just shifts a cached picture,
            // instead of repainting the Mushaf page beneath every frame.
            child: RepaintBoundary(child: widget.child),
          ),
        );
        return Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: widget.bottomInset,
              child: ValueListenableBuilder<Offset>(
                valueListenable: _drag,
                builder: (context, drag, child) => Transform.translate(
                  offset: _clamp(drag, constraints),
                  child: child,
                ),
                child: pill,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Slim pill shown over the reader while a Subac session runs: says whose
/// turn it is, counts down the reader's own turn, and offers Pause/Resume
/// and Stop — kept to one short line so it hides as little of the page as
/// possible.
class SubacTurnBanner extends StatefulWidget {
  const SubacTurnBanner({super.key});

  @override
  State<SubacTurnBanner> createState() => _SubacTurnBannerState();
}

class _SubacTurnBannerState extends State<SubacTurnBanner> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    // Repaints the countdown; the controller only notifies on phase changes.
    _ticker = Timer.periodic(
      const Duration(milliseconds: 200),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final subac = context.watch<SubacController>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (!subac.isActive) {
      if (!subac.isPreparing) return const SizedBox.shrink();
      final downloads = context.watch<AudioDownloadController>();
      final progress = downloads.progress;
      return _Pill(
        accent: scheme.primary,
        icon: FlutterRemix.download_2_line,
        title: progress == null
            ? context.l10n.commonPreparing
            : context.l10n.audioDownloadingProgress(
                progress.completed,
                progress.total,
              ),
        fraction: progress?.fraction,
        showBar: true,
        trailing: [
          _PillButton(
            tooltip: context.l10n.commonCancel,
            icon: FlutterRemix.close_line,
            color: scheme.error,
            onPressed: downloads.cancelDownload,
          ),
        ],
      );
    }

    final phase = subac.phase;
    final isYourTurn =
        phase == SubacPhase.userReading || phase == SubacPhase.userReview;
    final accent = isYourTurn ? scheme.tertiary : scheme.primary;

    final (IconData icon, String title) = subac.isPaused
        ? (FlutterRemix.pause_circle_line, context.l10n.audioPaused)
        : switch (phase) {
            SubacPhase.reciterPlaying => (
              FlutterRemix.headphone_line,
              context.l10n.subacListen,
            ),
            SubacPhase.userReading => (
              FlutterRemix.mic_line,
              context.l10n.subacYourTurn,
            ),
            SubacPhase.userReview => (
              FlutterRemix.eye_line,
              context.l10n.subacCheck,
            ),
            SubacPhase.completed => (
              FlutterRemix.check_double_line,
              context.l10n.subacDone,
            ),
            null => (FlutterRemix.repeat_2_line, context.l10n.subacName),
          };

    final remaining = subac.turnRemaining;
    final length = subac.turnLength;
    final fraction =
        (remaining != null && length != null && length > Duration.zero)
        ? (remaining.inMilliseconds / length.inMilliseconds).clamp(0.0, 1.0)
        : null;
    final seconds = remaining == null
        ? null
        : (remaining.inMilliseconds / 1000).ceil();

    return _Pill(
      accent: accent,
      icon: icon,
      title: isYourTurn && seconds != null && !subac.isPaused
          ? context.l10n.subacCountdown(title, seconds)
          : title,
      detail: '${subac.position}/${subac.total}',
      fraction: fraction,
      showBar: isYourTurn,
      trailing: [
        _PillButton(
          tooltip: subac.isPaused
              ? context.l10n.commonResume
              : context.l10n.commonPause,
          icon: subac.isPaused
              ? FlutterRemix.play_fill
              : FlutterRemix.pause_fill,
          color: scheme.onSurface,
          onPressed: () => unawaited(subac.togglePauseResume()),
        ),
        _PillButton(
          tooltip: context.l10n.subacStop,
          icon: FlutterRemix.stop_fill,
          color: scheme.error,
          onPressed: () => unawaited(subac.stop()),
        ),
      ],
    );
  }
}

/// The pill itself: icon, bold label, optional small detail, buttons, and an
/// optional thin progress line along the bottom edge.
class _Pill extends StatelessWidget {
  final Color accent;
  final IconData icon;
  final String title;
  final String? detail;
  final double? fraction;
  final bool showBar;
  final List<Widget> trailing;

  const _Pill({
    required this.accent,
    required this.icon,
    required this.title,
    this.detail,
    required this.fraction,
    required this.showBar,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      color: scheme.surface,
      elevation: 4,
      shadowColor: Colors.black.withValues(alpha: 0.3),
      shape: StadiumBorder(side: BorderSide(color: accent, width: 1.5)),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 6, end: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Hints that the pill can be dragged off the ayah it covers
                // — see [SubacFloatingBanner].
                Icon(
                  Icons.drag_indicator,
                  color: scheme.onSurfaceVariant,
                  size: 16,
                ),
                const SizedBox(width: 2),
                Icon(icon, color: accent, size: 18),
                const SizedBox(width: 6),
                Text(
                  title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (detail != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    detail!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(width: 4),
                ...trailing,
              ],
            ),
          ),
          if (showBar)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 3,
                color: accent,
                backgroundColor: Colors.transparent,
              ),
            ),
        ],
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final Color color;
  final VoidCallback onPressed;

  const _PillButton({
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon, size: 18),
      color: color,
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 36, height: 36),
      visualDensity: VisualDensity.compact,
    );
  }
}
