import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

/// A draggable slider, one stop per entry in [presets], with the current
/// multiplier spelled out at the trailing end — a knob the reader can drag
/// or tap anywhere along the track to land directly on a stop, snapping to
/// each preset rather than landing on an arbitrary value between them.
/// Shared by the audio mini player's own playback-speed control
/// (`AudioMiniPlayerBar`) and Auto Scroll's page-speed control
/// (`QuranReaderScreen`) — same widget, two different lists of presets, so
/// the two controls always look and behave like one feature.
class SpeedDial extends StatelessWidget {
  const SpeedDial({
    super.key,
    required this.presets,
    required this.current,
    required this.color,
    required this.onSurface,
    this.onSelect,
  });

  /// The stops on the track, in order — e.g. `supportedPlaybackSpeeds`.
  final List<double> presets;

  final double current;
  final Color color;

  /// The label's colour: always [onSurface] on a clearly visible background,
  /// rather than a faint tint of [color] — a low-contrast label here would be
  /// unreadable against whatever chrome the dial sits on.
  final Color onSurface;

  /// Called with the preset the knob was dragged or tapped to. Null disables
  /// the whole slider.
  final ValueChanged<double>? onSelect;

  static const double _trackWidth = 84;

  static String formatSpeed(double speed) => speed == speed.roundToDouble()
      ? speed.toStringAsFixed(0)
      : speed.toString();

  @override
  Widget build(BuildContext context) {
    final disabled = onSelect == null;
    final textColor = disabled ? onSurface.withValues(alpha: 0.4) : onSurface;
    final activeTrack = color.withValues(alpha: disabled ? 0.25 : 0.9);
    final inactiveTrack = color.withValues(alpha: disabled ? 0.1 : 0.3);

    // The nearest stop to [current] — a value that has drifted off the
    // list entirely (a stale persisted speed from a build with a different
    // preset set) still lands the knob somewhere sensible rather than at 0.
    var index = presets.indexOf(current);
    if (index == -1) {
      index = 0;
      var closest = (presets.first - current).abs();
      for (var i = 1; i < presets.length; i++) {
        final distance = (presets[i] - current).abs();
        if (distance < closest) {
          closest = distance;
          index = i;
        }
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.9),
        borderRadius: AppRadius.pill,
        border: Border.all(
          color: color.withValues(alpha: disabled ? 0.15 : 0.35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: _trackWidth,
            child: SliderTheme(
              data: SliderThemeData(
                trackHeight: 2,
                activeTrackColor: activeTrack,
                inactiveTrackColor: inactiveTrack,
                thumbColor: disabled ? color.withValues(alpha: 0.4) : color,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: SliderComponentShape.noOverlay,
                tickMarkShape: const RoundSliderTickMarkShape(),
                activeTickMarkColor: activeTrack,
                inactiveTickMarkColor: inactiveTrack,
              ),
              child: Slider(
                value: index.toDouble(),
                max: (presets.length - 1).toDouble(),
                divisions: presets.length - 1,
                label: '${formatSpeed(presets[index])}×',
                onChanged: disabled
                    ? null
                    : (value) => onSelect!(presets[value.round()]),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '${formatSpeed(current)}×',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: textColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
