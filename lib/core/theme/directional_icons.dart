import 'package:flutter/widgets.dart';

/// FlutterRemix's back and forward arrows with `matchTextDirection` set, so an
/// [Icon] mirrors them in a right-to-left (Arabic) layout the way Material's
/// own `Icons.arrow_back` is mirrored. The icon font's own constants don't
/// carry the flag.
///
/// Only for arrows that mean back/forward in the reading order of the
/// interface — never for a physical direction (the Qibla's "turn left") or
/// the Mushaf's own page order, which is right-to-left in every language.
///
/// Const, with the font's own code points, so release builds can still
/// tree-shake the icon font.
abstract final class DirectionalIcons {
  static const String _fontFamily = 'FlutterRemix';
  static const String _fontPackage = 'flutter_remix';

  /// `FlutterRemix.arrow_left_line`, mirrored in RTL.
  static const IconData back = IconData(
    0xea60,
    fontFamily: _fontFamily,
    fontPackage: _fontPackage,
    matchTextDirection: true,
  );

  /// `FlutterRemix.arrow_left_s_line`, mirrored in RTL.
  static const IconData backChevron = IconData(
    0xea64,
    fontFamily: _fontFamily,
    fontPackage: _fontPackage,
    matchTextDirection: true,
  );

  /// `FlutterRemix.arrow_right_s_line`, mirrored in RTL.
  static const IconData forwardChevron = IconData(
    0xea6e,
    fontFamily: _fontFamily,
    fontPackage: _fontPackage,
    matchTextDirection: true,
  );
}
