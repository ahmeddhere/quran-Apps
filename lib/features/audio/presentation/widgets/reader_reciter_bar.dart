import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/mushaf_colors.dart';
import '../../../subac/data/subac_controller.dart';
import '../../../subac/domain/subac_phase.dart';
import '../../data/audio_download_controller.dart';
import '../../data/playback_state_repository.dart';
import '../../domain/audio_download_progress.dart';
import '../../domain/playback_state.dart';
import '../../domain/playback_status.dart';
import '../audio_download_error_message.dart';
import 'play_pause_button.dart';
import 'reciter_picker_sheet.dart';

/// The reader's own mini player, floating over the foot of the page: names
/// the reciter EveryAyah playback is configured for, and plays/pauses the
/// current session — downloading its [DownloadAmount] range first if it
/// isn't on disk yet, with progress shown right where the reciter's name
/// sits.
///
/// The bar has two controls — the play/pause button, and a tap anywhere
/// else on it opens the "Select a Qari" picker ([ReciterPickerSheet]), cued
/// by an up-chevron at the trailing edge (the picker slides up from the
/// foot of the screen). While a Subac session is running the picker is
/// locked out (switching reciter mid-session is not allowed), the chevron
/// is hidden, and a bar tap only plays/pauses.
///
/// Reads [PlaybackStateRepository] and [AudioDownloadController] rather
/// than `AudioPlaybackService`/`GappedDownloadStrategy` directly, the same
/// as every other reader-side playback widget (see `AyahHighlightLayer`),
/// so this stays decoupled from how playback and downloading are actually
/// driven.
class ReaderReciterBar extends StatelessWidget {
  final int pageNumber;

  const ReaderReciterBar({super.key, required this.pageNumber});

  static const double height = 48;
  static const double _buttonSize = 32;

  Future<void> _togglePlayPause(BuildContext context) async {
    try {
      await context.read<AudioDownloadController>().playCurrentPage(pageNumber);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(audioDownloadErrorMessage(error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = MushafColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final onBar = colors.onReaderBar;
    final status = context.watch<PlaybackStateRepository>().value;
    final progress = context.watch<AudioDownloadController>().progress;
    final isThisReciterDownloading =
        progress != null && progress.reciterId == status.reciter?.id;

    // While a Subac session runs, this bar's one button drives it (pause /
    // resume) and the status line names the phase — the reciter/name row
    // stays exactly as it is.
    final subac = context.watch<SubacController>();
    final subacActive = subac.isActive;
    final subacRunning =
        subacActive && !subac.isPaused && subac.phase != SubacPhase.completed;

    return Material(
      color: colors.readerBar,
      elevation: 4,
      shadowColor: Colors.black.withValues(alpha: 0.3),
      borderRadius: AppRadius.sheet,
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        // The leading block — the play button and the padding around it (the
        // "play side") — plays or pauses. A tap anywhere else on the bar
        // opens the reciter picker; this outer detector also stops the touch
        // from falling through to the page and hiding the very bar being
        // touched — see `QuranReaderScreen._toggleReciterBarOnTouch`. During
        // a Subac session the picker is locked out, so a tap here is inert.
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: subacActive
              ? () {}
              : () => unawaited(ReciterPickerSheet.show(context)),
          child: SizedBox(
            height: height,
            child: Row(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: subacActive
                      ? () => unawaited(subac.togglePauseResume())
                      : () => _togglePlayPause(context),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: AppSpacing.md,
                      end: AppSpacing.sm,
                    ),
                    child: PlayPauseButton(
                      isPlaying: subacActive
                          ? subacRunning
                          : status.state == PlaybackState.playing,
                      progress: subacActive
                          ? null
                          : isThisReciterDownloading
                          ? progress
                          : null,
                      size: _buttonSize,
                      iconSize: 16,
                      iconColor: scheme.onPrimary,
                      fillColor: scheme.primary,
                      ringColor: scheme.primary,
                      tooltip: subacActive
                          ? (subac.isPaused ? 'Resume Subac' : 'Pause Subac')
                          : status.state == PlaybackState.playing
                          ? 'Pause'
                          : 'Play',
                      onTap: subacActive
                          ? () => unawaited(subac.togglePauseResume())
                          : () => _togglePlayPause(context),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      end: AppSpacing.sm,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          status.reciter?.name ?? 'Select a reciter',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(
                            context,
                          ).textTheme.titleSmall?.copyWith(color: onBar),
                        ),
                        const SizedBox(height: 1),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                subacActive
                                    ? _subacStatusText(subac)
                                    : _statusText(
                                        status,
                                        isThisReciterDownloading
                                            ? progress
                                            : null,
                                      ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: onBar.withValues(alpha: 0.7),
                                    ),
                              ),
                            ),
                            // The speed recitation is running at, called out
                            // plainly right below the reciter's name so the
                            // reader can always see which rate a page-edge
                            // double tap (or Auto Scroll's speed control) left
                            // playback at — during a Subac session too, where
                            // it also scales the silent phases. Shown only
                            // once it is off the ordinary 1×, so that common
                            // case reads exactly as it always did. The whole
                            // bar watches [PlaybackStateRepository], so this
                            // updates the instant the speed changes.
                            if (status.speed != 1.0) ...[
                              const SizedBox(width: AppSpacing.sm),
                              _SpeedBadge(
                                label: '${_formatSpeed(status.speed)}×',
                                color: onBar,
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                // The chevron cueing that the whole bar is tappable — it
                // opens the "Select a Qari" picker, which slides up from the
                // foot of the screen, so the arrow points up to match. Hidden
                // during a Subac session, where the bar tap is inert.
                if (!subacActive)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      end: AppSpacing.md,
                    ),
                    child: Icon(
                      FlutterRemix.arrow_up_s_line,
                      size: 18,
                      color: onBar.withValues(alpha: 0.7),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _statusText(
    PlaybackStatus status,
    AudioDownloadProgress? progress,
  ) {
    if (progress != null) {
      return 'Downloading ${progress.completed}/${progress.total}';
    }
    if (status.reciter == null) return 'Tap to choose a reciter';
    // The speed, when it is off 1×, is shown as its own badge beside this
    // text (see [_SpeedBadge] in `build`) rather than appended here.
    return switch (status.state) {
      PlaybackState.playing => 'Playing',
      PlaybackState.paused => 'Paused',
      PlaybackState.preparing => 'Preparing…',
      PlaybackState.stopped => 'Ready to play',
    };
  }

  static String _formatSpeed(double speed) => speed == speed.roundToDouble()
      ? speed.toStringAsFixed(0)
      : speed.toString();

  static String _subacStatusText(SubacController subac) {
    if (subac.isPaused) return 'Subac paused';
    return switch (subac.phase) {
      SubacPhase.reciterPlaying => 'Subac — listen',
      SubacPhase.userReading => 'Subac — your turn',
      SubacPhase.userReview => 'Subac — review',
      SubacPhase.completed => 'Subac complete',
      null => 'Subac',
    };
  }
}

/// The small "1.5×" / "2×" pill the reciter bar shows just below the reciter
/// name whenever recitation is set to anything other than the ordinary 1×,
/// so the active speed is always visible at a glance rather than only as the
/// brief arrow the page edge flashes.
class _SpeedBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _SpeedBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
