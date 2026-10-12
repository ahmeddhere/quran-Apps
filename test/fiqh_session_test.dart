import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:quran_app/core/database/app_database.dart';
import 'package:quran_app/features/fiqh/domain/fiqh_reading_position.dart';
import 'package:quran_app/features/hadith/domain/hadith_reading_position.dart';
import 'package:quran_app/features/sessions/data/reading_session_database_data_source.dart';
import 'package:quran_app/features/sessions/data/reading_session_table.dart';
import 'package:quran_app/features/sessions/domain/reading_session.dart';
import 'package:quran_app/features/sessions/presentation/reading_session_provider.dart';
import 'package:quran_app/features/settings/domain/scrolling_mode.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_reading_session_repository.dart';

const _safinah = FiqhReadingPosition(
  bookTitle: 'سفينة النجاة',
  entryIndex: 3,
  entryTitle: 'فصل',
);
const _abiShuja = FiqhReadingPosition(
  bookTitle: 'متن أبي شجاع',
  entryIndex: 10,
);
const _bukhari = HadithReadingPosition(bookId: 1, chapterId: 1, hadithId: 2);

ReadingSession _mushaf(String id, {bool active = true}) => ReadingSession(
  id: id,
  title: id,
  lastSurah: 2,
  lastAyah: 255,
  lastPage: 42,
  readingMode: ScrollingMode.juz,
  createdAt: DateTime(2026),
  lastReadAt: DateTime(2026),
  isActive: active,
);

void main() {
  group('ReadingSession.kind', () {
    test('is decided by which position the session holds', () {
      expect(_mushaf('m').kind, SessionKind.mushaf);
      expect(_mushaf('h').copyWith(hadith: _bukhari).kind, SessionKind.hadith);
      expect(_mushaf('f').copyWith(fiqh: _safinah).kind, SessionKind.fiqh);
    });
  });

  group('ReadingSessionProvider — Fiqh', () {
    late FakeReadingSessionRepository repository;
    late ReadingSessionProvider provider;

    setUp(() {
      repository = FakeReadingSessionRepository();
      repository.rows['m'] = _mushaf('m');
      provider = ReadingSessionProvider(
        repository,
        initialSessions: repository.rows.values.toList(),
      );
    });

    tearDown(() => provider.dispose());

    test('first Fiqh read starts a "My Reading" Fiqh session, leaving the '
        "Mushaf's active session alone", () async {
      provider.updateFiqhPosition(_safinah);
      await provider.commitFiqhPosition();

      final active = provider.activeFiqhSession!;
      expect(active.title, 'My Reading');
      expect(active.fiqh, _safinah);
      expect(repository.rows[active.id]!.fiqh, _safinah);
      expect(provider.activeSession!.id, 'm');
      expect(provider.activeHadithSession, isNull);
    });

    test('later reads move the same active Fiqh session', () async {
      provider.updateFiqhPosition(_safinah);
      provider.updateFiqhPosition(_abiShuja);
      await provider.commitFiqhPosition();

      expect(provider.sessions.where((s) => s.isFiqh), hasLength(1));
      expect(provider.activeFiqhSession!.fiqh, _abiShuja);
    });

    test('creating and switching Fiqh sessions never touches the other '
        'kinds', () async {
      provider.updateHadithPosition(_bukhari);
      await provider.commitHadithPosition();
      final hadithId = provider.activeHadithSession!.id;

      final first = await provider.createFiqh(position: _safinah);
      final second = await provider.createFiqh(position: _abiShuja);
      expect(provider.activeFiqhSession!.id, second.id);

      await provider.activate(first.id);
      expect(provider.activeFiqhSession!.id, first.id);
      expect(repository.rows[second.id]!.isActive, isFalse);
      expect(provider.activeSession!.id, 'm');
      expect(provider.activeHadithSession!.id, hadithId);
    });

    test(
      'deleting the active Fiqh session hands it to another Fiqh one',
      () async {
        final first = await provider.createFiqh(position: _safinah);
        final second = await provider.createFiqh(position: _abiShuja);

        await provider.delete(second.id);
        expect(provider.activeFiqhSession!.id, first.id);
        expect(provider.activeSession!.id, 'm');
      },
    );
  });

  group('ReadingSessionDatabaseDataSource — Fiqh', () {
    late Directory dir;
    late Database db;
    late ReadingSessionDatabaseDataSource source;

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('fiqh_sessions');
      db = await AppDatabase.open(
        path: p.join(dir.path, 'user.db'),
        migrations: ReadingSessionTable.migrations,
      );
      source = ReadingSessionDatabaseDataSource(db);
    });

    tearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });

    test(
      'round-trips a Fiqh position and keeps each kind active apart',
      () async {
        await source.upsert(_mushaf('m'));
        await source.upsert(_mushaf('h').copyWith(hadith: _bukhari));
        await source.upsert(
          _mushaf('f1', active: false).copyWith(fiqh: _safinah),
        );
        await source.upsert(_mushaf('f2').copyWith(fiqh: _abiShuja));

        final activated = await source.activate('f1');
        expect(activated!.fiqh, _safinah);
        expect(activated.fiqh!.entryTitle, 'فصل');

        final byId = {for (final s in await source.getAll()) s.id: s};
        expect(byId['f1']!.isActive, isTrue);
        expect(byId['f2']!.isActive, isFalse);
        expect(byId['m']!.isActive, isTrue);
        expect(byId['h']!.isActive, isTrue);
        expect(byId['m']!.isMushaf, isTrue);

        await source.activate('m');
        final after = {for (final s in await source.getAll()) s.id: s};
        expect(after['f1']!.isActive, isTrue);
        expect(after['h']!.isActive, isTrue);
      },
    );
  });
}
