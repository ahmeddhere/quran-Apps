// The reader's menu (hamburger) glyph has a direction of its own — three
// ragged lines hanging from one edge — so it mirrors in Arabic.

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/quran/presentation/widgets/reader_top_bar.dart';

void main() {
  Future<SvgPicture> pumpMenu(WidgetTester tester, TextDirection dir) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Directionality(
          textDirection: dir,
          child: Scaffold(
            body: ReaderBarButton(
              svgAsset: 'assets/icon/humbarg.svg',
              label: 'Menu',
              onPressed: () {},
              matchTextDirection: true,
            ),
          ),
        ),
      ),
    );
    return tester.widget<SvgPicture>(find.byType(SvgPicture));
  }

  testWidgets('mirrors under a right-to-left interface', (tester) async {
    final svg = await pumpMenu(tester, TextDirection.rtl);
    expect(svg.matchTextDirection, isTrue);
    expect(
      Directionality.of(tester.element(find.byType(SvgPicture))),
      TextDirection.rtl,
    );
  });

  testWidgets('stays as drawn under a left-to-right interface', (tester) async {
    final svg = await pumpMenu(tester, TextDirection.ltr);
    expect(
      Directionality.of(tester.element(find.byType(SvgPicture))),
      TextDirection.ltr,
    );
    // Same flag; it only flips the glyph when the ambient direction is RTL.
    expect(svg.matchTextDirection, isTrue);
  });

  testWidgets('symmetric glyphs do not mirror by default', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: ReaderBarButton(
              svgAsset: 'assets/icon/sun-fill.svg',
              label: 'Theme',
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
    expect(
      tester.widget<SvgPicture>(find.byType(SvgPicture)).matchTextDirection,
      isFalse,
    );
  });
}
