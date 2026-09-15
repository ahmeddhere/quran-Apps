import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/mushaf_colors.dart';
import '../../../quran/domain/quran_metadata_repository.dart';
import '../../../quran/domain/surah.dart';
import '../../data/audio_download_controller.dart';
import '../../data/playback_state_repository.dart';
import '../../domain/playback_speed.dart';
import '../../domain/playback_state.dart';
import '../audio_download_error_message.dart';
import 'play_pause_button.dart';
import 'reciter_picker_sheet.dart';

/// The reader's "Now Playing" mini player — what the headphone quick action
/// toggles: the Surah currently sounding, the active reciter, position and
/// duration, and full transport — stop, previous/next ayah, +/-10s seek,
/// play/pause, and a speed toggle — plus a small reciter icon that opens
/// [ReciterPickerSheet].
///
/// Reads [PlaybackStateRepository] and [AudioDownloadController] rather than
/// `AudioPlaybackService` directly, the same façade every other reader-side
/// playback widget goes through (see `ReaderReciterBar`), so this stays
/// decoupled from how playback and downloading are actually driven.
///
/// Shown in an idle state — no title, "Tap the reciter icon..." in place of
/// a name, every transport button but the reciter icon disabled — until a
/// reciter has been picked and [PlaybackStatus.reciter] is non-null.
class AudioMiniPlayerBar extends StatelessWidget {
  const AudioMiniPlayerBar({super.key, required this.pageNumber});

  /// The page whose first ayah play/pause jumps to when starting fresh —
  /// the same contract as `ReaderReciterBar.pageNumber`.
  final int pageNumber;

  static const double height = 116;

  void _openReciterPicker(BuildContext context) {
    unawaited(ReciterPickerSheet.show(context, pageNumber: pageNumber));
  }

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

  void _cycleSpeed(BuildContext context, double current) {
    final index = supportedPlaybackSpeeds.indexOf(current);
    final next =
        supportedPlaybackSpeeds[(index + 1) % supportedPlaybackSpeeds.length];
    unawaited(context.read<PlaybackStateRepository>().setSpeed(next));
  }

  @override
  Widget build(BuildContext context) {
    final colors = MushafColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final onBar = colors.onReaderBar;
    final status = context.watch<PlaybackStateRepository>().value;
    final progress = context.watch<AudioDownloadController>().progress;
    final hasReciter = status.reciter != null;
    final isPlaying = status.state == PlaybackState.playing;

    final ayah = status.currentAyah;
    final surah = ayah == null
        ? null
        : _surahByNumber(context.read<QuranMetadataRepository>(), ayah.surah);

    return Material(
      color: colors.readerBar,
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: 0.3),
      borderRadius: AppRadius.sheet,
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          surah?.transliteration ?? 'Quran',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(color: onBar, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          hasReciter
                              ? '${status.reciter!.name} · '
                                    '${_formatDuration(status.position)} / '
                                    '${_formatDuration(status.duration)}'
                              : 'Tap the reciter icon to choose a Qari',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: onBar.withValues(alpha: 0.7)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Semantics(
                    button: true,
                    label: 'Choose reciter',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => _openReciterPicker(context),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xs),
                        child: Icon(
                          FlutterRemix.user_voice_line,
                          color: onBar,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _TransportButton(
                    icon: FlutterRemix.stop_fill,
                    color: scheme.error,
                    tooltip: 'Stop',
                    onTap: hasReciter
                        ? () => context.read<PlaybackStateRepository>().stop()
                        : null,
                  ),
                  _TransportButton(
                    icon: FlutterRemix.skip_back_fill,
                    color: onBar,
                    tooltip: 'Previous',
                    onTap: hasReciter
                        ? () => context.read<PlaybackStateRepository>().previous()
                        : null,
                  ),
                  _TransportButton(
                    icon: FlutterRemix.rewind_fill,
                    color: onBar,
                    tooltip: 'Rewind 10s',
                    onTap: hasReciter
                        ? () => context.read<PlaybackStateRepository>().rewind()
                        : null,
                  ),
                  PlayPauseButton(
                    isPlaying: isPlaying,
                    progress: progress,
                    size: 44,
                    iconSize: 20,
                    iconColor: scheme.onPrimary,
                    fillColor: scheme.primary,
                    ringColor: scheme.primary,
                    tooltip: isPlaying ? 'Pause' : 'Play',
                    onTap: hasReciter
                        ? () => _togglePlayPause(context)
                        : () => _openReciterPicker(context),
                  ),
                  _TransportButton(
                    icon: FlutterRemix.speed_fill,
                    color: onBar,
                    tooltip: 'Fast-forward 10s',
                    onTap: hasReciter
                        ? () =>
                              context.read<PlaybackStateRepository>().fastForward()
                        : null,
                  ),
                  _TransportButton(
                    icon: FlutterRemix.skip_forward_fill,
                    color: onBar,
                    tooltip: 'Next',
                    onTap: hasReciter
                        ? () => context.read<PlaybackStateRepository>().next()
                        : null,
                  ),
                  _SpeedToggle(
                    speed: status.speed,
                    color: onBar,
                    onTap: hasReciter
                        ? () => _cycleSpeed(context, status.speed)
                        : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Surah? _surahByNumber(QuranMetadataRepository metadata, int number) {
    for (final surah in metadata.getSurahs()) {
      if (surah.number == number) return surah;
    }
    return null;
  }

  static String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

class _TransportButton extends StatelessWidget {
  const _TransportButton({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      icon: Icon(icon, color: disabled ? color.withValues(alpha: 0.35) : color),
    );
  }
}

/// The "1×" / "1.5×" pill cycling through `supportedPlaybackSpeeds` on tap —
/// the mini player's own speed toggle, matching `ReaderReciterBar`'s
/// read-only speed badge but tappable.
class _SpeedToggle extends StatelessWidget {
  const _SpeedToggle({required this.speed, required this.color, this.onTap});

  final double speed;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    final tint = disabled ? color.withValues(alpha: 0.35) : color;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: tint.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          '${_formatSpeed(speed)}×',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: tint,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  static String _formatSpeed(double speed) => speed == speed.roundToDouble()
      ? speed.toStringAsFixed(0)
      : speed.toString();
}
