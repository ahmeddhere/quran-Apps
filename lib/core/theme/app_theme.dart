import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_tokens.dart';
import 'mushaf_colors.dart';

/// The app's two themes.
///
/// Everything a widget needs is resolved from the theme: Material's own
/// [ColorScheme] and [TextTheme] for type, colour and component defaults, and
/// the [MushafColors] extension for the paper, chrome and band colours Material
/// has no name for. No widget branches on [Brightness] itself.
class AppTheme {
  const AppTheme._();

  /// Deep Mushaf green. Both schemes are derived from it, so the light and
  /// dark accents are the same hue at different tones rather than two
  /// unrelated greens.
  static const Color _seed = Color(0xFF1B5E4F);

  static const Color _lightSurface = Color(0xFFF7F5EF);
  static const Color _darkSurface = Color(0xFF1E1E1E);

  /// Type scale. Sizes, weights and leading only — colours come from the
  /// scheme, which [ThemeData] merges in for the active brightness.
  ///
  /// `bodySmall` is 13 rather than Material's 12: it carries the secondary line
  /// of every index row, and 12 is below the comfortable floor for body text on
  /// a handset.
  static const TextTheme _textTheme = TextTheme(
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
  );

  static ThemeData get light => _build(
    brightness: Brightness.light,
    background: _lightSurface,
    mushafColors: MushafColors.light,
  );

  static ThemeData get dark => _build(
    brightness: Brightness.dark,
    background: _darkSurface,
    mushafColors: MushafColors.dark,
    // Dark mode wants its flat near-black everywhere, including on Material
    // surfaces. Light mode keeps the seed-derived surface, which reads as
    // white paper against the cream scaffold.
    schemeSurface: _darkSurface,
  );

  /// [background] paints the scaffold and app bar; [schemeSurface] overrides
  /// `ColorScheme.surface` only where the theme wants Material surfaces to
  /// match it too.
  static ThemeData _build({
    required Brightness brightness,
    required Color background,
    required MushafColors mushafColors,
    Color? schemeSurface,
  }) {
    var scheme = ColorScheme.fromSeed(seedColor: _seed, brightness: brightness);
    if (schemeSurface != null) {
      scheme = scheme.copyWith(surface: schemeSurface);
    }

    final isDark = brightness == Brightness.dark;

    // One step above the scaffold, shared by every surface that floats over
    // it — dialogs, menus, snack bars. In dark mode that is the reader bar's
    // grey, so a menu reads the same wherever it was opened from.
    final raised = isDark ? mushafColors.readerBar : scheme.surface;

    // Status and navigation bars follow the scaffold, so the app is one colour
    // edge to edge. The reader overrides this with its own bar colour.
    final overlayStyle =
        (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
            .copyWith(
              statusBarColor: background,
              systemNavigationBarColor: background,
            );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      textTheme: _textTheme,
      // Material 3's own transition: the incoming screen fades forward rather
      // than sliding in from the edge, which suits opening a Mushaf better
      // than the platform default. iOS keeps its back-swipe transition.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        titleTextStyle: _textTheme.titleLarge?.copyWith(
          color: scheme.onSurface,
        ),
        systemOverlayStyle: overlayStyle,
      ),
      tabBarTheme: _tabBarTheme(scheme),
      dividerTheme: DividerThemeData(
        thickness: 1,
        space: 1,
        // outlineVariant at full strength. It is the scheme's own separator
        // tone and is already subtle; thinning it further with an alpha, as
        // this theme once did, drops it to roughly 1.3:1 against the surface,
        // which stops reading as a rule at all on a 114-row list.
        color: scheme.outlineVariant,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        titleTextStyle: _textTheme.titleMedium?.copyWith(
          color: scheme.onSurface,
        ),
        subtitleTextStyle: _textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: raised,
        // The M3 elevation tint pushes a dark dialog toward violet; the raised
        // grey above already carries the elevation.
        surfaceTintColor: Colors.transparent,
        titleTextStyle: _textTheme.titleLarge?.copyWith(
          color: scheme.onSurface,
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
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
        clipBehavior: Clip.antiAlias,
        // Material's own handle, which brings its drag semantics and a
        // "dismiss" action with it.
        showDragHandle: true,
        dragHandleColor: scheme.onSurfaceVariant.withValues(alpha: 0.4),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: AppRadius.small),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(AppSizes.minTapTarget),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.small),
          textStyle: _textTheme.labelLarge,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.small),
        contentTextStyle: _textTheme.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
      ),
      extensions: [mushafColors],
    );
  }

  /// Tabs take their colours from the scheme rather than fixed greens and
  /// greys, so the accent is the same hue in both themes and the unselected
  /// label keeps a legible contrast instead of a fixed 54%/60% black or white.
  static TabBarThemeData _tabBarTheme(ColorScheme scheme) {
    const labelStyle = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.8,
    );
    return TabBarThemeData(
      labelColor: scheme.primary,
      unselectedLabelColor: scheme.onSurfaceVariant,
      indicatorColor: scheme.primary,
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: Colors.transparent,
      labelStyle: labelStyle,
      unselectedLabelStyle: labelStyle,
      overlayColor: WidgetStatePropertyAll(
        scheme.primary.withValues(alpha: 0.06),
      ),
    );
  }
}
