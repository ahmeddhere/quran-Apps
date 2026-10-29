import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/progress_gauge.dart';
import '../../../../l10n/l10n.dart';
import '../../../audio/data/tafsir_audio_store.dart';
import '../../../audio/presentation/widgets/audio_mini_player_bar.dart';
import '../../../audio/presentation/widgets/play_pause_button.dart';
import '../../data/hadith_audio_controller.dart';

/// The Hadith reader's mini player, built from the Mushaf reader's
/// [AudioMiniPlayerBar] parts and laid out as it is: the same frosted
/// [MiniPlayerCard] and the same transport row — red Stop, previous/next
/// (hadith rather than ayah), the filled play/pause circle, Repeat, the
/// From → To range, and the speed pill. Kept short so it covers little of
/// the page: no title (the hadith is the one on screen), just a slim scrubber
/// between the elapsed and total time.
///
/// Driven by the app-wide [HadithAudioController], not a player of its own.
/// While the file is being fetched the play button gives way to its progress
/// gauge, as recitation's does; when it cannot be had, the scrubber's row
/// says why and Play tries again.
class HadithAudioPlayerBar extends StatelessWidget {
  final HadithAudioController controller;

  /// Plays the hadith before / after the one the player holds, turning the
  /// reader to it; null where there is none, which disables the button.
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  /// Opens the From → To range picker.
  final VoidCallback? onRange;

  const HadithAudioPlayerBar({
    super.key,
    required this.controller,
    this.onPrevious,
    this.onNext,
    this.onRange,
  });

  /// Whether the bar has anything to show — a hadith loading, playing,
  /// paused, or failed. Idle, the reader shows its headphone button instead.
  static bool isShownFor(HadithAudioController controller) =>
      controller.isActive || controller.phase == HadithAudioPhase.failed;

  /// Roughly how tall the bar stands, for the page to leave room under its
  /// last line.
  static const double height = 72;

