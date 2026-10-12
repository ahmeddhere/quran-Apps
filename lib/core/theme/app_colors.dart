import 'package:flutter/material.dart';

import 'app_palette.dart';

/// Colours Material's [ColorScheme] has no slot for:
///
/// * the **frame** — the navy every screen is set in (status bar, app bar,
///   the ground around the white sheet) and the ink drawn on it;
/// * **success / warning / info**, each as the same four roles the scheme
///   gives `error` (ink, ink-on, container, ink-on-container) so a status
///   reads identically whichever one it is.
///
/// Registered on both themes; resolve with [AppColors.of]. Error stays on the
/// [ColorScheme], where Material's own components already look for it.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  /// The navy frame, and the white ink drawn directly on it.
  final Color frame;
  final Color onFrame;

  /// Secondary ink on the frame — an unselected tab in an app bar, a hint
  /// in an app-bar search field.
  final Color onFrameMuted;

  /// The fill of a filled control (button, switch track, selected chip, the
  /// play button) and the ink on it. Navy by day; the lighter active navy at
  /// night, where the brand navy would vanish into the background.
  final Color actionFill;
  final Color onActionFill;

  /// The selection accent — a selected tab's underline, the selected nav
  /// destination, a radio, the selected ayah's mark. Navy by day, gold at
  /// night. Used sparingly: it means "this one", never "tap here".
  final Color accent;
  final Color onAccent;

  /// The one wash behind a selected row or an icon tile, solid so text over
  /// it is measured exactly. Replaces the per-widget `primary` at 10%/18%.
  final Color tint;

  final Color success;
  final Color onSuccess;
  final Color successContainer;
  final Color onSuccessContainer;

  final Color warning;
  final Color onWarning;
  final Color warningContainer;
  final Color onWarningContainer;

  final Color info;
  final Color onInfo;
  final Color infoContainer;
  final Color onInfoContainer;

  const AppColors({
    required this.frame,
    required this.onFrame,
    required this.onFrameMuted,
    required this.actionFill,
    required this.onActionFill,
    required this.accent,
    required this.onAccent,
    required this.tint,
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.onWarning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.info,
    required this.onInfo,
    required this.infoContainer,
    required this.onInfoContainer,
  });

  static const AppColors light = AppColors(
    frame: AppPalette.navy,
    onFrame: AppPalette.white,
    // White at 72% over navy: 10:1.
    onFrameMuted: Color(0xB8FFFFFF),
    actionFill: AppPalette.navy,
    onActionFill: AppPalette.white,
    accent: AppPalette.navy,
    onAccent: AppPalette.white,
    tint: AppPalette.navyTint,
    success: AppPalette.success,
    onSuccess: AppPalette.white,
    successContainer: AppPalette.successContainer,
    onSuccessContainer: AppPalette.onSuccessContainer,
    warning: AppPalette.warning,
    onWarning: AppPalette.white,
    warningContainer: AppPalette.warningContainer,
    onWarningContainer: AppPalette.onWarningContainer,
    info: AppPalette.info,
    onInfo: AppPalette.white,
    infoContainer: AppPalette.infoContainer,
    onInfoContainer: AppPalette.onInfoContainer,
  );

  static const AppColors dark = AppColors(
    // The brand navy as the app-bar band, a step of hue above the
    // background beneath it.
    frame: AppPalette.navy,
    onFrame: AppPalette.inkNight,
    onFrameMuted: Color(0xB8F7F4EA),
    actionFill: AppPalette.activeNavy,
    onActionFill: AppPalette.inkNight,
    accent: AppPalette.gold,
    onAccent: AppPalette.nightBackground,
    // activeNavy at ~30% over a card: 12.7:1 under the off-white text.
    tint: Color(0xFF222A4A),
    success: AppPalette.successNight,
    onSuccess: AppPalette.onSuccessNight,
    successContainer: AppPalette.successContainerNight,
    onSuccessContainer: AppPalette.onSuccessContainerNight,
    warning: AppPalette.warningNight,
    onWarning: AppPalette.onWarningNight,
    warningContainer: AppPalette.warningContainerNight,
    onWarningContainer: AppPalette.onWarningContainerNight,
    info: AppPalette.infoNight,
    onInfo: AppPalette.onInfoNight,
    infoContainer: AppPalette.infoContainerNight,
    onInfoContainer: AppPalette.onInfoContainerNight,
  );

  /// The palette registered on the theme in scope, falling back to the one
  /// matching its brightness under a bare [ThemeData] (e.g. a test harness).
  static AppColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  AppColors copyWith({
    Color? frame,
    Color? onFrame,
    Color? onFrameMuted,
    Color? actionFill,
    Color? onActionFill,
    Color? accent,
    Color? onAccent,
    Color? tint,
    Color? success,
    Color? onSuccess,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? warning,
    Color? onWarning,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? info,
    Color? onInfo,
    Color? infoContainer,
    Color? onInfoContainer,
  }) {
    return AppColors(
      frame: frame ?? this.frame,
      onFrame: onFrame ?? this.onFrame,
      onFrameMuted: onFrameMuted ?? this.onFrameMuted,
      actionFill: actionFill ?? this.actionFill,
      onActionFill: onActionFill ?? this.onActionFill,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      tint: tint ?? this.tint,
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
      warning: warning ?? this.warning,
      onWarning: onWarning ?? this.onWarning,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      info: info ?? this.info,
      onInfo: onInfo ?? this.onInfo,
      infoContainer: infoContainer ?? this.infoContainer,
      onInfoContainer: onInfoContainer ?? this.onInfoContainer,
    );
  }

  @override
  AppColors lerp(covariant AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      frame: mix(frame, other.frame),
      onFrame: mix(onFrame, other.onFrame),
      onFrameMuted: mix(onFrameMuted, other.onFrameMuted),
      actionFill: mix(actionFill, other.actionFill),
      onActionFill: mix(onActionFill, other.onActionFill),
      accent: mix(accent, other.accent),
      onAccent: mix(onAccent, other.onAccent),
      tint: mix(tint, other.tint),
      success: mix(success, other.success),
      onSuccess: mix(onSuccess, other.onSuccess),
      successContainer: mix(successContainer, other.successContainer),
      onSuccessContainer: mix(onSuccessContainer, other.onSuccessContainer),
      warning: mix(warning, other.warning),
      onWarning: mix(onWarning, other.onWarning),
      warningContainer: mix(warningContainer, other.warningContainer),
      onWarningContainer: mix(onWarningContainer, other.onWarningContainer),
      info: mix(info, other.info),
      onInfo: mix(onInfo, other.onInfo),
      infoContainer: mix(infoContainer, other.infoContainer),
      onInfoContainer: mix(onInfoContainer, other.onInfoContainer),
    );
  }
}
