import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_app/features/audio/data/audio_catalog.dart';
import 'package:quran_app/features/audio/data/audio_catalog_sync.dart';
import 'package:quran_app/features/audio/data/everyayah_reciters.dart';
import 'package:quran_app/features/audio/data/gapless_reciters.dart';
import 'package:quran_app/features/audio/data/per_ayah_tafsir_reciters.dart';
import 'package:quran_app/features/audio/data/timed_tafsir_reciters.dart';
import 'package:quran_app/features/audio/data/timing_files.dart';
import 'package:quran_app/features/audio/domain/reciter_names.dart';
import 'package:quran_app/features/hadith/data/hadith_audio_config.dart';

/// The catalog published from tool/audio_catalog/audio_catalog.json.
Map<String, Object?> _toolCatalog() =>
    jsonDecode(File('tool/audio_catalog/audio_catalog.json').readAsStringSync())
        as Map<String, Object?>;

Map<String, Object?> _catalog({
  List<Map<String, Object?>> quran = const [],
  List<Map<String, Object?>> tafsir = const [],
  List<Map<String, Object?>> hadith = const [],
}) => {'format': 1, 'quran': quran, 'tafsir': tafsir, 'hadith': hadith};

/// A published catalog: one gapped reciter, id 54, "Test Reciter", new.
const _published =
    '{"format":1,"quran":[{"id":54,"name":"Test Reciter","name_ar":"قارئ",'
    '"kind":"gapped","mp3_url":"https://example.test/test/","new":true}],'
    '"tafsir":[],"hadith":[]}';