  static String _format(Duration d) {
    final minutes = d.inMinutes.toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  /// Why the recording could not be had, in the reader's language.
  static String failureMessage(
    AppLocalizations l10n,
    HadithAudioController controller,
  ) {
    if (controller.playbackFailed) return l10n.audioPlaybackFailed;
    return switch (controller.failure) {
      TafsirDownloadFailure.notOnServer => l10n.hadithAudioNotRecorded,
      TafsirDownloadFailure.noInternet => l10n.hadithAudioNoInternet,
      TafsirDownloadFailure.tooSlow => l10n.tafsirTooSlow,
      TafsirDownloadFailure.serverUnavailable =>
        l10n.hadithAudioServerUnavailable,
      TafsirDownloadFailure.noSpace => l10n.hadithAudioNoSpace,
      TafsirDownloadFailure.interrupted ||
      TafsirDownloadFailure.unknown ||
      null => l10n.audioDownloadFailed,
    };
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    final l10n = context.l10n;
    // The same full-strength ink the Mushaf's mini player draws in.
    final onBar = scheme.onSurface;

    final phase = controller.phase;
    final playing = phase == HadithAudioPhase.playing;
    final loading = phase == HadithAudioPhase.loading;
    final failed = phase == HadithAudioPhase.failed;
    final duration = controller.duration;
    final seekable = !loading && !failed && duration > Duration.zero;
    var position = controller.position;
    if (position > duration) position = duration;

    final subtitleStyle = theme.textTheme.bodySmall?.copyWith(
      color: onBar.withValues(alpha: 0.6),
    );
    final timeStyle = subtitleStyle?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    // No title: the hadith is the one on the page. Above the transport sits
    // the scrubber between the two times — or, while the file loads or could
    // not be had, what is happening in its place.
    final Widget statusRow;
    if (failed || loading) {
      statusRow = Text(
        failed ? failureMessage(l10n, controller) : l10n.hadithAudioLoading,
        key: failed ? const Key('hadith-audio-error') : null,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall?.copyWith(
          color: failed ? scheme.error : onBar.withValues(alpha: 0.6),
        ),
      );
    } else {
      statusRow = Row(
        children: [
          Text(
            _format(position),
            key: const Key('hadith-audio-position'),
            style: timeStyle,
          ),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2,
                activeTrackColor: appColors.actionFill,
                inactiveTrackColor: onBar.withValues(alpha: 0.15),
                thumbColor: appColors.actionFill,
                overlayColor: appColors.actionFill.withValues(alpha: 0.12),
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              ),
              child: Slider(
                key: const Key('hadith-audio-slider'),
                value: seekable
                    ? position.inMilliseconds
                          .clamp(0, duration.inMilliseconds)
                          .toDouble()
                    : 0,
                max: seekable ? duration.inMilliseconds.toDouble() : 1,
                onChanged: seekable
                    ? (value) =>
                          controller.seek(Duration(milliseconds: value.toInt()))
                    : null,
              ),
            ),
          ),
          Text(
            _format(duration),
            key: const Key('hadith-audio-duration'),
            style: timeStyle,
          ),
        ],
      );
    }

    // The interface's direction, as the Mushaf's player reads — not the
    // hadith text's fixed right-to-left around it.
    return Directionality(
      textDirection: context.interfaceDirection,
      child: MiniPlayerCard(
        key: const Key('hadith-audio-bar'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 20,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: statusRow,
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                MiniPlayerTransportButton(
                  key: const Key('hadith-audio-stop'),
                  icon: FlutterRemix.stop_fill,
                  color: scheme.error,
                  size: AppIconSize.player,
                  tooltip: l10n.commonStop,
                  onTap: controller.stop,
                ),
                MiniPlayerTransportButton(
                  key: const Key('hadith-audio-previous'),
                  icon: FlutterRemix.skip_back_fill,
                  color: onBar,
                  size: AppIconSize.player,
                  tooltip: l10n.hadithAudioPrevious,
                  onTap: loading ? null : onPrevious,
                ),
                if (loading)
                  Tooltip(
                    message: l10n.hadithAudioLoading,
                    child: ProgressGauge(
                      key: const Key('hadith-audio-play-pause'),
                      value: controller.downloadFraction,
                      size: AppIconSize.playerPrimary,
                      color: appColors.actionFill,
                    ),
                  )
                else
                  PlayPauseButton(
                    key: const Key('hadith-audio-play-pause'),
                    isPlaying: playing,
                    progress: null,
                    size: AppIconSize.playerPrimary,
                    iconSize: AppIconSize.small,
                    iconColor: appColors.onActionFill,
                    fillColor: appColors.actionFill,
                    ringColor: appColors.actionFill,
                    tooltip: failed
                        ? l10n.commonRetry
                        : playing
                        ? l10n.commonPause
                        : l10n.commonPlay,
                    onTap: controller.togglePlayPause,
                  ),
                MiniPlayerTransportButton(
                  key: const Key('hadith-audio-next'),
                  icon: FlutterRemix.skip_forward_fill,
                  color: onBar,
                  size: AppIconSize.player,
                  tooltip: l10n.hadithAudioNext,
                  onTap: loading ? null : onNext,
                ),
                MiniPlayerRepeatButton(
                  key: const Key('hadith-audio-repeat'),
                  count: controller.eachRepeat,
                  color: onBar,
                  badgeColor: appColors.accent,
                  onBadge: appColors.onAccent,
                  onTap: controller.setEachRepeat,
                  tooltipFor: (count, next) =>
                      count == HadithAudioController.infiniteRepeat
                      ? l10n.hadithAudioRepeatInfinite
                      : count > 1
                      ? l10n.hadithAudioRepeatCount(count, next)
                      : l10n.hadithAudioRepeatOff,
                ),
                MiniPlayerTransportButton(
                  key: const Key('hadith-audio-range'),
                  icon: FlutterRemix.arrow_left_right_line,
                  color: onBar,
                  size: AppIconSize.player,
                  tooltip: l10n.hadithAudioRange,
                  onTap: onRange,
                ),
                MiniPlayerSpeedButton(
                  key: const Key('hadith-audio-speed'),
                  speed: controller.speed,
                  color: onBar,
                  onSurface: scheme.onSurface,
                  onTap: controller.cycleSpeed,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
