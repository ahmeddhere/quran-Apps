import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/translation/data/quranenc_api.dart';
import 'package:quran_app/features/translation/data/translation_cache_data_source.dart';
import 'package:quran_app/features/translation/data/translation_cache_table.dart';
import 'package:quran_app/features/translation/data/translation_repository_impl.dart';
import 'package:quran_app/features/translation/domain/translation_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Directory tempDir;
  late Database db;
  late SharedPreferences prefs;

  const surahBody =
      '{"result":[{"sura":"1","aya":"1","translation":"In the name of Allah",'
      '"footnotes":""}]}';
  const listBody =
      '{"translations":[{"key":"english_saheeh","direction":"ltr",'
      '"language_iso_code":"en","title":"English - Saheeh"}]}';

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('quran_tx_repo_test');
    db = await AppDatabase.open(
      migrations: [...TranslationCacheTable.migrations],
      path: p.join(tempDir.path, 'user.db'),
    );
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  tearDown(() async {
    if (db.isOpen) await db.close();
    tempDir.deleteSync(recursive: true);
  });

  TranslationRepositoryImpl build(MockClient client) =>
      TranslationRepositoryImpl(
        api: QuranEncApi(client: client),
        cache: TranslationCacheDataSource(db),
        prefs: prefs,
      );

  group('getSurah', () {
    test('fetches, then serves from cache without a second request', () async {
      var calls = 0;
      final repo = build(
        MockClient((_) async {
          calls++;
          return http.Response(surahBody, 200);
        }),
      );

      final first = await repo.getSurah('english_saheeh', 1);
      final second = await repo.getSurah('english_saheeh', 1);

      expect(calls, 1);
      expect(first.first.translation, 'In the name of Allah');
      expect(second.first.translation, 'In the name of Allah');
    });

    test('serves the cache when the network is down', () async {
      await build(
        MockClient((_) async => http.Response(surahBody, 200)),
      ).getSurah('english_saheeh', 1);

      final offline = build(MockClient((_) async => throw Exception('down')));
      final ayahs = await offline.getSurah('english_saheeh', 1);
      expect(ayahs.first.ayah, 1);
    });

    test(
      'throws TranslationUnavailable with nothing cached and no network',
      () async {
        final repo = build(MockClient((_) async => throw Exception('down')));
        await expectLater(
          repo.getSurah('english_saheeh', 1),
          throwsA(isA<TranslationUnavailable>()),
        );
      },
    );
  });

  group('listEditions', () {
    test('caches the list and falls back to it when offline later', () async {
      final online = build(
        MockClient((_) async => http.Response(listBody, 200)),
      );
      final fetched = await online.listEditions();
      expect(fetched, hasLength(1));

      final offline = build(MockClient((_) async => throw Exception('down')));
      final stale = await offline.listEditions();
      expect(stale.first.key, 'english_saheeh');
    });

    test('throws when there is no cache and the fetch fails', () async {
      final repo = build(MockClient((_) async => http.Response('x', 500)));
      await expectLater(
        repo.listEditions(),
        throwsA(isA<TranslationUnavailable>()),
      );
    });
  });
}
