import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_palette.dart';
import 'app_tokens.dart';
import 'app_transitions.dart';
import 'mushaf_colors.dart';

/// The app's two themes.
///
/// Everything a widget needs is resolved from the theme: Material's own
/// [ColorScheme] and [TextTheme] for type, colour and component defaults, the
/// [AppColors] extension for the navy frame and status colours, and the
/// [MushafColors] extension for the Mushaf page. No widget branches on
/// [Brightness] itself.
///
/// ## Layout of colour: a navy frame around a cream paper sheet
///
/// Every screen is the brand navy at its edges — status bar, app bar and the
/// ground behind the content ([ThemeData.scaffoldBackgroundColor]) — with its
/// body on a white sheet with rounded top corners (`SheetBody`). So text is
/// only ever white on navy (the app bar) or navy ink on white (everything
/// else), never dark ink on the dark frame.
///
/// ## Colour roles
///
/// * **primary** — navy: every button, switch, link, focus ring, selected
///   tab and selected destination. The only accent in the app.
/// * **secondary / tertiary** — also navy, on purpose: Material components
///   that reach for them (a selected chip, a segmented button) wear the same
///   colour as everything else instead of introducing a second accent.
/// * **surface** — cream paper: the sheet and every reading page; cards,
///   menus, dialogs and bottom sheets are the raised paper one step lighter
///   (`surfaceContainerLowest`). The other `surfaceContainer*` steps are the
///   parchment fills used *on* paper.
/// * **error** on the scheme; **success / warning / info** and the frame on
///   [AppColors].
class AppTheme {
  const AppTheme._();

