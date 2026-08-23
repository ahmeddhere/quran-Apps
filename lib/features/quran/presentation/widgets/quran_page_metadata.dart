import 'package:flutter/material.dart';

import 'mushaf_binding_rules.dart';

/// Fixed margin metadata framing a Mushaf page: the Surah name at the
/// top-left, the Juz' at the top-right, and the page number in the bottom
/// margin — bottom-right on odd pages, bottom-left on even ones, so the folio
/// always sits on the outer corner of the spread as it does in print.
///
/// The two bands are laid out as siblings of [child], not stacked over it: the
/// page takes the height that is left and, being drawn with [BoxFit.contain],
/// simply scales down to fit. Nothing can therefore be printed underneath the
/// metadata, whatever the page's aspect ratio.
///
/// [MushafBindingRules] is the one thing that *is* stacked over the page: the
/// leaf's own printed edges, which have to cross the bands and the scan alike
/// to run the height of the page. It reads the same [pageNumber] the folio
/// does, so the ruling and the folio always agree about which side of the
/// spread this page is.
///
/// Every measurement is derived from the space the widget is given, so the
/// margins stay proportional from a small handset to a tablet while the
/// metadata keeps the same place on every page.
class QuranPageMetadata extends StatelessWidget {
  /// 1-based Mushaf page number; its parity decides the footer's side.
  final int pageNumber;

  /// Arabic name of the Surah this page belongs to, as recorded in the
  /// database.
  final String surahName;

  /// Juz' this page belongs to, as recorded in the database.
  final int juzNumber;

  /// The page itself, given whatever height the two bands leave over.
  final Widget child;

  const QuranPageMetadata({
    super.key,
    required this.pageNumber,
    required this.surahName,
    required this.juzNumber,
    required this.child,
  });

  /// Height of one band as a fraction of the page, then clamped so the margin
  /// is neither cramped on a short screen nor wasteful on a tall one.
  static const double _bandFraction = 0.042;
  static const double _minBand = 22;
  static const double _maxBand = 40;

  /// Horizontal inset, likewise proportional and clamped.
  static const double _insetFraction = 0.05;
  static const double _minInset = 12;
  static const double _maxInset = 40;

  /// Type size as a fraction of the band, so the text scales with the margin
  /// it sits in rather than overflowing it on a small screen.
  static const double _fontFraction = 0.42;
  static const double _minFontSize = 11;
  static const double _maxFontSize = 16;

  /// Gap keeping a long Surah name clear of the Juz' label.
  static const double _labelGap = 12;

  /// The total height a box needs if this widget is to leave exactly
  /// [contentHeight] for [child] once its own two bands are taken out — the
  /// inverse of the `constraints.maxHeight -> band` calculation [build]
  /// performs, for a caller (a fixed-extent list, primarily) that has to
  /// commit to an item's total height before the content it will wrap is
  /// known to fit inside it.
  static double totalHeightFor(double contentHeight) {
    // Solved directly rather than iterated: within the clamp's own range,
    // `total = content + 2 * (total * _bandFraction)` has one linear fixed
    // point; outside it, the band is simply the clamp's own bound, and total
    // follows from that directly. Checking the unclamped fixed point against
    // the bounds is equivalent to checking the clamped total's own band
    // against them, so this is exact, not an approximation.
    final unclamped = contentHeight * _bandFraction / (1 - 2 * _bandFraction);
    final band = unclamped.clamp(_minBand, _maxBand);
    return contentHeight + 2 * band;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // viewPadding, not padding: it keeps the gesture-bar inset while the
    // keyboard is open, where padding collapses to zero and the footer would
    // jump down onto the system bar as the reader's search field opens.
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return LayoutBuilder(
      builder: (context, constraints) {
        final band = (constraints.maxHeight * _bandFraction).clamp(
          _minBand,
          _maxBand,
        );
        final inset = (constraints.maxWidth * _insetFraction).clamp(
          _minInset,
          _maxInset,
        );
        final style = theme.textTheme.bodySmall?.copyWith(
          fontSize: (band * _fontFraction).clamp(_minFontSize, _maxFontSize),
          fontWeight: FontWeight.w500,
          // The band is a fixed height and holds one line, so the type scale's
          // own leading would only push the label off centre inside it.
          height: 1.1,
          // The scheme's muted ink rather than a translucent onSurface: it
          // holds 4.5:1 against the page at this size, an alpha does not.
          color: theme.colorScheme.onSurfaceVariant,
        );

        return Stack(
          // The rules are the only positioned-by-fill layer; the metadata
          // column is sized by the stack itself, exactly as it was before.
          fit: StackFit.expand,
          children: [
            Column(
              children: [
                _Band(
                  height: band,
                  padding: EdgeInsets.symmetric(horizontal: inset),
                  // Physical left/right, fixed by an explicit direction: the
                  // Surah name stays at the left edge and the Juz' at the
                  // right however the surrounding app is laid out.
                  child: Row(
                    textDirection: TextDirection.ltr,
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            surahName,
                            // The name is Arabic; only its box is left-aligned.
                            textDirection: TextDirection.rtl,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: style,
                          ),
                        ),
                      ),
                      const SizedBox(width: _labelGap),
                      Text("Juz' $juzNumber", style: style),
                    ],
                  ),
                ),
                Expanded(child: child),
                _Band(
                  height: band + bottomInset,
                  padding: EdgeInsets.fromLTRB(inset, 0, inset, bottomInset),
                  child: Align(
                    alignment: pageNumber.isOdd
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Text('$pageNumber', style: style),
                  ),
                ),
              ],
            ),
            // Last, so the rules are printed over the scan: the page image is
            // opaque paper the full width of the frame, and a rule drawn under
            // it would never be seen.
            MushafBindingRules(
              pageNumber: pageNumber,
              labelInset: inset,
              bottomInset: bottomInset,
            ),
          ],
        );
      },
    );
  }
}

/// One metadata margin: a strip of fixed height, so the page below it is the
/// same size on every page and the metadata never shifts between pages.
class _Band extends StatelessWidget {
  final double height;
  final EdgeInsets padding;
  final Widget child;

  const _Band({
    required this.height,
    required this.padding,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Padding(padding: padding, child: child),
    );
  }
}
