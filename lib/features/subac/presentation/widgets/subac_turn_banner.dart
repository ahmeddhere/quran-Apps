import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../../audio/data/audio_download_controller.dart';
import '../../../hifz/presentation/widgets/hifz_word_marks.dart'
    show macalinYellow;
import '../../../hifz/presentation/widgets/macalin_card.dart';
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

/// The pill shown over the reader while a Subac session runs — icons only,
/// like Macalin's, so it hides as little of the page as it can:
///
///  * the reciter's turn → headphones;
///  * your turn, timed → a mic in a ring that runs down with the time left;
///  * your turn, listened → the red mic light, its halo following your
///    voice, and ✓ to say you are done;
///  * a try with words to fix → ↻ (say it again);
///  * the end → a check, or with listening "7/10" and ↻ for the weak ayahs.
///
/// Pause/Resume and ✕ (Stop) sit at its end. The words live in the screen
/// reader's label and the buttons' tooltips.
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
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);

    if (!subac.isActive) {
      if (!subac.isPreparing) return const SizedBox.shrink();
      final downloads = context.watch<AudioDownloadController>();
      final audio = downloads.progress;
      final model = subac.modelProgress;
      final fraction = model ?? audio?.fraction;
      final label = model != null
          ? l10n.macalinDownloading((model * 100).round())
          : audio != null
          ? l10n.audioDownloadingProgress(audio.completed, audio.total)
          : l10n.subacGettingReady;
      return _Shell(
        label: label,
        children: [
          MacalinBadge(
            background: scheme.primaryContainer,
            child: CircularProgressIndicator(
              value: fraction,
              strokeWidth: 3,
              color: scheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          MacalinStopButton(
            onStop: () {
              downloads.cancelDownload();
              unawaited(subac.stop());
            },
          ),
        ],
      );
    }

    final phase = subac.phase;
    final paused = subac.isPaused;
    final position = Text(
      '${subac.position}/${subac.total}',
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: scheme.onSurfaceVariant,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    final pauseButton = IconButton(
      tooltip: paused ? l10n.commonResume : l10n.commonPause,
      onPressed: () => unawaited(subac.togglePauseResume()),
      iconSize: 22,
      constraints: const BoxConstraints.tightFor(width: 44, height: 44),
      color: scheme.onSurface,
      icon: Icon(paused ? FlutterRemix.play_fill : FlutterRemix.pause_fill),
    );
    final stop = MacalinStopButton(onStop: () => unawaited(subac.stop()));

    if (phase == SubacPhase.completed) {
      if (subac.aiActive && subac.recalledCount > 0) {
        final hasWeak = subac.weakAyahs.isNotEmpty;
        return _Shell(
          label: l10n.subacStatsSummary(
            subac.recalledGood,
            subac.recalledFixed,
            subac.recalledHinted,
          ),
          children: [
            // The ayahs' tally — green right, yellow fixed, red needed a
            // hint — each its own colour *and* its own number.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: ExcludeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Stat(color: colors.success, count: subac.recalledGood),
                    const SizedBox(width: AppSpacing.md),
                    _Stat(color: macalinYellow, count: subac.recalledFixed),
                    const SizedBox(width: AppSpacing.md),
                    _Stat(color: scheme.error, count: subac.recalledHinted),
                  ],
                ),
              ),
            ),
            if (hasWeak) ...[
              MacalinRoundButton(
                icon: FlutterRemix.restart_line,
                tooltip: l10n.hifzRepeatWeak,
                onPressed: () => unawaited(subac.startWeak()),
              ),
              const SizedBox(width: AppSpacing.sm),
            ],
            MacalinRoundButton(
              icon: FlutterRemix.check_line,
              tooltip: l10n.hifzDone,
              filled: !hasWeak,
              onPressed: () => unawaited(subac.stop()),
            ),
          ],
        );
      }
      return _Shell(
        label: l10n.subacDone,
        children: [
          MacalinBadge(
            background: colors.successContainer,
            child: Icon(
              FlutterRemix.check_double_line,
              color: colors.onSuccessContainer,
              size: 26,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          stop,
        ],
      );
    }

    if (paused) {
      return _Shell(
        label: l10n.audioPaused,
        children: [
          MacalinBadge(
            background: scheme.surfaceContainerHighest,
            child: Icon(
              FlutterRemix.pause_line,
              color: scheme.onSurfaceVariant,
              size: 26,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          position,
          pauseButton,
          stop,
        ],
      );
    }

    // Your turn, listened to, before you start: the mic, to tap when ready.
    if (phase == SubacPhase.userReading &&
        subac.aiActive &&
        subac.awaitingTap) {
      return _Shell(
        label: l10n.subacYourTurn,
        children: [
          MacalinRoundButton(
            icon: FlutterRemix.mic_line,
            tooltip: l10n.subacYourTurn,
            onPressed: () => unawaited(subac.startListening()),
          ),
          const SizedBox(width: AppSpacing.sm),
          position,
          pauseButton,
          stop,
        ],
      );
    }

    // Your turn, listened to: the mic light and ✓.
    if (phase == SubacPhase.userReading && subac.aiActive) {
      final Widget state;
      final String label;
      if (subac.isListening && subac.voiceLevel != null) {
        state = MacalinListeningMic(
          level: subac.voiceLevel!,
          label: l10n.macalinListening,
        );
        label = subac.recallTry > 1 ? l10n.subacSayAgain : l10n.subacYourTurn;
      } else if (subac.isBetweenTries) {
        state = MacalinBadge(
          background: colors.warningContainer,
          child: Icon(
            FlutterRemix.restart_line,
            color: colors.onWarningContainer,
            size: 26,
          ),
        );
        label = l10n.subacSayAgain;
      } else {
        state = MacalinBadge(
          background: scheme.errorContainer,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: scheme.onErrorContainer,
          ),
        );
        label = l10n.hifzChecking;
      }
      return _Shell(
        label: label,
        children: [
          state,
          if (subac.isListening) ...[
            const SizedBox(width: AppSpacing.sm),
            MacalinRoundButton(
              icon: FlutterRemix.check_line,
              tooltip: l10n.hifzDoneTurn,
              onPressed: () => unawaited(subac.finishTurn()),
            ),
          ],
          const SizedBox(width: AppSpacing.xs),
          pauseButton,
          stop,
        ],
      );
    }

    final (
      IconData icon,
      String label,
      Color tint,
      Color ink,
    ) = switch (phase) {
      SubacPhase.userReading => (
        FlutterRemix.mic_line,
        l10n.subacYourTurn,
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
      ),
      _ => (
        FlutterRemix.headphone_line,
        l10n.subacListen,
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
    };

    // A timed turn: a ring round the icon runs down with the time left.
    final remaining = subac.turnRemaining;
    final length = subac.turnLength;
    final fraction =
        (remaining != null && length != null && length > Duration.zero)
        ? (remaining.inMilliseconds / length.inMilliseconds).clamp(0.0, 1.0)
        : null;

    return _Shell(
      label: label,
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            MacalinBadge(
              background: tint,
              child: Icon(icon, color: ink, size: 26),
            ),
            if (fraction != null)
              SizedBox.square(
                dimension: MacalinCard.iconSize,
                child: CircularProgressIndicator(
                  value: fraction,
                  strokeWidth: 3,
                  color: ink,
                ),
              ),
          ],
        ),
        const SizedBox(width: AppSpacing.sm),
        position,
        pauseButton,
        stop,
      ],
    );
  }
}

/// The pill around one state, announced to a screen reader as it changes.
class _Shell extends StatelessWidget {
  final String label;
  final List<Widget> children;

  const _Shell({required this.label, required this.children});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      label: label,
      child: MacalinPillShell(children: children),
    );
  }
}

/// One figure of the end tally: a coloured dot and the number of ayahs.
class _Stat extends StatelessWidget {
  final Color color;
  final int count;

  const _Stat({required this.color, required this.count});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(
          '$count',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
