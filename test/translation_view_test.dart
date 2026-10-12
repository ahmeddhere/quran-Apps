// Translation Mode's continuous verse list: rows render Arabic + translation,
// and an offline edition list shows a banner without breaking the view. It is
// not wired to audio. The edition picker is opened from the reader app bar, not
// from inside this view.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:quran_app/features/quran/domain/quran_metadata_repository.dart';
import 'package:quran_app/features/settings/data/settings_repository_impl.dart';
import 'package:quran_app/features/translation/domain/translated_ayah.dart';
import 'package:quran_app/features/translation/presentation/translation_provider.dart';
import 'package:quran_app/features/translation/presentation/translation_view.dart';
import 'package:quran_app/features/translation/presentation/widgets/translated_ayah_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_translation_repository.dart';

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
    // Warm the ayah index with real async available (getSurahAyahs uses it).
    await metadata.getSurahAyahs(1);
  });

  tearDownAll(() => db.close());

  Future<TranslationProvider> pump(
    WidgetTester tester, {
    required FakeTranslationRepository repo,
    int initialSurah = 1,
    int initialAyah = 1,
  }) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final provider = TranslationProvider(
      SettingsRepositoryImpl(prefs),
      repository: repo,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<QuranMetadataRepository>.value(value: metadata),
          ChangeNotifierProvider<TranslationProvider>.value(value: provider),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: TranslationView(
              initialSurah: initialSurah,
              initialAyah: initialAyah,
              onVisibleAyahChanged: (_, _) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    return provider;
  }

  testWidgets('renders Arabic and the translation for a verse', (tester) async {
    final repo = FakeTranslationRepository(
      surahs: {
        1: const [
          TranslatedAyah(
            surah: 1,
            ayah: 1,
            translation: 'In the name of Allah',
          ),
        ],
      },
    );
    await pump(tester, repo: repo);
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('In the name of Allah'), findsOneWidget);
    expect(find.textContaining('بِسْمِ', findRichText: true), findsWidgets);
  });

  testWidgets('the view has no in-body edition header', (tester) async {
    await pump(tester, repo: FakeTranslationRepository());
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('TRANSLATION'), findsNothing);
    expect(find.text('English - Saheeh International'), findsNothing);
  });

  testWidgets('an offline edition list shows the banner, view still renders', (
    tester,
  ) async {
    final repo = FakeTranslationRepository()..offline = true;
    await pump(tester, repo: repo);
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.textContaining('Arabic only'), findsOneWidget);
    expect(find.byType(TranslatedAyahTile), findsWidgets);
  });
}
