import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:just_audio/just_audio.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../../hadith/presentation/hadith_reader_colors.dart';

/// The current dhikr's recitation transport: rewind 5s, play/pause, a
/// scrubber with elapsed/total time, and a speed toggle — reads [player]'s
/// own streams directly rather than holding any playback state itself, so
/// it always reflects whatever the reader screen last loaded into it.
///
/// Drawn in [HadithReaderColors], the Adkar reader's paper palette, and at a
/// fixed [height] so the reader can keep its text clear of it.
class AdkarAudioPlayerBar extends StatefulWidget {
  final AudioPlayer player;

  /// Called for Play while nothing is loaded into [player] yet (or after a
  /// stop), so the reader can load what to recite first. Otherwise Play
  /// simply resumes [player].
  final VoidCallback? onPlay;

  /// Shows a close button at the end of the bar — the reader's way to stop
  /// and put its headphone button back.
  final VoidCallback? onClose;

  const AdkarAudioPlayerBar({
    super.key,
    required this.player,
    this.onPlay,
    this.onClose,
  });

  static const double height = 64;

  @override
  State<AdkarAudioPlayerBar> createState() => _AdkarAudioPlayerBarState();
}

class _AdkarAudioPlayerBarState extends State<AdkarAudioPlayerBar> {
  static const List<double> _speeds = [1, 1.25, 1.5, 0.75];

  int _speedIndex = 0;

  void _cycleSpeed() {
    setState(() => _speedIndex = (_speedIndex + 1) % _speeds.length);
    widget.player.setSpeed(_speeds[_speedIndex]);
  }

  void _rewind() {
    final target = widget.player.position - const Duration(seconds: 5);
    widget.player.seek(target.isNegative ? Duration.zero : target);
  }

  String _format(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  String _speedLabel(double speed) =>
      speed == speed.roundToDouble() ? '${speed.toInt()}x' : '${speed}x';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final timeStyle = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceMuted,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return StreamBuilder<PlayerState>(
      stream: widget.player.playerStateStream,
      builder: (context, stateSnapshot) {
        final playing = stateSnapshot.data?.playing ?? false;
        final processing = stateSnapshot.data?.processingState;
        final loading =
            processing == ProcessingState.loading ||
            processing == ProcessingState.buffering;

        return StreamBuilder<Duration?>(
          stream: widget.player.durationStream,
          builder: (context, durationSnapshot) {
            final duration = durationSnapshot.data ?? Duration.zero;

            return StreamBuilder<Duration>(
              stream: widget.player.positionStream,
              builder: (context, positionSnapshot) {
                var position = positionSnapshot.data ?? Duration.zero;
                if (position > duration) position = duration;
                final seekable = duration > Duration.zero;

                return Container(
                  height: AdkarAudioPlayerBar.height,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xs,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: colors.chipFill,
                    borderRadius: AppRadius.large,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(FlutterRemix.rewind_line),
                        color: colors.onChipFill,
                        tooltip: context.l10n.adkarBack5Seconds,
                        onPressed: seekable ? _rewind : null,
                      ),
                      Tooltip(
                        message: playing
                            ? context.l10n.commonPause
                            : context.l10n.commonPlay,
                        child: Material(
                          color: colors.buttonFill,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () {
                              if (playing) {
                                widget.player.pause();
                              } else if (widget.onPlay != null &&
                                  (processing == null ||
                                      processing == ProcessingState.idle ||
                                      processing ==
                                          ProcessingState.completed)) {
                                widget.onPlay!();
                              } else {
                                widget.player.play();
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              child: loading
                                  ? SizedBox(
                                      width: AppIconSize.appBar,
                                      height: AppIconSize.appBar,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: colors.onButtonFill,
                                      ),
                                    )
                                  : Icon(
                                      playing
                                          ? FlutterRemix.pause_fill
                                          : FlutterRemix.play_fill,
                                      color: colors.onButtonFill,
                                      size: AppIconSize.appBar,
                                    ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 3,
                                activeTrackColor: colors.buttonFill,
                                inactiveTrackColor: colors.onSurfaceMuted
                                    .withValues(alpha: 0.25),
                                thumbColor: colors.buttonFill,
                                overlayColor: colors.buttonFill.withValues(
                                  alpha: 0.12,
                                ),
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 6,
                                ),
                                overlayShape: const RoundSliderOverlayShape(
                                  overlayRadius: 14,
                                ),
                              ),
                              child: Slider(
                                value: position.inMilliseconds
                                    .clamp(0, duration.inMilliseconds)
                                    .toDouble(),
                                max: seekable
                                    ? duration.inMilliseconds.toDouble()
                                    : 1,
                                onChanged: seekable
                                    ? (value) => widget.player.seek(
                                        Duration(milliseconds: value.toInt()),
                                      )
                                    : null,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(_format(position), style: timeStyle),
                                  Text(_format(duration), style: timeStyle),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: _cycleSpeed,
                        style: TextButton.styleFrom(
                          foregroundColor: colors.onChipFill,
                          minimumSize: const Size(40, 32),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                          ),
                        ),
                        child: Text(_speedLabel(_speeds[_speedIndex])),
                      ),
                      if (widget.onClose case final onClose?)
                        IconButton(
                          icon: const Icon(FlutterRemix.close_line),
                          color: colors.onChipFill,
                          tooltip: context.l10n.commonClose,
                          onPressed: onClose,
                        ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
