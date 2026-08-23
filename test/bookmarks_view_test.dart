// The bookmarks list: what a saved row says, both ways of deleting one,
// clear-all and its confirmation and undo, the empty state, and what the
// reader is told when a write fails.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/bookmarks/domain/bookmark.dart';
import 'package:quran_app/features/bookmarks/domain/page_bookmark_factory.dart';
import 'package:quran_app/features/bookmarks/presentation/bookmark_provider.dart';
import 'package:quran_app/features/bookmarks/presentation/widgets/bookmarks_view.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:quran_app/features/quran/domain/quran_metadata_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_bookmark_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranMetadataRepositoryImpl metadata;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = await databaseFactory.openDatabase(
      File('assets/quran.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    metadata = QuranMetadataRepositoryImpl(QuranDatabaseDataSource(db));
    await metadata.load();
  });

  tearDownAll(() async => db.close());

  late FakeBookmarkRepository repository;
  late List<int> opened;

  /// Builds a bookmark for [page], saved [minutesAgo] minutes ago so the list
  /// has a deterministic order.
  Bookmark bookmarkFor(int page, {int minutesAgo = 0}) =>
      PageBookmarkFactory.create(
        page,
        metadata,
        at: DateTime(2026, 1, 1, 12).subtract(Duration(minutes: minutesAgo)),
      );

  Future<void> pumpList(WidgetTester tester, List<Bookmark> saved) async {
    repository = FakeBookmarkRepository()..rows.addAll(saved);
    opened = [];

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<QuranMetadataRepository>.value(value: metadata),
          ChangeNotifierProvider(
            create: (_) =>
                BookmarkProvider(repository, initialBookmarks: saved),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: BookmarksView(onOpenPage: opened.add)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  // ---- empty state --------------------------------------------------------

  testWidgets('an empty list explains how a bookmark is made', (tester) async {
    await pumpList(tester, const []);

    expect(find.text('No bookmarks yet'), findsOneWidget);
    expect(find.textContaining('Tap the bookmark icon'), findsOneWidget);
    // No header over nothing.
    expect(find.text('Clear all'), findsNothing);
  });

  // ---- rows ---------------------------------------------------------------

  testWidgets('a row names the Surah, the Ayah, the Juz and the page', (
    tester,
  ) async {
    await pumpList(tester, [bookmarkFor(42)]);
    final page = metadata.getPage(42);
    final surah = PageBookmarkFactory.surahFor(page.startSurahId, metadata)!;

    expect(find.text(surah.transliteration), findsOneWidget);
    expect(find.text(surah.arabicName), findsOneWidget);
    expect(find.text('Page 42'), findsOneWidget);
    expect(
      find.textContaining(
        "Ayah ${page.startAyahNumber} · Juz' ${page.juzNumber}",
      ),
      findsOneWidget,
    );
  });

  testWidgets('the Arabic name is laid out right-to-left', (tester) async {
    await pumpList(tester, [bookmarkFor(42)]);
    final surah = PageBookmarkFactory.surahFor(
      metadata.getPage(42).startSurahId,
      metadata,
    )!;

    expect(
      tester.widget<Text>(find.text(surah.arabicName)).textDirection,
      TextDirection.rtl,
    );
  });

  testWidgets('the header counts a lone bookmark in the singular', (
    tester,
  ) async {
    await pumpList(tester, [bookmarkFor(42)]);
    expect(find.text('1 bookmark'), findsOneWidget);
  });

  testWidgets('the header counts what is saved', (tester) async {
    await pumpList(tester, [bookmarkFor(42), bookmarkFor(100, minutesAgo: 5)]);
    expect(find.text('2 bookmarks'), findsOneWidget);
  });

  testWidgets('the newest bookmark leads the list', (tester) async {
    await pumpList(tester, [
      bookmarkFor(10, minutesAgo: 30),
      bookmarkFor(20),
      bookmarkFor(30, minutesAgo: 5),
    ]);

    final pages = tester
        .widgetList<Text>(find.textContaining('Page '))
        .map((text) => text.data)
        .toList();
    expect(pages, ['Page 20', 'Page 30', 'Page 10']);
  });

  testWidgets('tapping a row reports the page it points at', (tester) async {
    await pumpList(tester, [bookmarkFor(42)]);

    await tester.tap(find.text('Page 42'));
    await tester.pumpAndSettle();

    expect(opened, [42]);
  });

  // ---- deleting one -------------------------------------------------------

  testWidgets('the ✕ removes the row', (tester) async {
    await pumpList(tester, [bookmarkFor(42), bookmarkFor(100, minutesAgo: 5)]);

    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();

    expect(find.text('Page 42'), findsNothing);
    expect(repository.rows, hasLength(1));
  });

  testWidgets('swiping a row away removes it', (tester) async {
    await pumpList(tester, [bookmarkFor(42)]);

    await tester.drag(find.text('Page 42'), const Offset(-600, 0));
    await tester.pumpAndSettle();

    expect(repository.rows, isEmpty);
    expect(find.text('No bookmarks yet'), findsOneWidget);
  });

  // ---- clearing all -------------------------------------------------------

  testWidgets('clear all asks first, and cancelling changes nothing', (
    tester,
  ) async {
    await pumpList(tester, [bookmarkFor(42), bookmarkFor(100, minutesAgo: 5)]);

    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();

    expect(find.text('Clear all bookmarks?'), findsOneWidget);
    expect(find.textContaining('2 bookmarks'), findsWidgets);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(repository.rows, hasLength(2));
  });

  testWidgets('confirming clear all empties the list and offers it back', (
    tester,
  ) async {
    await pumpList(tester, [bookmarkFor(42), bookmarkFor(100, minutesAgo: 5)]);

    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();
    // The dialog's own destructive button, not the header's, which carries the
    // same words.
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(TextButton, 'Clear all'),
      ),
    );
    await tester.pumpAndSettle();

    expect(repository.rows, isEmpty);
    expect(find.text('No bookmarks yet'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(repository.rows, hasLength(2));
    expect(find.text('2 bookmarks'), findsOneWidget);
  });

  // ---- failures -----------------------------------------------------------

  testWidgets('a failed delete puts the row back and says what happened', (
    tester,
  ) async {
    await pumpList(tester, [bookmarkFor(42)]);
    repository.failWith = Exception('disk is full');

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    // The list rolled back, so it never claims something was removed that was
    // not — and the reader is told rather than left to notice.
    expect(find.text('Page 42'), findsOneWidget);
    expect(repository.rows, hasLength(1));
    expect(
      find.textContaining("Couldn't remove this bookmark"),
      findsOneWidget,
    );
  });

  // ---- touch targets ------------------------------------------------------

  testWidgets('both controls clear the 48dp minimum', (tester) async {
    await pumpList(tester, [bookmarkFor(42)]);

    expect(
      tester.getRect(find.byType(IconButton)).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getRect(find.byType(TextButton)).height,
      greaterThanOrEqualTo(48),
    );
  });
}
