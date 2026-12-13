import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/progress_gauge.dart';
import '../../../../l10n/l10n.dart';
import '../../../audio/data/tafsir_audio_store.dart';
import '../../../audio/presentation/widgets/audio_mini_player_bar.dart';
import '../../../audio/presentation/widgets/play_pause_button.dart';
import '../../../quran/presentation/quran_labels.dart';
import '../../data/hadith_audio_controller.dart';

/// The Hadith reader's mini player, built from the Mushaf reader's
/// [AudioMiniPlayerBar] parts and laid out exactly as it is: the same frosted
/// [MiniPlayerCard], the same bold title over a subtitle (the book and the
/// hadith's number, where recitation names the reciter, surah and ayah), and
/// the same transport row — red Stop, previous/next (hadith rather than
/// ayah), the filled play/pause circle, Repeat, the From → To range, and the
/// speed pill. Seeking within a hadith is the notification's, as for an ayah.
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
  /// last line — the Mushaf player's own, the two being laid out alike.
  static const double height = AudioMiniPlayerBar.height;

  /// Why the recording could not be had, in the reader's language.
  static String failureMessage(
    AppLocalizations l10n,
    HadithAudioController controller,
  ) {
    if (controller.playbackFailed) return l10n.audioPlaybackFailed;
    return switch (controller.failure) {
      TafsirDownloadFailure.notOnServer =>
        (controller.track?.explanation ?? false)
            ? l10n.hadithExplanationNotOnServer
            : l10n.hadithAudioNotRecorded,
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
    final track = controller.track;

    // The Mushaf player's head, line for line: the bold title — the book,
    // where recitation names its reciter — over the item being heard, the
    // hadith's number where recitation shows its surah and ayah. While the
    // file loads or could not be had, that second line says so instead.
    final bookName = track == null
        ? l10n.commonHadith
        : (l10n.localeName == 'ar' ? track.book.nameAr : track.book.nameEn);
    final subtitle = failed
        ? failureMessage(l10n, controller)
        : loading
        ? l10n.hadithAudioLoading
        : track == null
        ? null
        : localizeDigits(
            l10n.hadithAudioNumber(
              track.hadith.numberLabel(
                separator: l10n.localeName == 'ar' ? '، ' : ', ',
              )!,
            ),
            l10n,
          );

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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    (track?.explanation ?? false)
                        ? '$bookName (${l10n.hadithExplanationSheikh})'
                        : bookName,
                    key: const Key('hadith-audio-title'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: onBar,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle,
                      key: failed
                          ? const Key('hadith-audio-error')
                          : const Key('hadith-audio-subtitle'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: failed
                            ? scheme.error
                            : onBar.withValues(alpha: 0.6),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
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
