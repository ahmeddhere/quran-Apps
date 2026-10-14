// The settings screen's Download Options section — Streaming and Download
// amount — reachable from the index menu, over the real SettingsScreen and a
// mock-preferences-backed AppSettings.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/app/app.dart';
import 'package:quran_app/app/dependencies.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/hijri_calendar/data/calendar_note_repository_impl.dart';
import 'package:quran_app/features/quran/data/mushaf_page_store.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:quran_app/features/reading_progress/data/reading_progress_repository_impl.dart';
import 'package:quran_app/features/settings/data/app_settings.dart';
import 'package:quran_app/features/settings/data/reading_preferences_repository_impl.dart';
import 'package:quran_app/features/settings/data/settings_repository_impl.dart';
import 'package:quran_app/features/settings/domain/mushaf_page_type.dart';
import 'package:quran_app/features/settings/domain/preference_keys.dart';
import 'package:quran_app/features/settings/domain/scrolling_mode.dart';
import 'package:quran_app/features/settings/presentation/settings_labels.dart';
import 'package:quran_app/features/tasbih/data/tasbih_repository_impl.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/build_test_playback_state_repository.dart';
import 'support/fake_audio_download_repository.dart';
import 'support/fake_audio_downloader.dart';
import 'support/fake_bookmark_repository.dart';
import 'support/fake_free_space_provider.dart';
import 'support/fake_tag_repository.dart';
import 'support/fake_word_note_repository.dart';

/// The English strings — what every widget here shows, pumped without an
/// explicit locale.
final AppLocalizations english = lookupAppLocalizations(const Locale('en'));