void main() {
  tearDown(() => AudioCatalog.current = AudioCatalog.bundled());

  group('the published file', () {
    test('starts with exactly what this build ships with', () {
      final tool = _toolCatalog();
      final bundled = AudioCatalog.bundled().toJson();
      for (final section in ['quran', 'tafsir', 'hadith']) {
        expect(tool[section], bundled[section], reason: section);
      }
    });

    test('numbers every section from 1 with no gaps', () {
      final tool = _toolCatalog();
      for (final section in [
        'quran',
        'tafsir',
        'hadith',
        'hadith_tafsir',
        'adkar',
        'adhan',
        'fiqh_books',
        'fiqh_audio',
      ]) {
        final ids = [for (final e in tool[section]! as List) (e as Map)['id']];
        expect(ids, [for (var i = 1; i <= ids.length; i++) i], reason: section);
      }
    });

    test('reads back as the bundled lists, with nothing left out', () {
      final catalog = AudioCatalog.fromJson(_toolCatalog());
      expect(catalog.skipped, isEmpty);
      expect(catalog.gapped, EveryAyahReciters.bundled);
      expect(catalog.gapless, GaplessReciters.bundled);
      expect(catalog.newQuranIds, GaplessReciters.bundledNewIds);
      expect(
        catalog.perAyahTafsir.map((s) => (s.reciter, s.legacyId)),
        PerAyahTafsirReciters.bundled.map((s) => (s.reciter, s.legacyId)),
      );
      expect(
        catalog.timedTafsir.map((s) => (s.reciter, s.approxLessonBytes)),
        TimedTafsirReciters.bundled.map(
          (s) => (s.reciter, s.approxLessonBytes),
        ),
      );
      expect(catalog.hadithSources.keys, HadithAudioConfig.bundledSources.keys);
    });

    test('keeps 101-103 under their ids on the phone, as 51-53', () {
      final quran = _toolCatalog()['quran']! as List;
      expect(
        [for (final r in quran.skip(50)) ((r as Map)['id'], r['legacy_id'])],
        [(51, 101), (52, 102), (53, 103)],
      );
      expect(AudioCatalog.quranCatalogId(103), 51 + 2);
      expect(AudioCatalog.quranCatalogId(7), 7);
    });
  });

  group('a server catalog', () {
    test('adds a reciter, a Sheikh of each kind and a hadith book', () {
      final catalog = AudioCatalog.fromJson(
        _catalog(
          quran: [
            {
              'id': 54,
              'name': 'New Gapped',
              'name_ar': 'جديد',
              'kind': 'gapped',
              'mp3_url': 'https://example.test/gapped/',
              'new': true,
            },
            {
              'id': 55,
              'name': 'New Gapless',
              'kind': 'gapless',
              'mp3_url': 'https://example.test/gapless/',
              'opus_url': 'https://example.test/gapless/opus/',
            },
          ],
          tafsir: [
            {'id': 9, 'name': 'Sheekh Cusub', 'kind': 'per_ayah'},
            {
              'id': 10,
              'name': 'Sheekh Casharro',
              'kind': 'timed',
              'lesson_bytes': 1000,
            },
          ],
          hadith: [
            {
              'id': 9,
              'book': 'darimi',
              'folder': '9',
              'digits': 4,
              'ext': 'mp3',
            },
          ],
        ),
      );
      expect(catalog.skipped, isEmpty);
      expect(catalog.gapped.last.id, 54);
      expect(catalog.gapped.last.baseUrl, 'https://example.test/gapped/');
      expect(catalog.gapped.length, EveryAyahReciters.bundled.length + 1);
      expect(catalog.gapless.last.id, 55);
      expect(catalog.gapless.last.opusBaseUrl, isNotNull);
      expect(catalog.newQuranIds, {...GaplessReciters.bundledNewIds, 54});
      expect(catalog.perAyahTafsir.last.reciter.id, 9);
      expect(catalog.perAyahTafsir.last.legacyFolder, isNull);
      expect(catalog.perAyahTafsir.last.folder, '9');
      expect(catalog.timedTafsir.last.reciter.id, 10);
      expect(catalog.hadithSources.keys.last, 'darimi');
      expect(catalog.hadithSources['darimi']!.folder, '9');

      AudioCatalog.current = catalog;
      expect(EveryAyahReciters.all.last.name, 'New Gapped');
      expect(reciterSearchNames('New Gapped'), ['New Gapped', 'جديد']);
      expect(HadithAudioConfig.sourceFor('darimi'), isNotNull);
    });

    test('reciters keep the bundled order, additions after it', () {
      final catalog = AudioCatalog.fromJson(
        _catalog(
          quran: [
            {
              'id': 54,
              'name': 'Last',
              'kind': 'gapless',
              'mp3_url': 'https://example.test/last/',
            },
          ],
        ),
      );
      expect(catalog.gapless.map((r) => r.id), [
        ...GaplessReciters.bundled.map((r) => r.id),
        54,
      ]);
    });

    test('renames, fixes a URL and hides, keeping what it leaves out', () {
      final catalog = AudioCatalog.fromJson(
        _catalog(
          quran: [
            {'id': 2, 'kind': 'gapped', 'hidden': true},
            {
              'id': 51,
              'legacy_id': 101,
              'kind': 'gapless',
              'mp3_url': 'https://mirror.test/juhany/',
            },
          ],
          tafsir: [
            {'id': 3, 'kind': 'per_ayah', 'name': 'Sheekh Umar Faaruuq'},
          ],
          hadith: [
            {'id': 9 - 1, 'book': 'ahmad', 'hidden': true},
          ],
        ),
      );
      expect(catalog.skipped, isEmpty);
      expect(catalog.gapped.map((r) => r.id), isNot(contains(2)));
      expect(catalog.gapped.length, EveryAyahReciters.bundled.length - 1);
      final juhany = catalog.gapless.firstWhere((r) => r.id == 101);
      expect(juhany.baseUrl, 'https://mirror.test/juhany/');
      expect(juhany.databaseName, 'abdullah_juhany');
      expect(
        catalog.perAyahTafsir.firstWhere((s) => s.reciter.id == 3).legacyId,
        202,
      );
      expect(
        catalog.perAyahTafsir.firstWhere((s) => s.reciter.id == 3).reciter.name,
        'Sheekh Umar Faaruuq',
      );
      expect(catalog.hadithSources.keys, isNot(contains('ahmad')));
      expect(catalog.hadithSources.length, 7);
    });

    test('leaves out entries it cannot use, and nothing else', () {
      final catalog = AudioCatalog.fromJson(
        _catalog(
          quran: [
            // Not HTTPS.
            {
              'id': 54,
              'name': 'A',
              'kind': 'gapped',
              'mp3_url': 'http://x.test/',
            },
            // No trailing slash.
            {
              'id': 55,
              'name': 'B',
              'kind': 'gapped',
              'mp3_url': 'https://x.test',
            },
            // 101 is quran 51.
            {'id': 56, 'legacy_id': 101, 'kind': 'gapless'},
            // 102 is Zahrani's id on the phone: quran 52.
            {
              'id': 102,
              'name': 'C',
              'kind': 'gapped',
              'mp3_url': 'https://x.test/',
            },
            // A gapped reciter cannot turn gapless.
            {'id': 3, 'kind': 'gapless'},
            {
              'id': 57,
              'name': 'D',
              'kind': 'other',
              'mp3_url': 'https://x.test/',
            },
            {
              'id': 58,
              'name': 'E',
              'kind': 'gapped',
              'mp3_url': 'https://x.test/',
            },
            {
              'id': 58,
              'name': 'F',
              'kind': 'gapped',
              'mp3_url': 'https://y.test/',
            },
          ],
          tafsir: [
            // No lesson size.
            {'id': 9, 'kind': 'timed', 'name': 'G'},
            {'id': 8, 'kind': 'per_ayah'},
          ],
          hadith: [
            {'id': 9, 'book': 'x', 'folder': '9', 'file_map': 'bukhari'},
            {'id': 2, 'book': 'bukhari'},
            {'id': 10, 'book': 'y', 'folder': '../etc'},
          ],
        ),
      );
      expect(catalog.skipped, hasLength(12));
      expect(
        catalog.gapped
            .map((r) => r.id)
            .toSet()
            .difference(EveryAyahReciters.bundled.map((r) => r.id).toSet()),
        {58},
      );
      expect(catalog.gapped.firstWhere((r) => r.id == 58).name, 'E');
      expect(catalog.gapless, GaplessReciters.bundled);
      expect(
        catalog.timedTafsir.map((s) => s.reciter.id),
        TimedTafsirReciters.bundled.map((s) => s.reciter.id),
      );
      expect(catalog.hadithSources.keys, HadithAudioConfig.bundledSources.keys);
    });

    test('of another format is refused whole', () {
      expect(
        () => AudioCatalog.fromJson({'format': 2, 'quran': []}),
        throwsFormatException,
      );
      expect(() => AudioCatalog.fromJson([]), throwsFormatException);
    });
  });

  group('AudioCatalogSync', () {
    late Directory dir;
    late File file;
    late String? published;
    late List<String> requested;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('audio_catalog');
      file = File('${dir.path}/audio_catalog.json');
      published = _published;
      requested = [];
    });

    tearDown(() => dir.delete(recursive: true));

    AudioCatalogSync sync() => AudioCatalogSync(
      file: file,
      server: TimingFiles(
        baseUrl: Uri.parse('https://example.test/timings'),
        client: MockClient((request) async {
          requested.add(request.url.path);
          final text = published;
          if (request.url.path != '/timings/catalog.json' || text == null) {
            return http.Response('', 404);
          }
          return http.Response.bytes(utf8.encode(text), 200);
        }),
      ),
    );

    test('with nothing held, gives the bundled lists', () async {
      final catalog = await sync().load();
      expect(catalog.gapped, EveryAyahReciters.bundled);
    });

    test('saves the published catalog, used from the next load', () async {
      expect(await sync().sync(), isTrue);
      expect(requested, ['/timings/catalog.json']);

      final catalog = await sync().load();
      expect(catalog.gapped.last.id, 54);
      expect(catalog.gapped.last.name, 'Test Reciter');
      expect(catalog.newQuranIds, contains(54));
      expect(catalog.arabicNames['Test Reciter'], 'قارئ');
    });

    test('does not save the catalog it holds again', () async {
      await sync().sync();
      final saved = file.lastModifiedSync();

      expect(await sync().sync(), isFalse);
      expect(file.lastModifiedSync(), saved);
    });

    test('keeps what it holds when none is published', () async {
      await sync().sync();
      published = null;

      await expectLater(sync().sync(), throwsA(isA<http.ClientException>()));
      expect((await sync().load()).gapped.last.id, 54);
    });

    test('saves nothing this build cannot read', () async {
      published = '{"format":2}';

      await expectLater(sync().sync(), throwsFormatException);
      expect(file.existsSync(), isFalse);
    });

    test('a held copy that was changed is not used', () async {
      await sync().sync();
      final held = jsonDecode(file.readAsStringSync()) as Map;
      file.writeAsStringSync(
        jsonEncode({...held, 'catalog_json': '{"format":1}'}),
      );

      expect((await sync().load()).gapped, EveryAyahReciters.bundled);
    });
  });
}
