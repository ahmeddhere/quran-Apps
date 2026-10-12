import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import '../theme/reader_chrome_tokens.dart';

/// The row of destinations inside a bottom-nav capsule.
///
/// The selected destination is a pill carrying its icon and label side by
/// side, so it takes twice the width of an unselected one; every other
/// destination is a bare icon. Widths ease between the two when the
/// selection moves, so the pill reads as travelling rather than jumping.
///
/// Laid out in the ambient [Directionality] — callers wrap it in the
/// interface language's direction.
class NavPillRow extends StatelessWidget {
  final int count;

  /// Null when no destination applies; every cell is then an equal share.
  final int? selectedIndex;

  final Widget Function(BuildContext context, int index) itemBuilder;

  const NavPillRow({
    super.key,
    required this.count,
    required this.selectedIndex,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.duration(context, AppMotion.standard);
    return LayoutBuilder(
      builder: (context, constraints) {
        final shares = count + (selectedIndex == null ? 0 : 1);
        final unit = constraints.maxWidth / shares;
        return Row(
          children: [
            for (var i = 0; i < count; i++)
              AnimatedContainer(
                duration: duration,
                curve: AppMotion.enter,
                width: i == selectedIndex ? unit * 2 : unit,
                child: itemBuilder(context, i),
              ),
          ],
        );
      },
    );
  }
}

/// One destination in a [NavPillRow]: a bare [glyph] when unselected; when
/// selected, a soft pill of [accent] holding the glyph and [label] inline.
class NavPillCell extends StatelessWidget {
  final Widget glyph;
  final String label;
  final String semanticLabel;
  final bool isSelected;

  /// The selection accent — the pill's wash and the label's ink.
  final Color accent;
  final VoidCallback onTap;

  const NavPillCell({
    super.key,
    required this.glyph,
    required this.label,
    required this.semanticLabel,
    required this.isSelected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.duration(context, AppMotion.press);

    final pill = DecoratedBox(
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: const BorderRadius.all(
          Radius.circular(ReaderChromeSizes.navPillHeight / 2),
        ),
      ),
      child: SizedBox(
        height: ReaderChromeSizes.navPillHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              glyph,
              const SizedBox(width: ReaderChromeSizes.bottomNavLabelGap),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  softWrap: false,
                  // Pinned to its own scale: the capsule is a fixed height
                  // with no room to grow with the system font size, and the
                  // screen reader announces [semanticLabel] either way.
                  textScaler: TextScaler.noScaling,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontSize: ReaderChromeSizes.bottomNavLabel,
                    height: 1.1,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      selected: isSelected,
      label: semanticLabel,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkResponse(
          onTap: onTap,
          containedInkWell: true,
          highlightShape: BoxShape.rectangle,
          child: Center(
            // Two different subtrees — a lone glyph against a glyph-and-label
            // pill — so they crossfade rather than cut.
            child: AnimatedSwitcher(
              duration: duration,
              switchInCurve: AppMotion.enter,
              switchOutCurve: AppMotion.exit,
              child: isSelected
                  ? KeyedSubtree(key: const ValueKey('selected'), child: pill)
                  : KeyedSubtree(
                      key: const ValueKey('unselected'),
                      child: glyph,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
