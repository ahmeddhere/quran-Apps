// The tracking layer's relay: AyahTrackerPresenter watches the recitation state
// (and a running Subac session), works out which page the ayah in focus sits
// on, and asks a bound AyahTrackerItem to bring it into view — stashing the
// request as pending when no item can act yet, and replaying it once one can.
//
// The screen-level behaviour this underpins (a leaf turning to follow the
// reciter, a rotation snapping back to the recited verse) is covered end to end
// in reader_playback_highlight_test.dart and reader_rotation_test.dart; this
// pins the presenter's own fan-out, dedupe-free forwarding, and pending retry.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/audio/domain/playback_state.dart';
import 'package:quran_app/features/audio/domain/playback_status.dart';
import 'package:quran_app/features/audio/domain/reciter.dart';
import 'package:quran_app/features/quran/data/quran_database_data_source.dart';
import 'package:quran_app/features/quran/data/quran_metadata_repository_impl.dart';
import 'package:quran_app/features/quran/presentation/tracking/ayah_tracker_item.dart';
import 'package:quran_app/features/quran/presentation/tracking/ayah_tracker_presenter.dart';
import 'package:quran_app/features/subac/data/subac_controller.dart';
import 'package:quran_app/features/subac/domain/subac_setup.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/build_test_playback_state_repository.dart';

/// Records every reveal it is asked for. [ready] gates whether it acts (a real
/// item returns false while its scrollable is not attached); [pages] narrows
/// which pages it claims, matching a future split-consolidation item.
class _RecordingItem extends AyahTrackerItem {
  _RecordingItem({this.ready = true, this.pages});

  bool ready;
  final Set<int>? pages;

  final List<({int page, int surah, int ayah, AyahRevealIntent intent})> calls =
      [];

  @override
  bool handles(int page) => pages == null || pages!.contains(page);

  @override
  bool reveal({
    required int page,
    required int surah,
    required int ayah,
    required AyahRevealIntent intent,
  }) {
    calls.add((page: page, surah: surah, ayah: ayah, intent: intent));
    return ready;
  }
}

/// A status carrying [surah]/[ayah] in [state]. [position] varies between the
/// position ticks real playback emits several times a second — all carrying
/// the same ayah — so a [ValueNotifier] actually publishes each one.
PlaybackStatus _status(
  int surah,
  int ayah, {
  PlaybackState state = PlaybackState.playing,
  Duration position = Duration.zero,
}) => PlaybackStatus(
  currentAyah: AyahPosition(surah, ayah),
  state: state,
  reciter: const Reciter(
    id: 1,
    name: 'Test',
    baseUrl: 'https://everyayah.com/data/Test_128kbps/',
    isGapless: false,
  ),
  position: position,
  duration: Duration.zero,
  speed: 1,
  isCurrentAudioMissing: false,
  followPage: true,
  ayahRepeatCount: 1,
);

