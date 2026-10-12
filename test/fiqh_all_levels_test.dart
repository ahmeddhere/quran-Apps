// Every book of every level, tapped on its level's list, opens on one row per
// "كتاب". A "كتاب" with parts opens its own screen listing its باب and فصل
// together (the "كتاب" not repeated as a row); one with nothing under it
// opens straight onto its text. Run against the real bundled text and
// database.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/fiqh/data/fiqh_book_texts.dart';
import 'package:quran_app/features/fiqh/domain/fiqh_book.dart';
import 'package:quran_app/features/fiqh/domain/fiqh_level.dart';
import 'package:quran_app/features/fiqh/presentation/fiqh_book_toc_screen.dart';
import 'package:quran_app/features/fiqh/presentation/fiqh_group_screen.dart';
import 'package:quran_app/features/fiqh/presentation/fiqh_level_screen.dart';
import 'package:quran_app/features/fiqh/presentation/fiqh_section_reader_screen.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:quran_app/l10n/somali_fallback_localizations.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _TempPaths extends PathProviderPlatform {
  final String dir;
  _TempPaths(this.dir);

  @override
  Future<String?> getApplicationDocumentsPath() async => dir;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    PathProviderPlatform.instance = _TempPaths(
      Directory.systemTemp.createTempSync('fiqh_test').path,
    );
  });

  String rowTitle(FiqhEntry e) => e.labelled ? 'فصل: ${e.title}' : e.title;

  for (final level in FiqhLevel.all) {
    for (final title in level.books) {
      if (!FiqhBookTexts.hasText(title)) continue; // still "coming soon"

      testWidgets('level ${level.number}: $title opens on all its parts', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.5;
        addTearDown(tester.view.reset);
        // Real I/O needs a real event loop; the loaded book is cached.
        final book = (await tester.runAsync(() => FiqhBookTexts.load(title)))!;
        final entries = book.entries;
        expect(entries, isNotEmpty);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            locale: const Locale('so'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              ...AppLocalizations.localizationsDelegates,
              ...somaliFallbackDelegates,
            ],
            home: FiqhLevelScreen(level: level, onSwitchDestination: (_) {}),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text(title));
        await tester.pumpAndSettle();

        expect(find.byType(FiqhBookTocScreen), findsOneWidget);
        final groups = FiqhGroup.of(entries);

        Future<void> settleReader() async {
          await tester.pump();
          // Let the page's own database read finish on a real clock.
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 500)),
          );
          await tester.pump(const Duration(seconds: 1));
        }

        final multi = groups
            .where((g) => g.partsStart(entries) < g.end)
            .firstOrNull;
        if (multi != null) {
          final head = entries[multi.start];
          await tester.scrollUntilVisible(
            find.text(rowTitle(head)).first,
            300,
            scrollable: find.byType(Scrollable).last,
          );
          await tester.tap(find.text(rowTitle(head)).first);
          await tester.pumpAndSettle();

          // The "كتاب" screen: titled by it, listing its parts from the first.
          expect(find.byType(FiqhGroupScreen), findsOneWidget);
          final screen = find.byType(FiqhGroupScreen);
          expect(
            find.descendant(of: screen, matching: find.text(rowTitle(head))),
            findsOneWidget, // the app bar only, not a row
          );
          final firstPart = entries[multi.partsStart(entries)];
          expect(
            find.descendant(
              of: screen,
              matching: find.text(rowTitle(firstPart)),
            ),
            findsWidgets,
          );

          await tester.tap(
            find
                .descendant(
                  of: screen,
                  matching: find.text(rowTitle(firstPart)),
                )
                .last,
          );
          await settleReader();
          expect(find.byType(FiqhSectionReaderScreen), findsOneWidget);
          return;
        }

        // No "كتاب" with parts: each row opens its text directly.
        await tester.tap(find.text(rowTitle(entries.first)).last);
        await settleReader();
        expect(find.byType(FiqhSectionReaderScreen), findsOneWidget);
        expect(find.byType(FiqhGroupScreen), findsNothing);
      });
    }
  }
}
