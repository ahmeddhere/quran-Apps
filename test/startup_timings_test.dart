// What startup reads of the gapless reciters' timings before the app opens:
// who is on offer and the one reciter in use — not all 81k rows.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/audio/data/recitation_timing_database_data_source.dart';
import 'package:quran_app/features/audio/data/recitation_timing_table.dart';
import 'package:quran_app/features/audio/data/recitation_timings.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _first = <RecitationTiming>[
  (surah: 1, ayah: 1, startMs: 0, endMs: 6000),
  (surah: 1, ayah: 2, startMs: 6000, endMs: 11000),
  (surah: 2, ayah: 1, startMs: 500, endMs: 9000),
];
const _second = <RecitationTiming>[
  (surah: 1, ayah: 1, startMs: 10, endMs: 7000),
];

void main() {
  late Database db;
  late RecitationTimingDatabaseDataSource source;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    db = await AppDatabase.open(
      migrations: RecitationTimingTable.migrations,
      path: inMemoryDatabasePath,
    );
    source = RecitationTimingDatabaseDataSource(db);
    await source.replaceReciter(101, _first);
    await source.replaceReciter(103, _second);
  });

  tearDown(() => db.close());

  test('packed rows read back as the same timings', () async {
    final all = await source.readAll();
    expect(all.keys, unorderedEquals([101, 103]));
    expect(all[101], unorderedEquals(_first));
    expect(all[103], _second);
  });

  test('versions are those of the stored timings', () async {
    expect(await source.versions(), {
      101: RecitationTimingDatabaseDataSource.fileVersion(_first),
      103: RecitationTimingDatabaseDataSource.fileVersion(_second),
    });
  });

  test('every reciter is on offer before his timings are read', () async {
    final timings = RecitationTimings(source, localReciterIds: () => {102});
    await timings.loadReciterIds();
    await timings.loadReciter(103);

    expect(timings.hasTimings(101), isTrue);
    expect(timings.hasTimings(102), isTrue, reason: 'a downloaded database');
    expect(timings.hasTimings(41), isFalse);
    expect(timings.spanOf(103, 1, 1)?.end, const Duration(seconds: 7));
    expect(timings.spanOf(101, 1, 1), isNull);

    await timings.reload();
    expect(timings.spanOf(101, 2, 1)?.end, const Duration(seconds: 9));
    expect(timings.spanOf(103, 1, 1)?.end, const Duration(seconds: 7));
    expect(timings.hasTimings(102), isFalse, reason: 'it held nothing');
  });

  test('ready waits for a reload, and the last one asked for wins', () async {
    final timings = RecitationTimings(source);
    timings.reload().ignore();
    await source.replaceReciter(103, const []);
    timings.reload().ignore();
    await timings.ready;
    expect(timings.hasTimings(101), isTrue);
    expect(timings.hasTimings(103), isFalse);
  });
}