PlaybackStatus _playing(
  int surah,
  int ayah, {
  Duration position = Duration.zero,
}) => _status(surah, ayah, position: position);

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

  late PlaybackStateRepository playback;
  late SubacController subac;
  late AyahTrackerPresenter presenter;

  setUp(() {
    playback = buildTestPlaybackStateRepository(metadata);
    subac = SubacController(
      playback: buildTestAudioPlaybackService(metadata),
      playbackState: playback,
      quranMetadata: metadata,
    );
    presenter = AyahTrackerPresenter(
      playbackState: playback,
      subac: subac,
      metadata: metadata,
    );
  });

  tearDown(() async {
    presenter.dispose();
    await subac.stop();
    subac.dispose();
    playback.dispose();
  });

  test('a playing ayah is revealed on its own page, as a follow', () {
    final item = _RecordingItem();
    presenter.bind([item]);

    playback.value = _playing(2, 5);

    expect(item.calls, hasLength(1));
    expect(item.calls.single.surah, 2);
    expect(item.calls.single.ayah, 5);
    expect(item.calls.single.page, metadata.pageForAyah(2, 5));
    expect(item.calls.single.intent, AyahRevealIntent.follow);
  });

  test('every status change is forwarded — dedupe is the item\'s job', () {
    final item = _RecordingItem();
    presenter.bind([item]);

    playback.value = _playing(2, 5, position: const Duration(seconds: 1));
    playback.value = _playing(2, 5, position: const Duration(seconds: 2));
    playback.value = _playing(2, 5, position: const Duration(seconds: 3));

    expect(item.calls, hasLength(3));
    expect(item.calls.map((c) => c.ayah), everyElement(5));
  });

  test('a stopped session reveals nothing', () {
    final item = _RecordingItem();
    presenter.bind([item]);

    playback.value = PlaybackStatus.initial; // state: stopped

    expect(item.calls, isEmpty);
  });

  test(
    'a paused ayah reveals nothing — the highlight is gone, nothing to follow',
    () {
      final item = _RecordingItem();
      presenter.bind([item]);

      playback.value = _playing(2, 5);
      item.calls.clear();

      // Playback pauses on the same ayah — `currentAyah` is still reported.
      playback.value = _status(2, 5, state: PlaybackState.paused);

      expect(item.calls, isEmpty);
    },
  );

  test(
    'redispatch after playback pauses does not jump to the last-played ayah',
    () {
      final item = _RecordingItem();
      presenter.bind([item]);

      playback.value = _playing(2, 5);
      playback.value = _status(2, 5, state: PlaybackState.paused);
      item.calls.clear();

      presenter.redispatch(); // e.g. a rotation

      expect(item.calls, isEmpty);
    },
  );

  test('the first ready item wins; a not-ready one is skipped', () {
    final notReady = _RecordingItem(ready: false);
    final ready = _RecordingItem();
    presenter.bind([notReady, ready]);

    playback.value = _playing(2, 5);

    expect(notReady.calls, hasLength(1));
    expect(ready.calls, hasLength(1));
  });

  test(
    'a reveal no item could act on is stashed and replayed by retryPending',
    () {
      final item = _RecordingItem(ready: false);
      presenter.bind([item]);

      playback.value = _playing(2, 5);
      expect(item.calls, hasLength(1));

      item.ready = true;
      presenter.retryPending();

      expect(item.calls, hasLength(2));
      expect(item.calls.last.intent, AyahRevealIntent.resync);
    },
  );

  test('binding a new item replays a pending reveal against it', () {
    presenter.bind([_RecordingItem(ready: false)]);
    playback.value = _playing(2, 5);

    final fresh = _RecordingItem();
    presenter.bind([fresh]);

    expect(fresh.calls, hasLength(1));
    expect(fresh.calls.single.ayah, 5);
    expect(fresh.calls.single.intent, AyahRevealIntent.resync);
  });

  test('redispatch re-reveals the current ayah as a resync', () {
    final item = _RecordingItem();
    presenter.bind([item]);
    playback.value = _playing(2, 5);
    item.calls.clear();

    presenter.redispatch();

    expect(item.calls, hasLength(1));
    expect(item.calls.single.ayah, 5);
    expect(item.calls.single.intent, AyahRevealIntent.resync);
  });

  test('redispatch is a no-op when nothing is playing', () {
    final item = _RecordingItem();
    presenter.bind([item]);

    presenter.redispatch();

    expect(item.calls, isEmpty);
  });

  test('an item that does not handle the page is passed over', () {
    final page = metadata.pageForAyah(2, 5);
    final other = _RecordingItem(pages: {page + 1});
    final match = _RecordingItem(pages: {page});
    presenter.bind([other, match]);

    playback.value = _playing(2, 5);

    expect(other.calls, isEmpty);
    expect(match.calls, hasLength(1));
  });

  test('a running Subac session reveals its current ayah', () async {
    final item = _RecordingItem();
    presenter.bind([item]);

    await subac.start(
      const SubacSetup(
        start: AyahPosition(2, 1),
        end: AyahPosition(2, 4),
        reciterStarts: true,
        reviewMode: SubacReviewMode.skip,
      ),
    );

    expect(item.calls, isNotEmpty);
    for (final call in item.calls) {
      expect(call.surah, 2);
      expect(call.ayah, inInclusiveRange(1, 4));
    }
  });

  test('a session\'s very first ayah is a resync — a boundary jumped straight '
      'to, not stepped on from wherever the reader was — and every ayah after '
      'it is an ordinary follow', () async {
    final item = _RecordingItem();
    presenter.bind([item]);

    await subac.start(
      const SubacSetup(
        start: AyahPosition(2, 1),
        end: AyahPosition(2, 4),
        reciterStarts: true,
        reviewMode: SubacReviewMode.skip,
      ),
    );

    expect(item.calls.first.intent, AyahRevealIntent.resync);
    expect(item.calls.first.ayah, 1);
    expect(
      item.calls.skip(1).map((c) => c.intent),
      everyElement(AyahRevealIntent.follow),
      reason: 'turn-taking within a running session is unchanged',
    );

    await subac.stop();
    item.calls.clear();

    // A fresh session — even over the very same range — is a fresh
    // boundary jump of its own.
    await subac.start(
      const SubacSetup(
        start: AyahPosition(2, 1),
        end: AyahPosition(2, 4),
        reciterStarts: true,
        reviewMode: SubacReviewMode.skip,
      ),
    );

    expect(item.calls.first.intent, AyahRevealIntent.resync);
  });

  test('after dispose, a status change reveals nothing', () {
    final item = _RecordingItem();
    presenter.bind([item]);
    presenter.dispose();

    playback.value = _playing(2, 5);

    expect(item.calls, isEmpty);
  });
}