  static const ColorScheme _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppPalette.navy,
    onPrimary: AppPalette.white,
    primaryContainer: AppPalette.navyTint,
    onPrimaryContainer: AppPalette.navy,
    secondary: AppPalette.navy,
    onSecondary: AppPalette.white,
    secondaryContainer: AppPalette.navyTint,
    onSecondaryContainer: AppPalette.navy,
    tertiary: AppPalette.navy,
    onTertiary: AppPalette.white,
    tertiaryContainer: AppPalette.navyTint,
    onTertiaryContainer: AppPalette.navy,
    error: AppPalette.error,
    onError: AppPalette.white,
    errorContainer: AppPalette.errorContainer,
    onErrorContainer: AppPalette.onErrorContainer,
    surface: AppPalette.paper,
    onSurface: AppPalette.ink,
    onSurfaceVariant: AppPalette.slate,
    surfaceDim: AppPalette.mistHighest,
    surfaceBright: AppPalette.paperRaised,
    surfaceContainerLowest: AppPalette.paperRaised,
    surfaceContainerLow: AppPalette.mistLow,
    surfaceContainer: AppPalette.mist,
    surfaceContainerHigh: AppPalette.mistHigh,
    surfaceContainerHighest: AppPalette.mistHighest,
    outline: AppPalette.outline,
    outlineVariant: AppPalette.hairline,
    shadow: AppPalette.navy,
    scrim: AppPalette.navy,
    inverseSurface: AppPalette.navy,
    onInverseSurface: AppPalette.white,
    inversePrimary: AppPalette.navyTint,
    surfaceTint: Colors.transparent,
  );

  /// Dark: `primary` is the *ink* of interaction (icons, links, numerals,
  /// a selected row's text) and must be legible on every dark surface, so it
  /// is the off-white text colour; the navy appears as the fill of filled
  /// controls through `primaryContainer` / [AppColors.actionFill]. Gold is
  /// `secondary` — the selection accent.
  static const ColorScheme _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: AppPalette.inkNight,
    onPrimary: AppPalette.nightBackground,
    primaryContainer: AppPalette.activeNavy,
    onPrimaryContainer: AppPalette.inkNight,
    secondary: AppPalette.gold,
    onSecondary: AppPalette.nightBackground,
    secondaryContainer: AppPalette.nightElevated,
    onSecondaryContainer: AppPalette.gold,
    tertiary: AppPalette.slateNight,
    onTertiary: AppPalette.nightBackground,
    tertiaryContainer: AppPalette.activeNavy,
    onTertiaryContainer: AppPalette.inkNight,
    error: AppPalette.errorNight,
    onError: AppPalette.onErrorNight,
    errorContainer: AppPalette.errorContainerNight,
    onErrorContainer: AppPalette.onErrorContainerNight,
    surface: AppPalette.nightBackground,
    onSurface: AppPalette.inkNight,
    onSurfaceVariant: AppPalette.slateNight,
    surfaceDim: AppPalette.nightBackground,
    surfaceBright: AppPalette.nightElevated,
    surfaceContainerLowest: AppPalette.nightCard,
    surfaceContainerLow: AppPalette.nightCard,
    surfaceContainer: AppPalette.nightCard,
    surfaceContainerHigh: AppPalette.nightElevated,
    surfaceContainerHighest: AppPalette.nightBorder,
    outline: AppPalette.activeNavy,
    outlineVariant: AppPalette.nightBorder,
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: AppPalette.inkNight,
    onInverseSurface: AppPalette.nightBackground,
    inversePrimary: AppPalette.navy,
    surfaceTint: Colors.transparent,
  );

  /// Type scale. Sizes, weights and leading only — colours come from the
  /// scheme, which [ThemeData] merges in for the active brightness.
  ///
  /// The whole scale is spelled out so no screen reaches for a bare
  /// `fontSize:`. Each step has one job:
  ///
  /// * display — a single large figure (the Tasbih count, the Qibla bearing).
  /// * headline — a screen's hero line (a Surah name over its page).
  /// * title — app bars (L), row titles (M), section and card titles (S).
  /// * body — reading text (L), ordinary text (M), every secondary line (S).
  /// * label — buttons (L), chips and tabs (M), pills and overlines (S).
  ///
  /// `bodySmall` is 13 rather than Material's 12: it carries the secondary
  /// line of every index row, and 12 is below the comfortable floor for body
  /// text on a handset. `labelSmall` is 11 and only ever set in a heavy
  /// weight, for the same reason.
  static const TextTheme _textTheme = TextTheme(
    displayMedium: TextStyle(
      fontSize: 44,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.5,
      height: 1.1,
    ),
    displaySmall: TextStyle(
      fontSize: 34,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.25,
      height: 1.15,
    ),
    headlineSmall: TextStyle(
      fontSize: 24,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.2,
      height: 1.25,
    ),
    titleLarge: TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.2,
      height: 1.2,
    ),
    titleMedium: TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
      height: 1.3,
    ),
    titleSmall: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
      height: 1.3,
    ),
    bodyLarge: TextStyle(fontSize: 16, height: 1.5),
    bodyMedium: TextStyle(fontSize: 14, height: 1.45),
    bodySmall: TextStyle(fontSize: 13, height: 1.35, letterSpacing: 0.1),
    labelLarge: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.2,
    ),
    labelMedium: TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.3,
    ),
    labelSmall: TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.5,
    ),
  );

  static ThemeData get light => _build(
    scheme: _lightScheme,
    mushafColors: MushafColors.light,
    appColors: AppColors.light,
  );

  static ThemeData get dark => _build(
    scheme: _darkScheme,
    mushafColors: MushafColors.dark,
    appColors: AppColors.dark,
  );

  static ThemeData _build({
    required ColorScheme scheme,
    required MushafColors mushafColors,
    required AppColors appColors,
  }) {
    final isDark = scheme.brightness == Brightness.dark;
    final surface = scheme.surface;
    final frame = appColors.frame;
    final onFrame = appColors.onFrame;
    // The fill of a filled control — navy by day, the lighter active navy at
    // night — and the selection accent (navy by day, gold at night).
    final actionFill = appColors.actionFill;
    final onActionFill = appColors.onActionFill;
    final accent = appColors.accent;
    final textTheme = _textTheme.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );

    // Dialogs, sheets and menus: one lift above the sheet in both themes —
    // raised paper by day, a lighter navy at night — so they read as
    // floating over it.
    final raised = isDark
        ? scheme.surfaceContainerHigh
        : scheme.surfaceContainerLowest;

    // The status bar is part of the navy frame (light icons in both themes);
    // the navigation bar continues the paper sheet at the bottom edge. The
    // reader overrides both with its own.
    final overlayStyle = SystemUiOverlayStyle.light.copyWith(
      statusBarColor: frame,
      systemNavigationBarColor: surface,
      systemNavigationBarIconBrightness: isDark
          ? Brightness.light
          : Brightness.dark,
      systemNavigationBarDividerColor: Colors.transparent,
    );

    // Every rounded-rectangle control shares one shape.
    // One shape for every button, chip and field: a 12dp corner.
    const controlShape = RoundedRectangleBorder(borderRadius: AppRadius.medium);
    const buttonMinSize = Size(64, AppSizes.minTapTarget);
    const buttonPadding = EdgeInsets.symmetric(horizontal: AppSpacing.xl);

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      // The navy frame; each screen's body sits on a paper `SheetBody`.
      scaffoldBackgroundColor: frame,
      canvasColor: surface,
      textTheme: textTheme,
      // Material's ripple, not the M3 sparkle: a calm, even press under a
      // finger reads better on paper than a glittering one.
      splashFactory: InkRipple.splashFactory,
      hoverColor: scheme.onSurface.withValues(alpha: AppOpacity.hover),
      focusColor: scheme.primary.withValues(alpha: AppOpacity.focus),
      highlightColor: Colors.transparent,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      pageTransitionsTheme: AppTransitions.pageTransitionsTheme,
      // The app bar is the frame: navy, white title and icons, no divider.
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: frame,
        surfaceTintColor: Colors.transparent,
        foregroundColor: onFrame,
        iconTheme: IconThemeData(color: onFrame, size: AppIconSize.appBar),
        actionsIconTheme: IconThemeData(
          color: onFrame,
          size: AppIconSize.appBar,
        ),
        titleTextStyle: textTheme.titleLarge?.copyWith(color: onFrame),
        systemOverlayStyle: overlayStyle,
      ),
      iconTheme: IconThemeData(
        color: scheme.onSurfaceVariant,
        size: AppIconSize.appBar,
      ),
      tabBarTheme: _tabBarTheme(scheme, accent),
      dividerTheme: DividerThemeData(
        thickness: 1,
        space: 1,
        // outlineVariant at full strength — already the scheme's subtlest
        // separator; any alpha on top drops it below 1.5:1, where it stops
        // reading as a rule at all on a 114-row list.
        color: scheme.outlineVariant,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        selectedColor: scheme.primary,
        selectedTileColor: appColors.tint,
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.xl,
        ),
        minVerticalPadding: AppSpacing.sm,
        horizontalTitleGap: AppSpacing.lg,
        titleTextStyle: textTheme.titleMedium,
        subtitleTextStyle: textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        leadingAndTrailingTextStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      cardTheme: CardThemeData(
        // White by day, one lift above the sheet at night.
        color: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        // A hairline instead of a shadow: flat and quiet, so the navy frame
        // stays the only strong shape on screen.
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.medium,
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: raised,
        // The M3 elevation tint pushes a dialog toward the primary hue; the
        // raised tone above already carries the elevation.
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.large),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        actionsPadding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
      ),
      // Every menu in the app is this sheet, so its surface is described once
      // here rather than passed down from whichever bar it was opened from.
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: raised,
        modalBackgroundColor: raised,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        modalBarrierColor: scheme.scrim.withValues(alpha: isDark ? 0.6 : 0.4),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
        clipBehavior: Clip.antiAlias,
        // Material's own handle, which brings its drag semantics and a
        // "dismiss" action with it.
        showDragHandle: true,
        dragHandleColor: scheme.outlineVariant,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: raised,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shadowColor: scheme.shadow.withValues(alpha: 0.2),
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.medium,
          side: BorderSide(color: scheme.outlineVariant),
        ),
        textStyle: textTheme.bodyMedium,
        labelTextStyle: WidgetStatePropertyAll(textTheme.bodyMedium),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(raised),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: AppRadius.medium,
              side: BorderSide(color: scheme.outlineVariant),
            ),
          ),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: AppRadius.small,
        ),
        textStyle: textTheme.bodySmall?.copyWith(
          color: scheme.onInverseSurface,
        ),
        waitDuration: const Duration(milliseconds: 500),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainer,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        hintStyle: textTheme.bodyLarge?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        // Filled and borderless at rest — a mist field on white — with the
        // navy ring only when it has focus.
        border: const OutlineInputBorder(
          borderRadius: AppRadius.medium,
          borderSide: BorderSide.none,
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: AppRadius.medium,
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.medium,
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppRadius.small,
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: AppRadius.small,
          borderSide: BorderSide(color: scheme.error, width: 2),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.small,
          borderSide: BorderSide(
            color: scheme.onSurface.withValues(
              alpha: AppOpacity.disabledContainer,
            ),
          ),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: scheme.primary,
        selectionColor: scheme.primary.withValues(alpha: 0.24),
        selectionHandleColor: scheme.primary,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: actionFill,
          foregroundColor: onActionFill,
          minimumSize: const Size.fromHeight(AppSizes.minTapTarget),
          padding: buttonPadding,
          shape: controlShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: controlShape,
          foregroundColor: scheme.primary,
          side: BorderSide(color: scheme.primary),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: buttonMinSize,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          shape: controlShape,
          foregroundColor: scheme.primary,
          textStyle: textTheme.labelLarge,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: controlShape,
          elevation: 0,
          // Not a second button style: an ElevatedButton is drawn exactly
          // as a FilledButton, so the app has one primary button.
          backgroundColor: actionFill,
          foregroundColor: onActionFill,
          textStyle: textTheme.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size.square(AppSizes.minTapTarget),
          iconSize: AppIconSize.appBar,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: actionFill,
        foregroundColor: onActionFill,
        elevation: 2,
        focusElevation: 2,
        hoverElevation: 3,
        highlightElevation: 2,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.large),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          minimumSize: const Size(0, AppSizes.minTapTarget),
          selectedBackgroundColor: actionFill,
          selectedForegroundColor: onActionFill,
          side: BorderSide(color: scheme.outlineVariant),
          shape: controlShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: isDark ? scheme.surfaceContainer : scheme.surface,
        selectedColor: actionFill,
        disabledColor: scheme.onSurface.withValues(
          alpha: AppOpacity.disabledContainer,
        ),
        checkmarkColor: onActionFill,
        labelStyle: textTheme.labelMedium?.copyWith(color: scheme.onSurface),
        secondaryLabelStyle: textTheme.labelMedium?.copyWith(
          color: onActionFill,
        ),
        side: BorderSide(color: scheme.outlineVariant),
        shape: controlShape,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        iconTheme: IconThemeData(
          color: scheme.onSurfaceVariant,
          size: AppIconSize.small,
        ),
      ),
      switchTheme: SwitchThemeData(
        // Navy when on; a mist track with a slate outline when off.
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return scheme.onSurface.withValues(
              alpha: AppOpacity.disabledContainer,
            );
          }
          return states.contains(WidgetState.selected)
              ? actionFill
              : scheme.surfaceContainerHighest;
        }),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return scheme.onSurface.withValues(alpha: AppOpacity.disabled);
          }
          return states.contains(WidgetState.selected)
              ? onActionFill
              : scheme.outline;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.transparent
              : scheme.outline,
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return scheme.onSurface.withValues(alpha: AppOpacity.disabled);
          }
          return states.contains(WidgetState.selected)
              ? accent
              : scheme.onSurfaceVariant;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? accent
              : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(appColors.onAccent),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppSpacing.xs)),
        ),
        side: BorderSide(color: scheme.onSurfaceVariant, width: 2),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: isDark ? accent : actionFill,
        inactiveTrackColor: scheme.surfaceContainerHighest,
        thumbColor: isDark ? accent : actionFill,
        overlayColor: scheme.primary.withValues(alpha: AppOpacity.pressed),
        valueIndicatorColor: scheme.inverseSurface,
        valueIndicatorTextStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHighest,
        circularTrackColor: Colors.transparent,
        linearMinHeight: 4,
        borderRadius: const BorderRadius.all(Radius.circular(2)),
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: accent,
        textColor: appColors.onAccent,
        textStyle: textTheme.labelSmall,
      ),
      expansionTileTheme: ExpansionTileThemeData(
        iconColor: scheme.primary,
        collapsedIconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        collapsedTextColor: scheme.onSurface,
        shape: const Border(),
        collapsedShape: const Border(),
        expansionAnimationStyle: AnimationStyle(
          duration: AppMotion.standard,
          curve: AppMotion.enter,
          reverseDuration: AppMotion.fast,
          reverseCurve: AppMotion.exit,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        actionTextColor: isDark ? AppPalette.navy : scheme.inversePrimary,
        elevation: 2,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.small),
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
      ),
      extensions: [mushafColors, appColors],
    );
  }

  /// Tabs take their colours from the scheme rather than fixed greens and
  /// greys, so the accent is the same hue in both themes and the unselected
  /// label keeps a legible contrast instead of a fixed 54%/60% black or white.
  static TabBarThemeData _tabBarTheme(ColorScheme scheme, Color accent) {
    const labelStyle = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.8,
    );
    return TabBarThemeData(
      labelColor: scheme.primary,
      unselectedLabelColor: scheme.onSurfaceVariant,
      // The selected tab's underline is the selection accent — navy by day,
      // gold at night.
      indicatorColor: accent,
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: Colors.transparent,
      labelStyle: labelStyle,
      unselectedLabelStyle: labelStyle,
      overlayColor: WidgetStatePropertyAll(
        scheme.primary.withValues(alpha: AppOpacity.subtleFill),
      ),
    );
  }
}