/// Scrolls the settings [ListView] until the row titled [title] is fully in
/// view — it only builds children near the viewport, so a row far down the
/// list is neither found nor tappable until scrolled to.
Future<void> revealRow(WidgetTester tester, String title) async {
  final finder = find.text(title);
  await tester.scrollUntilVisible(
    finder,
    300,
    scrollable: find.byType(Scrollable),
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranMetadataRepositoryImpl metadataRepository;
  late SharedPreferences prefs;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = await databaseFactory.openDatabase(
      File('assets/quran_app.db').absolute.path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    metadataRepository = QuranMetadataRepositoryImpl(
      QuranDatabaseDataSource(db),
    );
    await metadataRepository.load();
  });

  tearDownAll(() async => db.close());

  Future<void> pumpApp(
    WidgetTester tester, {
    Map<String, Object> storedPrefs = const {},
  }) async {
    // The reader's top bar and bottom nav — Settings among them — are
    // landscape-only absent; the default 800×600 test surface reads as
    // landscape, which would take them out of the tree entirely.
    tester.view.physicalSize = const Size(600, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // A language is always chosen on first launch (see onboarding_flow_test).
    SharedPreferences.setMockInitialValues({
      SettingsRepositoryImpl.appLanguageKey: 'en',
      ...storedPrefs,
    });
    prefs = await SharedPreferences.getInstance();
    final playback = buildTestAudioPlaybackService(metadataRepository);

    final dependencies = await AppDependencies.resolve(
      prefs: prefs,
      quranMetadata: metadataRepository,
      pages: MushafPageStore.unavailable(),
      bookmarks: FakeBookmarkRepository(),
      tags: FakeTagRepository(),
      wordNotes: FakeWordNoteRepository(),
      readingProgress: ReadingProgressRepositoryImpl(prefs),
      settings: SettingsRepositoryImpl(prefs),
      tasbih: TasbihRepositoryImpl(prefs),
      calendarNotes: CalendarNoteRepositoryImpl(prefs),
      appSettings: AppSettings(prefs),
      readingPreferences: ReadingPreferencesRepositoryImpl(prefs),
      playback: playback,
      playbackState: PlaybackStateRepository(playback),
      audioDownloader: FakeAudioDownloader(),
      freeSpaceProvider: FakeFreeSpaceProvider(1 << 40),
      audioDownloadRepository: FakeAudioDownloadRepository(),
      audioRoot: Directory.systemTemp,
    );

    await tester.pumpWidget(QuranApp(dependencies: dependencies));
    await tester.pumpAndSettle();
  }

  Future<void> openSettings(WidgetTester tester) async {
    // Settings lives behind the top bar's "More options" (⋮) menu, along
    // with Go To Page and AI Search — see `_OverflowMenuButton`.
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows Streaming and Download amount with their defaults', (
    tester,
  ) async {
    await pumpApp(tester);
    await openSettings(tester);

    expect(find.text('Streaming'), findsOneWidget);
    final streamingSwitch = tester.widget<SwitchListTile>(
      find.widgetWithText(SwitchListTile, 'Streaming'),
    );
    expect(streamingSwitch.value, isFalse);

    expect(find.text('Download amount'), findsOneWidget);
    expect(find.text('Page'), findsOneWidget);
  });

  testWidgets('toggling Streaming persists immediately', (tester) async {
    await pumpApp(tester);
    await openSettings(tester);

    await tester.tap(find.widgetWithText(SwitchListTile, 'Streaming'));
    await tester.pumpAndSettle();

    final streamingSwitch = tester.widget<SwitchListTile>(
      find.widgetWithText(SwitchListTile, 'Streaming'),
    );
    expect(streamingSwitch.value, isTrue);
    expect(prefs.getBool(PreferenceKeys.streamingEnabled), isTrue);
  });

  testWidgets('picking a download amount persists it and updates the row', (
    tester,
  ) async {
    await pumpApp(tester);
    await openSettings(tester);

    await tester.tap(find.text('Download amount'));
    await tester.pumpAndSettle();

    expect(find.text('Download amount'), findsWidgets);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text("Juz'"),
      ),
    );
    await tester.pumpAndSettle();

    // Not `findsOneWidget` on a bare "Juz'" text: the Khatma (Scrolling) row
    // defaults to "Juz'" too, so once Download amount also reads "Juz'" the
    // label is on screen twice for two unrelated reasons. Scope to the
    // Download amount row specifically.
    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Download amount'),
        matching: find.text("Juz'"),
      ),
      findsOneWidget,
    );
    expect(prefs.getString(PreferenceKeys.downloadAmount), 'juz');
  });

  testWidgets(
    'the download-amount dialog can be cancelled without changing anything',
    (tester) async {
      await pumpApp(tester);
      await openSettings(tester);

      await tester.tap(find.text('Download amount'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CANCEL'));
      await tester.pumpAndSettle();

      expect(find.text('Page'), findsOneWidget);
      expect(prefs.getString(PreferenceKeys.downloadAmount), isNull);
    },
  );

  // ---- Subac Options ----------------------------------------------------

  testWidgets('there is no reciter picker in Settings', (tester) async {
    await pumpApp(tester);
    await openSettings(tester);

    expect(find.text('Recitation'), findsNothing);
    expect(find.text('Choose the Qari for audio playback'), findsNothing);
  });

  testWidgets('the Subac Options section shows its defaults on a fresh '
      'install', (tester) async {
    await pumpApp(tester);
    await openSettings(tester);
    await revealRow(tester, 'Subac AI Options');

    expect(find.text('Subac AI Options'), findsOneWidget);

    await revealRow(tester, 'Range');
    final rangeRow = find.widgetWithText(ListTile, 'Range');
    expect(rangeRow, findsOneWidget);
    expect(
      find.descendant(of: rangeRow, matching: find.text('Page')),
      findsOneWidget,
    );

    await revealRow(tester, 'First reciter');
    final firstReaderRow = find.widgetWithText(ListTile, 'First reciter');
    expect(firstReaderRow, findsOneWidget);
    expect(
      find.descendant(of: firstReaderRow, matching: find.text('Reciter')),
      findsOneWidget,
    );
  });

  testWidgets('picking a Subac range persists it and updates the row', (
    tester,
  ) async {
    await pumpApp(tester);
    await openSettings(tester);
    await revealRow(tester, 'Range');

    await tester.tap(find.widgetWithText(ListTile, 'Range'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Juz'));
    await tester.pumpAndSettle();

    expect(prefs.getString(PreferenceKeys.subacRangeMode), 'juz');
    final rangeRow = find.widgetWithText(ListTile, 'Range');
    expect(
      find.descendant(of: rangeRow, matching: find.text('Juz')),
      findsOneWidget,
    );
  });

  testWidgets('the Start from row defaults to Current page', (tester) async {
    await pumpApp(tester);
    await openSettings(tester);
    await revealRow(tester, 'Start from');

    final row = find.widgetWithText(ListTile, 'Start from');
    expect(row, findsOneWidget);
    expect(
      find.descendant(of: row, matching: find.text('Current page')),
      findsOneWidget,
    );
  });

  testWidgets('picking a Start from option persists it and updates the row', (
    tester,
  ) async {
    await pumpApp(tester);
    await openSettings(tester);
    await revealRow(tester, 'Start from');

    await tester.tap(find.widgetWithText(ListTile, 'Start from'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Selected range'));
    await tester.pumpAndSettle();

    expect(prefs.getString(PreferenceKeys.subacStartFrom), 'selectedRange');
    final row = find.widgetWithText(ListTile, 'Start from');
    expect(
      find.descendant(of: row, matching: find.text('Selected range')),
      findsOneWidget,
    );
  });

  testWidgets('the Subac range picker offers no Ayah option', (tester) async {
    await pumpApp(tester);
    await openSettings(tester);
    await revealRow(tester, 'Range');

    await tester.tap(find.widgetWithText(ListTile, 'Range'));
    await tester.pumpAndSettle();

    final dialog = find.byType(AlertDialog);
    expect(dialog, findsOneWidget);
    expect(
      find.descendant(of: dialog, matching: find.text('Ayah')),
      findsNothing,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('Surah')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('Page')),
      findsOneWidget,
    );
  });

  testWidgets('the review-after-your-turn row defaults to Skip', (
    tester,
  ) async {
    await pumpApp(tester);
    await openSettings(tester);
    await revealRow(tester, 'Review after your turn');

    final row = find.widgetWithText(ListTile, 'Review after your turn');
    expect(row, findsOneWidget);
    expect(
      find.descendant(of: row, matching: find.text('Skip')),
      findsOneWidget,
    );
  });

  testWidgets('picking a 5s review persists it and updates the row', (
    tester,
  ) async {
    await pumpApp(tester);
    await openSettings(tester);
    await revealRow(tester, 'Review after your turn');

    await tester.tap(find.widgetWithText(ListTile, 'Review after your turn'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Review for 5 seconds'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      prefs.getString(PreferenceKeys.subacReviewMode),
      'reviewFiveSeconds',
    );
    final row = find.widgetWithText(ListTile, 'Review after your turn');
    expect(
      find.descendant(of: row, matching: find.text('Review 5s')),
      findsOneWidget,
    );
  });

  testWidgets('picking the Subac first reciter persists it', (tester) async {
    await pumpApp(tester);
    await openSettings(tester);
    await revealRow(tester, 'First reciter');

    await tester.tap(find.text('First reciter'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('You')),
    );
    await tester.pumpAndSettle();

    expect(prefs.getBool(PreferenceKeys.subacReciterStarts), isFalse);
    final firstReaderRow = find.widgetWithText(ListTile, 'First reciter');
    expect(
      find.descendant(of: firstReaderRow, matching: find.text('You')),
      findsOneWidget,
    );
  });

  // ---- Reading Preferences -------------------------------------------------

  /// Scrolls the settings list — a fixed-children [ListView], which only
  /// builds elements within its viewport and cache extent — until [finder]
  /// is reachable. Reading Preferences sits below Display and Download
  /// Options, off the default test viewport.
  Future<void> scrollSettingsUntilVisible(
    WidgetTester tester,
    Finder finder,
  ) async {
    await tester.scrollUntilVisible(
      finder,
      300,
      scrollable: find.byType(Scrollable),
    );
    // scrollUntilVisible stops as soon as any part of the target is in the
    // viewport, which can leave a row's centre (where a tap lands) still
    // below the fold — nudge it fully into view before any caller taps it.
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'shows Reading Preferences with the defaults a fresh install gets',
    (tester) async {
      await pumpApp(tester);
      await openSettings(tester);

      // The settings ListView only keeps rows near the viewport built, so
      // scroll to each one before reading it rather than assuming they all
      // stay mounted once the list has been scrolled past them.
      await scrollSettingsUntilVisible(
        tester,
        find.text('Page Type (experimental)'),
      );
      expect(find.text('Page Type (experimental)'), findsOneWidget);
      expect(find.text('Standard'), findsOneWidget);

      for (final (label, expected) in [
        ('Show page info', true),
        ('Display marker popups', true),
        ('Highlight bookmarks', true),
        ('Volume key navigation', false),
      ]) {
        final finder = find.widgetWithText(SwitchListTile, label);
        await scrollSettingsUntilVisible(tester, finder);
        final tile = tester.widget<SwitchListTile>(finder);
        expect(tile.value, expected, reason: label);
      }
    },
  );

  testWidgets('toggling Show page info persists immediately', (tester) async {
    await pumpApp(tester);
    await openSettings(tester);
    final finder = find.widgetWithText(SwitchListTile, 'Show page info');
    await scrollSettingsUntilVisible(tester, finder);

    await tester.tap(finder);
    await tester.pumpAndSettle();

    final tile = tester.widget<SwitchListTile>(finder);
    expect(tile.value, isFalse);
    expect(prefs.getBool(PreferenceKeys.showPageInfo), isFalse);
  });

  testWidgets('toggling Display marker popups persists immediately', (
    tester,
  ) async {
    await pumpApp(tester);
    await openSettings(tester);
    final finder = find.widgetWithText(SwitchListTile, 'Display marker popups');
    await scrollSettingsUntilVisible(tester, finder);

    await tester.tap(finder);
    await tester.pumpAndSettle();

    expect(prefs.getBool(PreferenceKeys.displayMarkerPopups), isFalse);
  });

  testWidgets('toggling Highlight bookmarks persists immediately', (
    tester,
  ) async {
    await pumpApp(tester);
    await openSettings(tester);
    final finder = find.widgetWithText(SwitchListTile, 'Highlight bookmarks');
    await scrollSettingsUntilVisible(tester, finder);

    await tester.tap(finder);
    await tester.pumpAndSettle();

    expect(prefs.getBool(PreferenceKeys.highlightBookmarks), isFalse);
  });

  testWidgets('toggling Volume key navigation persists immediately', (
    tester,
  ) async {
    await pumpApp(tester);
    await openSettings(tester);
    final finder = find.widgetWithText(SwitchListTile, 'Volume key navigation');
    await scrollSettingsUntilVisible(tester, finder);

    await tester.tap(finder);
    await tester.pumpAndSettle();

    expect(prefs.getBool(PreferenceKeys.volumeKeyNavigation), isTrue);
  });

  testWidgets(
    'the Page Type picker offers only Standard, already selected — the placeholder this experimental setting is today',
    (tester) async {
      await pumpApp(tester);
      await openSettings(tester);
      final pageTypeRow = find.text('Page Type (experimental)');
      await scrollSettingsUntilVisible(tester, pageTypeRow);

      await tester.tap(pageTypeRow);
      await tester.pumpAndSettle();

      final dialogOption = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(RadioListTile<MushafPageType>),
      );
      expect(dialogOption, findsOneWidget);
      expect(
        tester.widget<RadioListTile<MushafPageType>>(dialogOption).value,
        MushafPageType.standard,
      );

      // Choosing the only option is a no-op — there is nothing else to
      // persist a change to yet — so the dialog simply closes and the row
      // still reads "Standard".
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Standard'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(pageTypeRow, findsOneWidget);
      expect(find.text('Standard'), findsOneWidget);
    },
  );

  testWidgets(
    "the Khatma (Scrolling) row is one row, reading Juz' on a fresh install",
    (tester) async {
      await pumpApp(tester);
      await openSettings(tester);
      await scrollSettingsUntilVisible(tester, find.text('Khatma (Scrolling)'));

      expect(find.text('Khatma (Scrolling)'), findsOneWidget);
      // Juz' is the default Khatma unit.
      expect(find.text(ScrollingMode.juz.label(english)), findsOneWidget);
      expect(prefs.getString(PreferenceKeys.scrollingMode), isNull);
      // The options live behind the row, not spread down the settings list.
      expect(find.byType(RadioListTile<ScrollingMode>), findsNothing);
    },
  );

  testWidgets(
    'the Khatma (Scrolling) picker offers every Khatma unit of the Mushaf',
    (tester) async {
      await pumpApp(tester);
      await openSettings(tester);
      await scrollSettingsUntilVisible(tester, find.text('Khatma (Scrolling)'));
      await tester.tap(find.text('Khatma (Scrolling)'));
      await tester.pumpAndSettle();

      expect(
        find.byType(RadioListTile<ScrollingMode>),
        findsNWidgets(ScrollingMode.values.length),
      );
      for (final mode in ScrollingMode.values) {
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(mode.label(english)),
          ),
          findsOneWidget,
          reason: mode.name,
        );
      }
    },
  );

  testWidgets('picking a Khatma mode persists it and updates the row', (
    tester,
  ) async {
    await pumpApp(tester);
    await openSettings(tester);
    await scrollSettingsUntilVisible(tester, find.text('Khatma (Scrolling)'));
    await tester.tap(find.text('Khatma (Scrolling)'));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(ScrollingMode.xisbi.label(english)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(
      prefs.getString(PreferenceKeys.scrollingMode),
      ScrollingMode.xisbi.name,
    );
    expect(find.text(ScrollingMode.xisbi.label(english)), findsOneWidget);
  });

  testWidgets('the Khatma (Scrolling) picker can be cancelled unchanged', (
    tester,
  ) async {
    await pumpApp(tester);
    await openSettings(tester);
    await scrollSettingsUntilVisible(tester, find.text('Khatma (Scrolling)'));
    await tester.tap(find.text('Khatma (Scrolling)'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('CANCEL'));
    await tester.pumpAndSettle();

    expect(prefs.getString(PreferenceKeys.scrollingMode), isNull);
    expect(find.text(ScrollingMode.juz.label(english)), findsOneWidget);
  });

  testWidgets('toggling Khatma Notify persists immediately', (tester) async {
    await pumpApp(tester);
    await openSettings(tester);
    final finder = find.widgetWithText(SwitchListTile, 'Notify');
    await scrollSettingsUntilVisible(tester, finder);

    await tester.tap(finder);
    await tester.pumpAndSettle();

    expect(prefs.getBool(PreferenceKeys.khatmaNotify), isTrue);
  });

  group('Language', () {
    TextDirection settingsDirection(WidgetTester tester) =>
        Directionality.of(tester.element(find.byType(ListView).last));

    /// Picks [nativeName] from the Language row, which is itself labelled in
    /// whichever language is on screen now ([current]).
    Future<void> pickLanguage(
      WidgetTester tester,
      String nativeName, {
      AppLocalizations? current,
    }) async {
      await tester.tap(find.text((current ?? english).settingsLanguage));
      await tester.pumpAndSettle();
      await tester.tap(find.text(nativeName));
      await tester.pumpAndSettle();
    }

    testWidgets('shows the language chosen on first launch (English here)', (
      tester,
    ) async {
      await pumpApp(tester);
      await openSettings(tester);

      expect(
        find.widgetWithText(ListTile, english.settingsLanguage),
        findsOneWidget,
      );
      expect(find.text('English'), findsOneWidget);
      expect(prefs.getString(SettingsRepositoryImpl.appLanguageKey), 'en');
      expect(settingsDirection(tester), TextDirection.ltr);
    });

    testWidgets('picking Arabic translates the labels at once, switches the '
        'interface to right-to-left, and persists it', (tester) async {
      await pumpApp(tester);
      await openSettings(tester);

      await pickLanguage(tester, 'العربية');

      final arabic = lookupAppLocalizations(const Locale('ar'));
      expect(find.text(arabic.commonSettings), findsOneWidget);
      expect(find.text(arabic.settingsDarkMode), findsOneWidget);
      expect(find.text(english.commonSettings), findsNothing);
      expect(settingsDirection(tester), TextDirection.rtl);
      expect(prefs.getString(SettingsRepositoryImpl.appLanguageKey), 'ar');
    });

    testWidgets('picking Somali shows Somali, left-to-right, with Material '
        'widgets still working', (tester) async {
      await pumpApp(tester);
      await openSettings(tester);

      await pickLanguage(tester, 'Soomaali');

      final somali = lookupAppLocalizations(const Locale('so'));
      expect(find.text(somali.commonSettings), findsOneWidget);
      expect(settingsDirection(tester), TextDirection.ltr);
      // Flutter ships no Somali Material strings; the back button's tooltip
      // comes from the app's own fallback rather than the tree failing.
      expect(find.byTooltip('Dib u noqo'), findsOneWidget);
      expect(prefs.getString(SettingsRepositoryImpl.appLanguageKey), 'so');
    });

    testWidgets('switching back to English restores it', (tester) async {
      await pumpApp(tester);
      await openSettings(tester);

      await pickLanguage(tester, 'العربية');
      await pickLanguage(
        tester,
        'English',
        current: lookupAppLocalizations(const Locale('ar')),
      );

      expect(find.text(english.commonSettings), findsOneWidget);
      expect(settingsDirection(tester), TextDirection.ltr);
      expect(prefs.getString(SettingsRepositoryImpl.appLanguageKey), 'en');
    });

    testWidgets('a language picked earlier is applied from the first frame '
        'of the next launch', (tester) async {
      await pumpApp(
        tester,
        storedPrefs: {SettingsRepositoryImpl.appLanguageKey: 'so'},
      );

      // The reader's own top bar, before Settings is ever opened.
      final somali = lookupAppLocalizations(const Locale('so'));
      expect(find.byTooltip(somali.topBarMoreOptions), findsOneWidget);
      expect(find.byTooltip(english.topBarMoreOptions), findsNothing);
    });

    // Guards [ReaderBottomNav]'s direction: it always reads in the
    // *interface language's* own direction — mirrored, right-to-left, in
    // Arabic — but this one bar is shared across the Mushaf, Fiqh, Tools,
    // Sessions and Hadith destinations, and has to agree with itself on all
    // five, or switching between them makes the destinations appear to swap
    // sides. (The Hadith screen's own body is right-to-left regardless of
    // interface language — it's Arabic text — which is exactly the ambient
    // direction this bar must NOT inherit there.)
    testWidgets('in Arabic the bottom bar is mirrored, and reads the same '
        'way on the reader and on the Hadith screen', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpApp(
        tester,
        storedPrefs: {SettingsRepositoryImpl.appLanguageKey: 'ar'},
      );
      final arabic = lookupAppLocalizations(const Locale('ar'));
      double x(String label) =>
          tester.getCenter(find.bySemanticsLabel(label).last).dx;

      // Reader: mirrored from English — Hadith on the left, Quran on the
      // right, matching Arabic's right-to-left reading order.
      expect(x(arabic.navHadithSemantic), lessThan(x(arabic.navQuranSemantic)));

      await tester.tap(find.bySemanticsLabel(arabic.navHadithSemantic).last);
      await tester.pumpAndSettle();

      // Hadith screen: the same bar, in the same mirrored order — even
      // though the screen's own body is right-to-left in every language.
      expect(x(arabic.navHadithSemantic), lessThan(x(arabic.navQuranSemantic)));
      semantics.dispose();
    });

    testWidgets('in English the bottom bar reads left-to-right on the '
        'reader and on the Hadith screen', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpApp(tester);
      double x(String label) =>
          tester.getCenter(find.bySemanticsLabel(label).last).dx;

      expect(
        x(english.navQuranSemantic),
        lessThan(x(english.navHadithSemantic)),
      );

      await tester.tap(find.bySemanticsLabel(english.navHadithSemantic).last);
      await tester.pumpAndSettle();

      expect(
        x(english.navQuranSemantic),
        lessThan(x(english.navHadithSemantic)),
      );
      semantics.dispose();
    });
  });
}
