// Hadith reading sessions: kept in the same `reading_sessions` table and
// ReadingSessionProvider as the Mushaf's, and working the same way — create,
// switch, rename, delete, one active session following the reader — with the
// Hadith reader keeping its own active session apart from the Mushaf's.
//
// Covers the store (a hadith position survives real SQLite, activation is
// scoped per kind, and the v13 migration leaves existing Mushaf rows alone),
// the provider, restoring a book from the active session, and the Sessions
// screen the Hadith reader's bottom bar opens.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/domain/hadith_reading_position.dart';
import 'package:quran_app/features/hadith/presentation/hadith_page.dart';
import 'package:quran_app/features/hadith/presentation/hadith_provider.dart';
import 'package:quran_app/features/hadith/presentation/hadith_screen.dart';
import 'package:quran_app/features/hadith/presentation/hadith_sessions_screen.dart';
import 'package:quran_app/features/quran/domain/quran_metadata_repository.dart';
import 'package:quran_app/features/sessions/data/reading_session_database_data_source.dart';
import 'package:quran_app/features/sessions/data/reading_session_repository_impl.dart';
import 'package:quran_app/features/sessions/data/reading_session_table.dart';
import 'package:quran_app/features/sessions/domain/reading_session.dart';
import 'package:quran_app/features/sessions/presentation/reading_session_provider.dart';
import 'package:quran_app/features/sessions/presentation/reading_sessions_screen.dart';
import 'package:quran_app/features/settings/domain/scrolling_mode.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_hadith_repository.dart';
import 'support/fake_quran_metadata_repository.dart';
import 'support/fake_reading_session_repository.dart';

