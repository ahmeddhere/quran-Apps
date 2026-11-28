import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/tasbih/presentation/widgets/tasbih_labels.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:quran_app/l10n/somali_fallback_localizations.dart';

void main() {
  // intl ships no Somali number data; formatting a count in the Somali
  // interface must not throw.
  for (final (locale, expected) in [
    (const Locale('so'), '1,234'),
    (const Locale('en'), '1,234'),
  ]) {
    testWidgets('tasbihFmt formats a count in ${locale.languageCode}', (
      tester,
    ) async {
      late String formatted;
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            ...somaliFallbackDelegates,
          ],
          home: Builder(
            builder: (context) {
              formatted = tasbihFmt(context, 1234);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(formatted, expected);
    });
  }
}
