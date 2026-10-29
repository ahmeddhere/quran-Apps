// [ReciterPickerSheet] — the active reciter on its own card, "Saved" on the
// reciters already on the phone, and search that ignores case and hyphens —
// over fakes for every dependency so no database, network, or audio plugin
// is involved.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/audio/data/audio_download_controller.dart';
import 'package:quran_app/features/audio/data/audio_manager_controller.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/audio/data/reciter_selection_controller.dart';
import 'package:quran_app/features/audio/domain/reciter.dart';
import 'package:quran_app/features/audio/presentation/widgets/reciter_picker_sheet.dart';
import 'package:quran_app/features/quran/domain/surah.dart';
import 'package:quran_app/features/settings/data/app_settings.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/build_test_audio_download_controller.dart';
import 'support/build_test_playback_state_repository.dart';
import 'support/fake_audio_download_repository.dart';
import 'support/fake_audio_downloader.dart';
import 'support/fake_free_space_provider.dart';
import 'support/fake_quran_metadata_repository.dart';
import 'support/fake_reciter_repository.dart';

const _zahrani = Reciter(
  id: 102,
  name: 'Abdulaziz Az-Zahrani',
  baseUrl: 'https://example.test/zahrani/',
  isGapless: true,
);

const _basfar = Reciter(
  id: 5,
  name: 'Abdullah Basfar',
  baseUrl: 'https://example.test/basfar/',
  isGapless: false,
);

void main() {
  final metadata = FakeQuranMetadataRepository([
    Surah(
      number: 1,
      arabicName: 'surah 1',
      transliteration: 'Surah 1',
      meaning: 'Surah 1',
      ayahCount: 7,
      revelationType: RevelationType.meccan,
      startPage: 1,
    ),
  ]);
  late ReciterSelectionController selection;

  Future<void> openSheet(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = AppSettings(await SharedPreferences.getInstance());
    final playback = buildTestAudioPlaybackService(metadata);
    final playbackState = PlaybackStateRepository(playback);
    final downloads = FakeAudioDownloadRepository();
    await downloads.recordDownloaded(
      reciterId: _basfar.id,
      fileName: '001001.mp3',
    );
    const reciters = FakeReciterRepository([testReciter, _zahrani, _basfar]);
    final audioRoot = Directory.systemTemp;
    selection = ReciterSelectionController(
      reciters: reciters,
      downloads: downloads,
      playback: playback,
      appSettings: settings,
      quranMetadata: metadata,
      audioRoot: audioRoot,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(
            value: AudioManagerController(
              reciters: reciters,
              downloads: downloads,
              downloader: FakeAudioDownloader(),
              freeSpaceProvider: FakeFreeSpaceProvider(1 << 40),
              quranMetadata: metadata,
              audioRoot: audioRoot,
            ),
          ),
          Provider.value(value: selection),
          ChangeNotifierProvider.value(value: playbackState),
          ChangeNotifierProvider<AudioDownloadController>.value(
            value: buildTestAudioDownloadController(
              quranMetadata: metadata,
              playback: playback,
              playbackState: playbackState,
              appSettings: settings,
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => ReciterPickerSheet.show(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('the active reciter has its own card; saved ones are tagged', (
    tester,
  ) async {
    await openSheet(tester);

    expect(find.text('Current reciter'), findsOneWidget);
    expect(find.text(testReciter.name), findsOneWidget);
    // Basfar's audio is on the phone, Az-Zahrani's is not. The section says
    // so; a "Saved" tag on top of it would only repeat it.
    expect(
      tester.getTopLeft(find.text('On this phone')).dy,
      lessThan(tester.getTopLeft(find.text(_basfar.name)).dy),
    );
    expect(
      tester.getTopLeft(find.text(_basfar.name)).dy,
      lessThan(tester.getTopLeft(find.text('All reciters')).dy),
    );
    expect(
      tester.getTopLeft(find.text('All reciters')).dy,
      lessThan(tester.getTopLeft(find.text(_zahrani.name)).dy),
    );
    expect(find.text('Saved'), findsNothing);
  });

  testWidgets('a search result on this phone is tagged "Saved"', (
    tester,
  ) async {
    await openSheet(tester);

    await tester.enterText(find.byType(TextField), 'abd');
    await tester.pump();
    expect(find.text(_basfar.name), findsOneWidget);
    expect(find.text(_zahrani.name), findsOneWidget);
    expect(
      find.descendant(
        of: find.ancestor(
          of: find.text(_basfar.name),
          matching: find.byType(InkWell),
        ),
        matching: find.text('Saved'),
      ),
      findsOneWidget,
    );
    expect(find.text('Saved'), findsOneWidget);
  });

  testWidgets('search ignores case and hyphens', (tester) async {
    await openSheet(tester);

    await tester.enterText(find.byType(TextField), 'zahrani');
    await tester.pump();
    expect(find.text(_zahrani.name), findsOneWidget);
    expect(find.text(_basfar.name), findsNothing);
    expect(find.text('Current reciter'), findsNothing);

    await tester.enterText(find.byType(TextField), 'AZ ZAH');
    await tester.pump();
    expect(find.text(_zahrani.name), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'nobody');
    await tester.pump();
    expect(find.text('No results'), findsOneWidget);
  });

  testWidgets('picking a reciter switches to them and closes the sheet', (
    tester,
  ) async {
    await openSheet(tester);

    await tester.tap(find.text(_zahrani.name));
    await tester.pumpAndSettle();

    expect(find.byType(ReciterPickerSheet), findsNothing);
    expect(selection.activeReciter, _zahrani);
  });
}