/// The English strings — what every widget here shows, pumped without an
/// explicit locale.
final AppLocalizations english = lookupAppLocalizations(const Locale('en'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const bukhari = HadithBook(
    id: 1,
    slug: 'bukhari',
    nameAr: 'صحيح البخاري',
    nameEn: 'Sahih al-Bukhari',
    sortOrder: 1,
  );
  const muslim = HadithBook(
    id: 2,
    slug: 'muslim',
    nameAr: 'صحيح مسلم',
    nameEn: 'Sahih Muslim',
    sortOrder: 2,
  );
  const revelation = HadithChapter(
    id: 10,
    bookId: 1,
    chapterNumber: 1,
    titleAr: 'بدء الوحى',
    titleEn: 'Revelation',
  );
  const faith = HadithChapter(
    id: 20,
    bookId: 2,
    chapterNumber: 1,
    titleAr: 'الإيمان',
    titleEn: 'Faith',
  );
  const bukhari1 = Hadith(
    id: 100,
    bookId: 1,
    chapterId: 10,
    hadithNumber: 1,
    reference: 'Sahih al-Bukhari 1',
    inBookReference: 'Book 1, Hadith 1',
    narrator: 'Umar bin Al-Khattab',
    arabicText: 'إنما الأعمال بالنيات',
    translationText: 'Actions are judged by intentions.',
    grade: null,
  );
  const bukhari2 = Hadith(
    id: 101,
    bookId: 1,
    chapterId: 10,
    hadithNumber: 2,
    reference: 'Sahih al-Bukhari 2',
    inBookReference: 'Book 1, Hadith 2',
    narrator: 'Aisha',
    arabicText: 'الرؤيا الصالحة',
    translationText: 'True dreams.',
    grade: null,
  );
  const muslim1 = Hadith(
    id: 200,
    bookId: 2,
    chapterId: 20,
    hadithNumber: 8,
    reference: 'Sahih Muslim 8',
    inBookReference: 'Book 1, Hadith 1',
    narrator: 'Umar bin Al-Khattab',
    arabicText: 'بينما نحن عند رسول الله',
    translationText: 'While we were with the Messenger of Allah.',
    grade: null,
  );

  const atBukhari2 = HadithReadingPosition(
    bookId: 1,
    chapterId: 10,
    hadithId: 101,
  );

  ReadingSession mushafSession(String id, {bool isActive = false}) {
    final time = DateTime(2026);
    return ReadingSession(
      id: id,
      title: 'Mushaf $id',
      lastSurah: 2,
      lastAyah: 255,
      lastPage: 42,
      readingMode: ScrollingMode.juz,
      createdAt: time,
      lastReadAt: time,
      isActive: isActive,
    );
  }

  ReadingSession hadithSession(
    String id,
    HadithReadingPosition position, {
    bool isActive = false,
  }) {
    final time = DateTime(2026);
    return ReadingSession(
      id: id,
      title: 'Hadith $id',
      lastSurah: 1,
      lastAyah: 1,
      lastPage: 1,
      readingMode: ScrollingMode.juz,
      createdAt: time,
      lastReadAt: time,
      isActive: isActive,
      hadith: position,
    );
  }

  group('storage', () {
    late Directory tempDir;
    late Database db;
    late ReadingSessionRepositoryImpl repository;

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('hadith_session_test');
    });

    tearDown(() async => tempDir.delete(recursive: true));

    Future<void> openDb() async {
      db = await AppDatabase.open(
        migrations: ReadingSessionTable.migrations,
        path: p.join(tempDir.path, 'user.db'),
      );
      repository = ReadingSessionRepositoryImpl(
        ReadingSessionDatabaseDataSource(db),
      );
    }

    test('a hadith session reads back with its position; a Mushaf one '
        'reads back without one', () async {
      await openDb();
      await repository.saveSession(mushafSession('m'));
      await repository.saveSession(hadithSession('h', atBukhari2));

      final stored = await repository.getSessions();
      expect(stored.singleWhere((s) => s.id == 'h').hadith, atBukhari2);
      expect(stored.singleWhere((s) => s.id == 'm').hadith, isNull);
      await db.close();
    });

    test('activating a session only switches the active one of its own '
        'kind', () async {
      await openDb();
      await repository.saveSession(mushafSession('m1', isActive: true));
      await repository.saveSession(mushafSession('m2'));
      await repository.saveSession(
        hadithSession('h1', atBukhari2, isActive: true),
      );
      await repository.saveSession(hadithSession('h2', atBukhari2));

      await repository.activate('h2');
      var active = {
        for (final s in await repository.getSessions())
          if (s.isActive) s.id,
      };
      expect(active, {'m1', 'h2'});

      await repository.activate('m2');
      active = {
        for (final s in await repository.getSessions())
          if (s.isActive) s.id,
      };
      expect(active, {'m2', 'h2'});
      await db.close();
    });

    test(
      'upgrading to v13 keeps existing Mushaf sessions as they were',
      () async {
        final path = p.join(tempDir.path, 'upgrade.db');
        final v7 = await AppDatabase.open(
          migrations: ReadingSessionTable.migrations
              .where((m) => m.version == 7)
              .toList(),
          path: path,
        );
        // Written as a v7 build would — the current data source already knows
        // the v13 columns.
        await v7.insert(ReadingSessionTable.name, {
          ReadingSessionTable.columnId: 'old',
          ReadingSessionTable.columnTitle: 'My Reading',
          ReadingSessionTable.columnLastSurah: 2,
          ReadingSessionTable.columnLastAyah: 255,
          ReadingSessionTable.columnLastPage: 42,
          ReadingSessionTable.columnReadingMode: ScrollingMode.juz.name,
          ReadingSessionTable.columnCreatedAt: 0,
          ReadingSessionTable.columnLastReadAt: 0,
          ReadingSessionTable.columnIsActive: 1,
        });
        await v7.close();

        final v13 = await AppDatabase.open(
          migrations: ReadingSessionTable.migrations,
          path: path,
        );
        final sessions = await ReadingSessionDatabaseDataSource(v13).getAll();

        expect(sessions.single.id, 'old');
        expect(sessions.single.isHadith, isFalse);
        expect(sessions.single.isActive, isTrue);
        expect(sessions.single.lastPage, 42);
        await v13.close();
      },
    );
  });

  group('ReadingSessionProvider', () {
    late FakeReadingSessionRepository repository;

    setUp(() => repository = FakeReadingSessionRepository());

    test('the first hadith read starts an active "My Reading" session, and '
        'later reads move that same one', () async {
      final provider = ReadingSessionProvider(
        repository,
        initialSessions: [mushafSession('m', isActive: true)],
      );

      provider.updateHadithPosition(
        const HadithReadingPosition(bookId: 1, chapterId: 10, hadithId: 100),
      );
      provider.updateHadithPosition(atBukhari2);
      await provider.commitHadithPosition();

      final hadithSessions = provider.sessions.where((s) => s.isHadith);
      expect(hadithSessions, hasLength(1));
      final active = provider.activeHadithSession!;
      expect(active.title, 'My Reading');
      expect(active.hadith, atBukhari2);
      expect(repository.rows[active.id]!.hadith, atBukhari2);
      // The Mushaf's active session is untouched.
      expect(provider.activeSession!.id, 'm');
      provider.dispose();
    });

    test('the position is persisted after the debounce', () async {
      final provider = ReadingSessionProvider(
        repository,
        initialSessions: const [],
      );

      provider.updateHadithPosition(atBukhari2);
      expect(repository.rows, isEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 600));

      expect(repository.rows.values.single.hadith, atBukhari2);
      provider.dispose();
    });

    test('creating a hadith session makes it the active hadith session '
        'only', () async {
      final old = hadithSession('h', atBukhari2, isActive: true);
      final provider = ReadingSessionProvider(
        repository,
        initialSessions: [mushafSession('m', isActive: true), old],
      );

      final created = await provider.createHadith(
        title: 'Study',
        position: const HadithReadingPosition(
          bookId: 2,
          chapterId: 20,
          hadithId: 200,
        ),
      );

      expect(provider.activeHadithSession!.id, created.id);
      expect(created.title, 'Study');
      expect(provider.sessionFor('h')!.isActive, isFalse);
      expect(provider.activeSession!.id, 'm');
      provider.dispose();
    });

    test('switching sessions stays within each reader', () async {
      final sessions = [
        mushafSession('m1', isActive: true),
        mushafSession('m2'),
        hadithSession('h1', atBukhari2, isActive: true),
        hadithSession('h2', atBukhari2),
      ];
      for (final s in sessions) {
        repository.rows[s.id] = s;
      }
      final provider = ReadingSessionProvider(
        repository,
        initialSessions: sessions,
      );

      await provider.activate('h2');
      expect(provider.activeHadithSession!.id, 'h2');
      expect(provider.activeSession!.id, 'm1');

      await provider.activate('m2');
      expect(provider.activeSession!.id, 'm2');
      expect(provider.activeHadithSession!.id, 'h2');
      provider.dispose();
    });

    test('deleting an active session hands off within its own kind', () async {
      final sessions = [
        mushafSession('m1', isActive: true),
        mushafSession('m2'),
        hadithSession('h1', atBukhari2, isActive: true),
        hadithSession('h2', atBukhari2),
      ];
      for (final s in sessions) {
        repository.rows[s.id] = s;
      }
      final provider = ReadingSessionProvider(
        repository,
        initialSessions: sessions,
      );

      await provider.delete('h1');
      expect(provider.activeHadithSession!.id, 'h2');
      expect(provider.activeSession!.id, 'm1');

      await provider.delete('m1');
      expect(provider.activeSession!.id, 'm2');
      expect(provider.activeHadithSession!.id, 'h2');
      provider.dispose();
    });

    test('a pending write after a switch does not re-activate the old '
        'session', () async {
      final sessions = [
        hadithSession('h1', atBukhari2, isActive: true),
        hadithSession('h2', atBukhari2),
      ];
      for (final s in sessions) {
        repository.rows[s.id] = s;
      }
      final provider = ReadingSessionProvider(
        repository,
        initialSessions: sessions,
      );

      provider.updateHadithPosition(
        const HadithReadingPosition(bookId: 1, chapterId: 10, hadithId: 100),
      );
      await provider.activate('h2');
      await provider.commitHadithPosition();

      expect(repository.rows['h1']!.isActive, isFalse);
      expect(repository.rows['h1']!.hadith!.hadithId, 100);
      expect(repository.rows['h2']!.isActive, isTrue);
      provider.dispose();
    });

    test('a failing write does not throw out of the reader', () async {
      repository.failWith = const AppDatabaseException('disk full');
      final provider = ReadingSessionProvider(
        repository,
        initialSessions: const [],
      );

      provider.updateHadithPosition(atBukhari2);
      await provider.commitHadithPosition();

      // Still correct in memory for this launch.
      expect(provider.activeHadithSession!.hadith, atBukhari2);
      provider.dispose();
    });
  });

  group('restoring and opening', () {
    late FakeReadingSessionRepository sessionRepository;
    late ReadingSessionProvider sessions;

    HadithProvider hadithProvider({HadithReadingPosition? initialPosition}) =>
        HadithProvider(
          FakeHadithRepository(
            books: const [bukhari, muslim],
            chapters: const [revelation, faith],
            hadiths: const [bukhari1, bukhari2, muslim1],
          ),
          books: const [bukhari, muslim],
          sessions: sessions,
          initialPosition: initialPosition,
        );

    Widget buildApp(Widget home, {HadithReadingPosition? initialPosition}) {
      return MultiProvider(
        providers: [
          Provider<QuranMetadataRepository>.value(
            value: const FakeQuranMetadataRepository([]),
          ),
          ChangeNotifierProvider.value(value: sessions),
          ChangeNotifierProvider(
            create: (_) => hadithProvider(initialPosition: initialPosition),
          ),
        ],
        child: MaterialApp(home: home),
      );
    }

    /// [extra] alongside the Mushaf's own active session.
    void seed(List<ReadingSession> extra) {
      final all = [mushafSession('m', isActive: true), ...extra];
      for (final s in all) {
        sessionRepository.rows[s.id] = s;
      }
      sessions = ReadingSessionProvider(
        sessionRepository,
        initialSessions: all,
      );
    }

    setUp(() {
      sessionRepository = FakeReadingSessionRepository();
      seed(const []);
    });

    const atMuslim1 = HadithReadingPosition(
      bookId: 2,
      chapterId: 20,
      hadithId: 200,
    );

    test('positionFor prefers the active session when it is in the book', () {
      seed([hadithSession('h', atBukhari2, isActive: true)]);
      final provider = hadithProvider(
        initialPosition: const HadithReadingPosition(
          bookId: 1,
          chapterId: 10,
          hadithId: 100,
        ),
      );

      expect(provider.positionFor(1), atBukhari2);
      expect(provider.positionFor(2), isNull);
    });

    testWidgets('opening a book shows its Fahras even with an active session', (
      tester,
    ) async {
      seed([hadithSession('h', atBukhari2, isActive: true)]);
      await tester.pumpWidget(
        buildApp(
          HadithScreen(onSwitchDestination: (_) {}),
          initialPosition: atMuslim1,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(bukhari.nameAr));
      await tester.pumpAndSettle();

      expect(find.text(english.hadithTableOfContents), findsOneWidget);
      expect(find.byType(HadithPage), findsNothing);
    });

    testWidgets('the Mushaf Sessions screen leaves hadith sessions out', (
      tester,
    ) async {
      seed([hadithSession('h', atBukhari2, isActive: true)]);
      await tester.pumpWidget(
        buildApp(ReadingSessionsScreen(onSwitchDestination: (_) {})),
      );
      await tester.pumpAndSettle();

      expect(find.text('Mushaf m'), findsOneWidget);
      expect(find.text('Hadith h'), findsNothing);
    });

    /// The Hadith section's collections screen, then the app bottom nav's
    /// Sessions slot — which, with Hadith the active section, opens the
    /// Hadith sessions rather than the Mushaf's.
    Future<void> openSessionsFromHadith(WidgetTester tester) async {
      await tester.pumpWidget(
        buildApp(HadithScreen(onSwitchDestination: (_) {})),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byWidgetPredicate(
          (w) =>
              w is SvgPicture &&
              w.bytesLoader is SvgAssetLoader &&
              (w.bytesLoader as SvgAssetLoader).assetName.contains(
                'svg/sessions_',
              ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('the reader bar has no Sessions slot', (tester) async {
      await tester.pumpWidget(
        buildApp(
          HadithPage(
            book: muslim,
            initialHadithId: muslim1.id,
            onSwitchDestination: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byWidgetPredicate(
          (w) =>
              w is SvgPicture &&
              w.bytesLoader is SvgAssetLoader &&
              (w.bytesLoader as SvgAssetLoader).assetName.contains(
                'svg/sessions_',
              ),
        ),
        findsNothing,
      );
    });

    testWidgets('the Hadith section nav opens the Hadith sessions, laid out '
        'like the Mushaf', (tester) async {
      seed([
        hadithSession('now', atMuslim1, isActive: true),
        hadithSession('daily', atBukhari2),
      ]);
      await openSessionsFromHadith(tester);

      expect(find.byType(HadithSessionsScreen), findsOneWidget);
      // The title names the section the sessions belong to.
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Hadith sessions'),
        ),
        findsOneWidget,
      );
      expect(find.byTooltip('New session'), findsOneWidget);
      expect(find.text('Hadith now'), findsOneWidget);
      expect(find.text('Hadith daily'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.textContaining(bukhari2.reference), findsOneWidget);
      // Mushaf sessions stay on the Mushaf's own screen.
      expect(find.text('Mushaf m'), findsNothing);
    });

    testWidgets('tapping a session makes it active and opens its hadith', (
      tester,
    ) async {
      seed([
        hadithSession('now', atMuslim1, isActive: true),
        hadithSession('daily', atBukhari2),
      ]);
      await openSessionsFromHadith(tester);

      await tester.tap(find.text('Hadith daily'));
      await tester.pumpAndSettle();

      expect(find.byType(HadithSessionsScreen), findsNothing);
      expect(find.byType(HadithPage), findsOneWidget);
      expect(find.text(bukhari2.arabicText), findsOneWidget);
      expect(find.text(muslim1.arabicText), findsNothing);
      expect(sessions.activeHadithSession!.id, 'daily');
      expect(sessions.sessionFor('now')!.hadith, atMuslim1);
      // The Mushaf's active session is untouched.
      expect(sessions.activeSession!.id, 'm');
    });

    testWidgets('+ creates a session at the active place', (tester) async {
      seed([hadithSession('daily', atBukhari2, isActive: true)]);
      await openSessionsFromHadith(tester);

      await tester.tap(find.byTooltip('New session'));
      await tester.pumpAndSettle();
      expect(find.text('New Hadith session'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Study');
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();

      expect(find.byType(HadithSessionsScreen), findsNothing);
      final active = sessions.activeHadithSession!;
      expect(active.title, 'Study');
      expect(active.hadith, atBukhari2);
      expect(find.text(bukhari2.arabicText), findsOneWidget);
      expect(sessions.activeSession!.id, 'm');
    });

    testWidgets('a session whose hadith is gone says so', (tester) async {
      seed([
        hadithSession('now', atMuslim1, isActive: true),
        hadithSession(
          'gone',
          const HadithReadingPosition(
            bookId: 1,
            chapterId: 10,
            hadithId: 99999,
          ),
        ),
      ]);
      await openSessionsFromHadith(tester);

      expect(find.textContaining('Hadith unavailable'), findsOneWidget);

      await tester.tap(find.text('Hadith gone'));
      await tester.pumpAndSettle();

      expect(find.text(english.hadithNoLongerAvailable), findsOneWidget);
      // Nothing opened.
      expect(find.byType(HadithPage), findsNothing);
    });

    testWidgets('reading in the Hadith reader moves the active session', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildApp(HadithScreen(onSwitchDestination: (_) {})),
      );
      await tester.pumpAndSettle();

      // No position yet: book → Fahras → chapter (the reader opens on its
      // title page) → swipe to its first hadith → swipe on to the next.
      await tester.tap(find.text(bukhari.nameAr));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining(revelation.titleAr!).last);
      await tester.pumpAndSettle();
      for (var i = 0; i < 2; i++) {
        await tester.drag(
          find.byKey(const Key('hadith-reader-page-view')),
          const Offset(600, 0),
        );
        await tester.pumpAndSettle();
      }
      await tester.pump(const Duration(seconds: 1));

      final active = sessions.activeHadithSession!;
      expect(active.hadith, atBukhari2);
      expect(sessionRepository.rows[active.id]!.hadith, atBukhari2);
    });
  });
}
