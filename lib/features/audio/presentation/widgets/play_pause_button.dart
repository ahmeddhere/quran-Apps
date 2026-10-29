import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/widgets/progress_gauge.dart';
import '../../domain/audio_download_progress.dart';

/// The one play/pause control every part of the reader that can start audio
/// shares — [ReaderReciterBar]'s own button (playing whatever page is on
/// screen) and the ayah action toolbar's (playing one specific, selected
/// ayah) render two separate icons on screen, but both are this exact
/// widget: same icon logic, same progress ring, same disabled-while-
/// downloading rule. Neither place hand-rolls its own version, so the two
/// can never again drift into behaving differently for what is, underneath,
/// the very same shared playback session.
///
/// [fillColor] switches between the reciter bar's filled-circle look
/// (non-null) and the ayah toolbar's plain icon-in-a-pill look (null) —
/// the one visual difference between the two contexts. Everything that
/// decides *what the button does* is identical either way.
class PlayPauseButton extends StatelessWidget {
  final bool isPlaying;

  /// This button's own action's download progress — null when nothing is
  /// downloading for it right now. Pass null (not some other action's
  /// progress) unless it truly belongs to *this* button, since a non-null
  /// value both draws the ring and disables the tap: a second tap mid-run
  /// would only start a competing check over the same files.
  final AudioDownloadProgress? progress;

  final double size;
  final double iconSize;
  final Color iconColor;

  /// Non-null for a filled circle (the reciter bar); null for a plain icon
  /// matching the other buttons around it (the ayah action toolbar).
  final Color? fillColor;

  /// The progress ring's own colour, when [progress] is non-null. Defaults
  /// to [iconColor] — fine when there is no [fillColor] for it to sit on top
  /// of — but the reciter bar's filled circle needs its ring to read against
  /// the bar behind it instead, not the fill it circles.
  final Color? ringColor;

  final String tooltip;
  final VoidCallback onTap;

  const PlayPauseButton({
    super.key,
    required this.isPlaying,
    required this.progress,
    required this.size,
    required this.iconSize,
    required this.iconColor,
    this.fillColor,
    this.ringColor,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDownloading = progress != null;
    final icon = Icon(
      isPlaying ? FlutterRemix.pause_fill : FlutterRemix.play_fill,
      color: iconColor,
      size: iconSize,
    );
    final ring = ringColor ?? iconColor;

    // Mid-download the button gives way to the gauge itself — the percent in
    // the middle says what the icon can't, and there is nothing to tap yet.
    if (isDownloading) {
      return Tooltip(
        message: tooltip,
        child: ProgressGauge(
          value: progress!.fraction,
          size: size,
          color: ring,
        ),
      );
    }

    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (fillColor != null)
            Material(
              color: fillColor,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onTap,
                child: SizedBox.square(dimension: size - 8, child: icon),
              ),
            )
          else
            SizedBox.square(
              dimension: size,
              child: IconButton(
                padding: EdgeInsets.zero,
                iconSize: iconSize,
                tooltip: tooltip,
                onPressed: onTap,
                icon: icon,
              ),
            ),
        ],
      ),
    );
  }
}
