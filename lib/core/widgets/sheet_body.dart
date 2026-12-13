import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// The cream paper sheet every screen's content sits on.
///
/// The app's layout of colour is a navy frame — status bar, app bar and the
/// scaffold behind them — around this one paper surface, whose rounded top
/// corners let the navy show around them. Wrap a [Scaffold]'s `body` in it;
/// the scaffold and app bar take the frame from the theme on their own.
///
/// Under a floating top bar (`GlassAppBar`, a scaffold with
/// [Scaffold.extendBodyBehindAppBar]) the paper fills the whole screen
/// instead, and no navy shows.
///
/// Everything inside resolves its ink against the paper ([ColorScheme.surface]),
/// so no content is ever dark text on the dark frame.
class SheetBody extends StatelessWidget {
  final Widget child;

  /// Overrides the sheet's fill — the reading screens (Hadith, Fiqh, Adkar)
  /// pass the Mushaf's paper so every page of text sits on the same ground.
  /// Defaults to [ColorScheme.surface].
  final Color? color;

  /// Under a floating top bar, lets [child] run up behind the glass: its own
  /// scroll view then leaves the bar's height clear above its first line.
  /// Otherwise [child] starts below the bar.
  final bool behindAppBar;

  const SheetBody({
    super.key,
    required this.child,
    this.color,
    this.behindAppBar = false,
  });

  @override
  Widget build(BuildContext context) {
    final floatingBar =
        Scaffold.maybeOf(context)?.widget.extendBodyBehindAppBar ?? false;
    // A Material, not a ColoredBox: list rows paint their ink ripples and
    // selected fill on the nearest Material, which a plain coloured box
    // between them and the scaffold would hide.
    return Material(
      color: color ?? Theme.of(context).colorScheme.surface,
      shape: floatingBar
          ? null
          : const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
      clipBehavior: Clip.antiAlias,
      child: floatingBar && !behindAppBar
          ? SafeArea(left: false, right: false, bottom: false, child: child)
          : child,
    );
  }
}
