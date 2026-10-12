import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/audio/presentation/widgets/ayah_range_sheet.dart';
import 'package:quran_app/features/quran/domain/quran_metadata_repository.dart';
import 'package:quran_app/features/quran/domain/surah.dart';
import 'package:quran_app/l10n/app_localizations.dart';

import 'support/fake_quran_metadata_repository.dart';

Surah _s(int n, int c) => Surah(
  number: n,
  arabicName: 'a',
  transliteration: 'S$n',
  meaning: 'm',
  ayahCount: c,
  revelationType: RevelationType.meccan,
  startPage: 1,
);

void main() {
  testWidgets('sheet renders and returns a range', (tester) async {
    final meta = FakeQuranMetadataRepository([_s(1, 7), _s(2, 286)]);
    late Future<dynamic> result;
    await tester.pumpWidget(
      Provider<QuranMetadataRepository>.value(
        value: meta,
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => result = AyahRangeSheet.show(
                context,
                first: const AyahPosition(2, 30),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    tester.view.physicalSize = const Size(1080, 2408);
    tester.view.devicePixelRatio = 2.75;
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Play range'), findsOneWidget);
    await tester.tap(find.text('Play range'));
    await tester.pumpAndSettle();
    final r = await result;
    expect(r.range, (const AyahPosition(2, 30), const AyahPosition(2, 30)));
  });
}
