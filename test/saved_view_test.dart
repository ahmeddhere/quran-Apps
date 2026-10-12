// The merged saved list: "Last page" (bookmarks) and "Ayah Bookmarks" (every
// tag as a collapsible section of its own ayahs) in one scroll, the empty
// state, clear-all-bookmarks with undo, expanding a tag section, untagging an
// ayah from within one, and deleting a tag outright.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/bookmarks/domain/bookmark.dart';
import 'package:quran_app/features/bookmarks/domain/page_bookmark_factory.dart';
import 'package:quran_app/features/bookmarks/presentation/bookmark_provider.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:quran_app/features/quran/domain/quran_metadata_repository.dart';
import 'package:quran_app/features/tags/domain/tag_repository.dart';
import 'package:quran_app/features/tags/presentation/tag_provider.dart';
import 'package:quran_app/features/tags/presentation/widgets/saved_view.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_bookmark_repository.dart';
import 'support/fake_tag_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranMetadataRepositoryImpl metadata;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = await databaseFactory.openDatabase(
      File('assets/quran_app.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    metadata = QuranMetadataRepositoryImpl(QuranDatabaseDataSource(db));
    await metadata.load();
  });

  tearDownAll(() async => db.close());

  late FakeBookmarkRepository bookmarkRepository;
  late FakeTagRepository tagRepository;
  late List<int> opened;

  setUp(() {
    bookmarkRepository = FakeBookmarkRepository();
    tagRepository = FakeTagRepository();
  });

  Bookmark bookmarkFor(int page, {int minutesAgo = 0}) =>
      PageBookmarkFactory.create(
        page,
        metadata,
        at: DateTime(2026, 1, 1, 12).subtract(Duration(minutes: minutesAgo)),
      );

  Future<void> pumpView(
    WidgetTester tester, {
    List<Bookmark> bookmarks = const [],
  }) async {
    opened = [];
    bookmarkRepository.rows.addAll(bookmarks);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<QuranMetadataRepository>.value(value: metadata),
          Provider<TagRepository>.value(value: tagRepository),
          ChangeNotifierProvider(
            create: (_) => BookmarkProvider(
              bookmarkRepository,
              initialBookmarks: bookmarks,
            ),
          ),
          ChangeNotifierProvider(create: (_) => TagProvider(tagRepository)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: SavedView(onOpenPage: opened.add)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('nothing saved shows one combined empty state', (tester) async {
    await pumpView(tester);

    expect(find.text('Nothing saved yet'), findsOneWidget);
    expect(find.text('Last page'), findsNothing);
    expect(find.text('Ayah Bookmarks'), findsNothing);
  });

  testWidgets('a bookmark appears under "Last page"', (tester) async {
    await pumpView(tester, bookmarks: [bookmarkFor(42)]);

    expect(find.text('Last page'), findsOneWidget);
    expect(find.text('Page 42'), findsOneWidget);
    // A lone bookmark has nothing to bulk-clear.
    expect(find.text('Clear all'), findsNothing);
  });

  testWidgets('tapping a bookmark reports its page', (tester) async {
    await pumpView(tester, bookmarks: [bookmarkFor(42)]);

    await tester.tap(find.text('Page 42'));
    await tester.pumpAndSettle();

    expect(opened, [42]);
  });

  testWidgets(
    'clear all asks first, then empties the list and offers it back',
    (tester) async {
      await pumpView(
        tester,
        bookmarks: [bookmarkFor(42), bookmarkFor(100, minutesAgo: 5)],
      );

      await tester.tap(find.text('Clear all'));
      await tester.pumpAndSettle();
      expect(find.text('Clear all bookmarks?'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(TextButton, 'Clear all'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Last page'), findsNothing);
      expect(bookmarkRepository.rows, isEmpty);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      expect(bookmarkRepository.rows, hasLength(2));
    },
  );

  testWidgets('a tag appears under "Ayah Bookmarks", collapsed by default', (
    tester,
  ) async {
    final tag = await tagRepository.getOrCreateTag('tijabo');
    await tagRepository.tagAyah(
      tagId: tag.id!,
      surahId: 2,
      ayahNumber: 255,
      pageNumber: 42,
    );

    await pumpView(tester);

    expect(find.text('Ayah Bookmarks'), findsOneWidget);
    expect(find.text('tijabo'), findsOneWidget);
    expect(find.text('1 ayah'), findsOneWidget);
    // Collapsed: the ayah underneath is not built yet.
    final surah = metadata.getSurahs().firstWhere((s) => s.number == 2);
    expect(find.text('${surah.transliteration} — Ayah 255'), findsNothing);
  });

  testWidgets('expanding a tag section reveals its ayahs', (tester) async {
    final tag = await tagRepository.getOrCreateTag('tijabo');
    await tagRepository.tagAyah(
      tagId: tag.id!,
      surahId: 2,
      ayahNumber: 255,
      pageNumber: 42,
    );

    await pumpView(tester);
    await tester.tap(find.text('tijabo'));
    await tester.pumpAndSettle();

    final surah = metadata.getSurahs().firstWhere((s) => s.number == 2);
    expect(find.text('${surah.transliteration} — Ayah 255'), findsOneWidget);
    expect(find.text('Page 42 · just now'), findsOneWidget);
  });

  testWidgets('tapping an ayah inside an expanded section reports its page', (
    tester,
  ) async {
    final tag = await tagRepository.getOrCreateTag('tijabo');
    await tagRepository.tagAyah(
      tagId: tag.id!,
      surahId: 2,
      ayahNumber: 255,
      pageNumber: 42,
    );

    await pumpView(tester);
    await tester.tap(find.text('tijabo'));
    await tester.pumpAndSettle();

    final surah = metadata.getSurahs().firstWhere((s) => s.number == 2);
    await tester.tap(find.text('${surah.transliteration} — Ayah 255'));
    await tester.pumpAndSettle();

    expect(opened, [42]);
  });

  testWidgets(
    'removing an ayah from within one tag section only untags that tag',
    (tester) async {
      final a = await tagRepository.getOrCreateTag('tijabo');
      final b = await tagRepository.getOrCreateTag('adhkar');
      await tagRepository.tagAyah(
        tagId: a.id!,
        surahId: 2,
        ayahNumber: 255,
        pageNumber: 42,
      );
      await tagRepository.tagAyah(
        tagId: b.id!,
        surahId: 2,
        ayahNumber: 255,
        pageNumber: 42,
      );

      await pumpView(tester);
      await tester.tap(find.text('tijabo'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(FlutterRemix.close_line));
      await tester.pumpAndSettle();

      // The section stays — deleting a tag is a separate action from
      // untagging its last ayah — but now shows it carries none.
      expect(find.text('tijabo'), findsOneWidget);
      expect(find.text('No ayahs yet'), findsOneWidget);
      // ... but the other tag still carries it.
      expect(
        tagRepository.ayahTagRows.where((l) => l.tagId == b.id),
        hasLength(1),
      );
      expect(tagRepository.ayahTagRows.where((l) => l.tagId == a.id), isEmpty);
    },
  );

  testWidgets('deleting a tag asks first, then removes its whole section', (
    tester,
  ) async {
    final tag = await tagRepository.getOrCreateTag('tijabo');
    await tagRepository.tagAyah(
      tagId: tag.id!,
      surahId: 2,
      ayahNumber: 255,
      pageNumber: 42,
    );

    await pumpView(tester);
    await tester.tap(find.text('tijabo'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete tag'));
    await tester.pumpAndSettle();
    expect(find.text('Delete "tijabo"?'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('tijabo'), findsNothing);
    expect(find.text('Ayah Bookmarks'), findsNothing);
    expect(tagRepository.tagRows, isEmpty);
  });
}
