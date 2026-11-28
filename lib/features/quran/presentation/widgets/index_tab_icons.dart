import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/app_palette.dart';

/// The Index sheet's three tab glyphs, in one family: a rounded body with a
/// single gold detail.
///
/// * idle: a thin outline in the chrome's muted ink;
/// * selected: a solid body (navy by day, pale ink at night) with the gold
///   detail, and any inner lines cut out in the bar's own [cutout] colour.
///
/// Built as SVG strings rather than assets so all colours are set at draw
/// time; a single-colour `srcIn` tint could not keep the gold apart.
enum IndexTabIcon {
  /// Contents card — gold header band over the surah rows.
  surahs,

  /// Tabbed Mushaf — one book, its parts marked by gold tabs on the edge.
  parts,

  /// Ribbon bookmark with a gold top band.
  bookmarks,
}

/// Draws [icon] at [size]: outlined in [ink] when idle, solid when
/// [selected].
class IndexTabGlyph extends StatelessWidget {
  final IndexTabIcon icon;
  final bool selected;

  /// The idle outline colour.
  final Color ink;

  /// What lies behind the glyph — inner lines on a solid glyph are drawn in
  /// it so they read as cut out.
  final Color cutout;
  final double size;

  const IndexTabGlyph({
    super.key,
    required this.icon,
    required this.selected,
    required this.ink,
    required this.cutout,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final body = selected
        ? (theme.brightness == Brightness.dark
              ? theme.colorScheme.onSurface
              : AppPalette.navy)
        : ink;
    final shapes = selected
        ? _solid(icon, _Paint(body), _Paint(AppPalette.gold), _Paint(cutout))
        : _outline(icon, _Paint(body));
    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
      '$shapes</svg>',
      width: size,
      height: size,
    );
  }
}

/// One colour as SVG attributes.
class _Paint {
  final String hex;
  final String opacity;

  _Paint(Color c)
    : hex = '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
      opacity = c.a.toStringAsFixed(3);

  String get fill => 'fill="$hex" fill-opacity="$opacity"';

  String stroke(double width) =>
      'fill="none" stroke="$hex" stroke-opacity="$opacity" '
      'stroke-width="$width" stroke-linecap="round" stroke-linejoin="round"';
}

const _card =
    'M6 2.5H18A2 2 0 0 1 20 4.5V19.5A2 2 0 0 1 18 21.5H6A2 2 0 0 1 4 19.5V4.5A2 2 0 0 1 6 2.5Z';
const _cardBand = 'M6 2.5H18A2 2 0 0 1 20 4.5V7.5H4V4.5A2 2 0 0 1 6 2.5Z';
const _cardRows = 'M7.5 11.5H16.5M7.5 15H16.5M7.5 18.5H13';

const _book =
    'M5.5 2.5H15.5A1.5 1.5 0 0 1 17 4V20A1.5 1.5 0 0 1 15.5 21.5H5.5A1.5 1.5 0 0 1 4 20V4A1.5 1.5 0 0 1 5.5 2.5Z';

const _ribbon =
    'M6.5 2.5H17.5A1.5 1.5 0 0 1 19 4V21.2L12 16.8L5 21.2V4A1.5 1.5 0 0 1 6.5 2.5Z';
const _ribbonBand = 'M6.5 2.5H17.5A1.5 1.5 0 0 1 19 4V7H5V4A1.5 1.5 0 0 1 6.5 2.5Z';

String _solid(IndexTabIcon icon, _Paint body, _Paint gold, _Paint cut) =>
    switch (icon) {
      IndexTabIcon.surahs =>
        '<path ${body.fill} d="$_card"/>'
            '<path ${gold.fill} d="$_cardBand"/>'
            '<path ${cut.stroke(1.7)} d="$_cardRows"/>',
      IndexTabIcon.parts =>
        '<rect x="16" y="4" width="4.5" height="4" rx="1.2" ${gold.fill}/>'
            '<rect x="16" y="10" width="4.5" height="4" rx="1.2" ${gold.fill}/>'
            '<rect x="16" y="16" width="4.5" height="4" rx="1.2" ${gold.fill}/>'
            '<path ${body.fill} d="$_book"/>'
            '<path ${cut.stroke(1.4)} d="M7 2.5V21.5"/>',
      IndexTabIcon.bookmarks =>
        '<path ${body.fill} d="$_ribbon"/>'
            '<path ${gold.fill} d="$_ribbonBand"/>',
    };

String _outline(IndexTabIcon icon, _Paint ink) => switch (icon) {
  IndexTabIcon.surahs =>
    '<path ${ink.stroke(1.7)} d="$_card"/>'
        '<path ${ink.stroke(1.5)} d="M4 7.5H20$_cardRows"/>',
  IndexTabIcon.parts =>
    '<path ${ink.stroke(1.6)} d="M17 5H19A1 1 0 0 1 20 6V7A1 1 0 0 1 19 8H17'
        'M17 11H19A1 1 0 0 1 20 12V13A1 1 0 0 1 19 14H17'
        'M17 17H19A1 1 0 0 1 20 18V19A1 1 0 0 1 19 20H17"/>'
        '<path ${ink.stroke(1.7)} d="$_book"/>'
        '<path ${ink.stroke(1.4)} d="M7.5 3V21"/>',
  IndexTabIcon.bookmarks =>
    '<path ${ink.stroke(1.7)} d="$_ribbon"/>'
        '<path ${ink.stroke(1.5)} d="M5 7H19"/>',
};
