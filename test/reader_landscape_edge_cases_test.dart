import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/bookmarks/presentation/bookmark_provider.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:quran_app/features/quran/domain/quran_metadata_repository.dart';
import 'package:quran_app/features/quran/presentation/quran_reader_screen.dart';
import 'package:quran_app/features/reading_progress/data/reading_progress_repository_impl.dart';
import 'package:quran_app/features/reading_progress/presentation/reading_progress_provider.dart';
import 'package:quran_app/features/settings/data/settings_repository_impl.dart';
import 'package:quran_app/features/settings/domain/settings_repository.dart';
import 'package:quran_app/features/settings/presentation/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_bookmark_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const Size portrait = Size(400, 800);
  const Size landscape = Size(800, 400);

  late Database db;
  late QuranMetadataRepositoryImpl repository;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = await databaseFactory.openDatabase(
      File('assets/quran.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    repository = QuranMetadataRepositoryImpl(QuranDatabaseDataSource(db));
    await repository.load();
  });

  tearDownAll(() async => db.close());

  Future<void> pumpReader(
    WidgetTester tester, {
    required int initialPage,
    Size size = portrait,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<QuranMetadataRepository>.value(value: repository),
          // The reader asks this for the shape of every page it lays out.
          // Rendering one needs an app support directory to cache into, which
          // `flutter test` has no platform channel behind — so the store here
          // renders nothing and every page reports the Mushaf's natural shape.
          ChangeNotifierProvider<MushafPageStore>.value(
            value: MushafPageStore.unavailable(),
          ),
          ChangeNotifierProvider(
            create: (_) => ReadingProgressProvider(
              ReadingProgressRepositoryImpl(prefs),
              initialPage: Mushaf.firstPage,
            ),
          ),
          ChangeNotifierProvider(
            create: (_) => BookmarkProvider(FakeBookmarkRepository()),
          ),
          ChangeNotifierProvider(
            create: (_) => ThemeProvider(
              SettingsRepositoryImpl(prefs),
              initialMode: AppThemeMode.system,
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          home: QuranReaderScreen(
            key: ValueKey('reader-$initialPage'),
            initialPage: initialPage,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> rotateTo(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    await tester.pump();
    await tester.pump();
  }

  Future<void> tapAutoScrollButton(WidgetTester tester) async {
    final off = find.byIcon(Icons.swipe_vertical_outlined);
    await tester.tap(
      off.evaluate().isEmpty ? find.byIcon(Icons.swipe_vertical) : off,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> doubleTapAt(WidgetTester tester, Offset position) async {
    await tester.tapAt(position);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(position);
    await tester.pump();
  }

  double offset(WidgetTester tester) => tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .pixels;

  testWidgets(
    'landscape: double tap right edge speeds up a session started in landscape',
    (tester) async {
      await pumpReader(tester, initialPage: 10, size: landscape);
      await tapAutoScrollButton(tester);
      await tester.pump(const Duration(seconds: 1));

      final before = offset(tester);
      await tester.pump(const Duration(seconds: 2));
      final baselineDelta = offset(tester) - before;

      await doubleTapAt(tester, const Offset(790, 200));
      expect(
        find.byIcon(Icons.keyboard_double_arrow_right),
        findsOneWidget,
        reason: 'arrow should show after double tap on right edge in landscape',
      );

      final after = offset(tester);
      await tester.pump(const Duration(seconds: 2));
      final fasterDelta = offset(tester) - after;

      expect(
        fasterDelta,
        greaterThan(baselineDelta),
        reason: 'right edge should speed up travel in landscape',
      );
    },
  );

  testWidgets('landscape after rotation: double tap edges still change speed', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    await tapAutoScrollButton(tester);
    await tester.pump(const Duration(seconds: 1));

    await rotateTo(tester, landscape);
    await tester.pump(const Duration(milliseconds: 300));

    final before = offset(tester);
    await tester.pump(const Duration(seconds: 2));
    final baselineDelta = offset(tester) - before;

    await doubleTapAt(tester, const Offset(790, 200));
    expect(
      find.byIcon(Icons.keyboard_double_arrow_right),
      findsOneWidget,
      reason: 'arrow should show after rotating then double tapping',
    );

    final after = offset(tester);
    await tester.pump(const Duration(seconds: 2));
    final fasterDelta = offset(tester) - after;

    expect(
      fasterDelta,
      greaterThan(baselineDelta),
      reason: 'speed should still change after rotation',
    );
  });

  testWidgets('multiple rotations in a row keep double-tap speed working', (
    tester,
  ) async {
    await pumpReader(tester, initialPage: 10);
    await tapAutoScrollButton(tester);

    await rotateTo(tester, landscape);
    await rotateTo(tester, portrait);
    await rotateTo(tester, landscape);
    await rotateTo(tester, portrait);
    await rotateTo(tester, landscape);
    await tester.pump(const Duration(milliseconds: 300));

    final before = offset(tester);
    await tester.pump(const Duration(seconds: 2));
    final baselineDelta = offset(tester) - before;

    await doubleTapAt(tester, const Offset(790, 200));
    expect(find.byIcon(Icons.keyboard_double_arrow_right), findsOneWidget);

    final after = offset(tester);
    await tester.pump(const Duration(seconds: 2));
    final fasterDelta = offset(tester) - after;

    expect(fasterDelta, greaterThan(baselineDelta));
  });

  testWidgets(
    'landscape: edge tap zones still turn pages in the paginated view',
    (tester) async {
      await pumpReader(tester, initialPage: 10, size: landscape);

      int currentPage() {
        for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
          if (find.text('page $page').evaluate().isNotEmpty) return page;
        }
        fail('no page number found');
      }

      expect(currentPage(), 10);
      await tester.tapAt(const Offset(790, 200));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(currentPage(), 11);
    },
  );

  // ---- landscape with a true-edge inset (camera cutout / gesture nav bar) --
  testWidgets(
    'landscape with a left safe-area inset: double tap in the true-edge gap still changes speed',
    (tester) async {
      await pumpReader(tester, initialPage: 10, size: landscape);
      // A cutout/nav bar eating into the left 40 physical px (dpr=1, so also
      // 40 logical px) of an 800-wide landscape window.
      tester.view.padding = const FakeViewPadding(left: 40);
      addTearDown(() => tester.view.resetPadding());
      await tester.pump();
      await tester.pump();

      await tapAutoScrollButton(tester);
      // Speed up twice first (in-box right zone, well clear of the inset) so
      // there is a faster speed on hand to slow back down from — at the
      // default x1 a "slow down" correctly clamps and does nothing, which
      // would look identical to a broken gap catcher.
      await doubleTapAt(tester, const Offset(790, 200));
      await tester.pump(const Duration(milliseconds: 500));
      await doubleTapAt(tester, const Offset(790, 200));
      await tester.pump(const Duration(seconds: 1));

      final before = offset(tester);
      await tester.pump(const Duration(seconds: 2));
      final baselineDelta = offset(tester) - before;

      // Deep inside the true 40px inset strip, left of where the in-box
      // speed zone even starts.
      await doubleTapAt(tester, const Offset(10, 200));
      expect(
        find.byIcon(Icons.keyboard_double_arrow_left),
        findsOneWidget,
        reason:
            'a double tap inside the true-edge inset gap should still flash '
            'the arrow',
      );

      final after = offset(tester);
      await tester.pump(const Duration(seconds: 2));
      final slowerDelta = offset(tester) - after;

      expect(
        slowerDelta,
        lessThan(baselineDelta),
        reason:
            'the true-edge gap catcher should still reach the left speed '
            'zone under a real inset',
      );
    },
  );

  testWidgets(
    'landscape with a right safe-area inset: the paginated edge tap zone still turns the page',
    (tester) async {
      await pumpReader(tester, initialPage: 10, size: landscape);
      tester.view.padding = const FakeViewPadding(right: 40);
      addTearDown(() => tester.view.resetPadding());
      await tester.pump();
      await tester.pump();

      int currentPage() {
        for (var page = Mushaf.firstPage; page <= Mushaf.lastPage; page++) {
          if (find.text('page $page').evaluate().isNotEmpty) return page;
        }
        fail('no page number found');
      }

      expect(currentPage(), 10);
      // Deep inside the true 40px right inset.
      await tester.tapAt(const Offset(790, 200));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(currentPage(), 11);
    },
  );
}
