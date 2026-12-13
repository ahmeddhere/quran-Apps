import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/reader_chrome_tokens.dart';
import '../../../../l10n/l10n.dart';
import 'reader_glass_capsule.dart';

/// The top bar of the reading screens — Hadith, Fiqh, Adkar, an ayah's
/// translation — and of Tasbih: the Mushaf reader's floating glass capsule (see
/// `ReaderTopBar`) holding the screen's own title and actions.
/// Lists, indexes and every other screen keep the navy [AppBar].
///
/// No back arrow or close button: the system's back button or gesture leaves
/// the screen. The row inside is a real [AppBar], so the title and actions
/// behave as they do in any other; only its surface is the capsule's.
///
/// Give the [Scaffold] `extendBodyBehindAppBar: true`, so the page's paper
/// runs to the top of the screen behind the glass. Its `SheetBody` then keeps
/// the content below the bar, or lets it scroll behind (see
/// `SheetBody.behindAppBar`).
class GlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  final Widget? title;
  final double? titleSpacing;
  final List<Widget>? actions;

  /// The whole row inside the capsule, in place of [title] and [actions] —
  /// for a bar laid out like the Mushaf's, around a search pill.
  final Widget? child;

  /// Tabs, set on the page's paper under the capsule.
  final PreferredSizeWidget? bottom;

  const GlassAppBar({
    super.key,
    this.title,
    this.titleSpacing,
    this.actions,
    this.child,
    this.bottom,
  }) : assert(
         child == null || (title == null && actions == null),
         'child replaces title and actions.',
       );

  static const double _barHeight =
      ReaderChromeSizes.capsuleGap +
      ReaderChromeSizes.capsuleHeight +
      ReaderChromeSizes.capsuleGap;

  /// The band at the top of the screen the bar covers, status bar included —
  /// what a page scrolling behind it must leave clear above its first line.
  /// Right from a context above the [Scaffold] or inside its body.
  static double heightOf(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    // Inside the body the scaffold has already counted the bar in.
    final inBody =
        Scaffold.maybeOf(context)?.widget.extendBodyBehindAppBar ?? false;
    return inBody ? top : top + _barHeight;
  }

  @override
  Size get preferredSize =>
      Size.fromHeight(_barHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    final icons = IconThemeData(color: ink, size: ReaderChromeSizes.topBarIcon);
    final onDark = theme.brightness == Brightness.dark;
    final bottom = this.bottom;
    final child = this.child;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // The status bar sits on the page's paper, not on the navy frame.
      value: (theme.appBarTheme.systemOverlayStyle ?? SystemUiOverlayStyle.dark)
          .copyWith(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: onDark
                ? Brightness.light
                : Brightness.dark,
            statusBarBrightness: theme.brightness,
          ),
      child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ReaderChromeSizes.capsuleMargin,
                vertical: ReaderChromeSizes.capsuleGap,
              ),
              child: ReaderGlassCapsule(
                colors: ReaderChromeColors.of(context),
                height: ReaderChromeSizes.capsuleHeight,
                // In the interface language's direction, as the Mushaf's bar is,
                // whatever the page's own: its Arabic text pins it
                // right-to-left even in Somali and English.
                child: InterfaceDirectionality(
                  child: child != null
                      ? Material(
                          type: MaterialType.transparency,
                          child: IconTheme(
                            data: icons,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: ReaderChromeSizes.capsulePadding,
                              ),
                              child: child,
                            ),
                          ),
                        )
                      : AppBar(
                          primary: false,
                          forceMaterialTransparency: true,
                          toolbarHeight: ReaderChromeSizes.capsuleHeight,
                          foregroundColor: ink,
                          iconTheme: icons,
                          actionsIconTheme: icons,
                          titleTextStyle: theme.textTheme.titleMedium?.copyWith(
                            color: ink,
                            fontWeight: FontWeight.w700,
                          ),
                          actionsPadding: const EdgeInsetsDirectional.only(
                            end: ReaderChromeSizes.capsulePadding,
                          ),
                          automaticallyImplyLeading: false,
                          title: title,
                          titleSpacing: titleSpacing,
                          actions: actions,
                        ),
                ),
              ),
            ),
            if (bottom != null)
              Material(type: MaterialType.transparency, child: bottom),
          ],
        ),
      ),
    );
  }
}
