import 'dart:io';

import 'package:quran_app/features/audio/data/audio_playback_service.dart';
import 'package:quran_app/features/audio/data/audio_queue.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/audio/domain/reciter.dart';
import 'package:quran_app/features/quran/domain/quran_metadata_repository.dart';

import 'fake_audio_player_engine.dart';

const testReciter = Reciter(
  id: 1,
  name: 'Test Reciter',
  baseUrl: 'https://everyayah.com/data/Test_Reciter_128kbps/',
  isGapless: false,
);

/// An [AudioPlaybackService] wired to a [FakeAudioPlayerEngine] — no real
/// audio plugin involved, which crashes outright under `flutter test`; see
/// `JustAudioPlayerEngine`'s own doc — for widget tests that need the
/// provider tree satisfied without exercising real playback themselves.
///
/// [audioDirectory] defaults to the bare system temp directory, which is
/// fine as long as nothing actually writes a file there — a test that
/// downloads (or otherwise writes) real audio must pass its own, since the
/// bare system temp dir is shared and never cleaned up between tests.
AudioPlaybackService buildTestAudioPlaybackService(
  QuranMetadataRepository quranMetadata, {
  Directory? audioDirectory,
}) {
  final lastSurah = quranMetadata.getSurahs().last;
  final queue = AudioQueue(
    testReciter,
    const AyahPosition(1, 1),
    AyahPosition(lastSurah.number, lastSurah.ayahCount),
    quranMetadata: quranMetadata,
    audioDirectory: audioDirectory ?? Directory.systemTemp,
  );
  return AudioPlaybackService(queue: queue, engine: FakeAudioPlayerEngine());
}

/// A [PlaybackStateRepository] wrapping [buildTestAudioPlaybackService] — for
/// tests that only need the provider tree satisfied, not to drive playback.
PlaybackStateRepository buildTestPlaybackStateRepository(
  QuranMetadataRepository quranMetadata,
) => PlaybackStateRepository(buildTestAudioPlaybackService(quranMetadata));
