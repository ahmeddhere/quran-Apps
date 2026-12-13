import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_app/features/audio/data/audio_catalog.dart';
import 'package:quran_app/features/audio/data/gapless_reciters.dart';
import 'package:quran_app/features/audio/data/recitation_timing_database_data_source.dart';
import 'package:quran_app/features/audio/data/recitation_timing_sync.dart';
import 'package:quran_app/features/audio/data/tafsir_set_sync.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_database_data_source.dart';
import 'package:quran_app/features/audio/data/tafsir_timing_sync.dart';
import 'package:quran_app/features/audio/data/timed_tafsir_reciters.dart';
import 'package:quran_app/features/audio/data/timing_files.dart';
import 'package:quran_app/features/audio/domain/tafsir_timing.dart';
import 'package:quran_app/features/hadith/data/hadith_tafsir_timings.dart';

/// What `tool/publish_timings.py` built, read the way phones read the server.
const _built = 'tool/timing_files';

TimingFiles _server() => TimingFiles(
  baseUrl: Uri.parse('https://example.test/timings'),
  client: MockClient((request) async {
    final file = File('$_built/${request.url.pathSegments.skip(1).join('/')}');
    if (!file.existsSync()) return http.Response('', 404);
    return http.Response.bytes(file.readAsBytesSync(), 200);
  }),
);

/// The version the app computes for one published file.
String _versionOf(String fileName, List<Object?> rows) => switch (fileName) {
  RecitationTimingDatabaseDataSource.fileName =>
    RecitationTimingDatabaseDataSource.fileVersion([
      for (final r in rows.cast<List>())
        (
          surah: r[0] as int,
          ayah: r[1] as int,
          startMs: r[2] as int,
          endMs: r[3] as int,
        ),
    ]),
  TafsirSetSync.fileName => TafsirSetSync.versionOf([
    for (final r in rows.cast<List>())
      TafsirTiming(
        fileName: TimedTafsirReciter.fileNameFor(r[0] as String),
        surahNumber: r[1] as int,
        ayahNumber: r[2] as int,
        startMs: r[3] as int,
        endMs: r[4] as int,
      ),
  ]),
  HadithTafsirTimings.fileName => HadithTafsirTimings.versionOf(rows),
  _ => TafsirTimingDatabaseDataSource.fileVersion(fileName, [
    for (final r in rows.cast<List>())
      TafsirTiming(
        fileName: fileName,
        surahNumber: r[0] as int,
        ayahNumber: r[1] as int,
        startMs: r[2] as int,
        endMs: r[3] as int,
      ),
  ]),
};

void main() {
  final built = Directory(_built).existsSync();
  final skip = built ? null : 'run py tool/publish_timings.py first';

  test('every published file is the version its manifest lists', () async {
    final server = _server();
    final manifest =
        jsonDecode(File('$_built/manifest.json').readAsStringSync()) as Map;
    var files = 0;
    for (final entry in (manifest['sets'] as List).cast<Map>()) {
      final kind = TimingKind.values.firstWhere(
        (k) => k.folder == entry['kind'],
      );
      final set = (await server.set(kind, entry['id'] as int))!;
      final where = '${kind.folder}/${set.id}';
      for (final MapEntry(key: name, value: version) in set.files.entries) {
        // file() itself checks the file is this set's.
        final payload = await server.file(set, version);
        expect(payload['file_name'], name, reason: where);
        expect(
          _versionOf(name, payload['timings']! as List),
          version,
          reason: '$where/$name',
        );
        files++;
      }
    }
    expect(files, greaterThan(70));
  }, skip: skip);

  test('every set the app looks for is there, under its catalog id', () async {
    final server = _server();
    Future<bool> has(TimingKind kind, int id) async =>
        await server.set(kind, id) != null;

    expect(await has(TimingKind.tafsir, TafsirTimingSync.setId), isTrue);
    expect(
      await has(TimingKind.hadithTafsir, HadithTafsirTimings.setId),
      isTrue,
    );
    for (final sheikh in TimedTafsirReciters.bundled) {
      expect(await has(TimingKind.tafsir, sheikh.reciter.id), isTrue);
    }
    for (final reciter in GaplessReciters.bundled) {
      expect(
        await has(TimingKind.quran, RecitationTimingSync.setIdOf(reciter.id)),
        isTrue,
        reason: reciter.name,
      );
    }
    final listed = [
      for (final s
          in (jsonDecode(File('$_built/manifest.json').readAsStringSync())
                  as Map)['sets']
              as List)
        '${s['kind']}/${s['id']}',
    ];
    expect(listed, [
      'hadith_tafsir/1',
      for (var id = 41; id <= 53; id++) 'quran/$id',
      'tafsir/1',
      'tafsir/8',
    ]);
  }, skip: skip);

  test('the published catalog reads whole', () async {
    final catalog = AudioCatalog.fromJson(
      jsonDecode(await _server().catalog()),
    );
    expect(catalog.skipped, isEmpty);
    expect(catalog.gapped.length, AudioCatalog.bundled().gapped.length);
  }, skip: skip);
}
