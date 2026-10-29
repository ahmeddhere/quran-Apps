import 'dart:io';

import '../../quran/domain/quran_metadata_repository.dart';
import '../../settings/data/app_settings.dart';
import '../domain/audio_download_repository.dart';
import '../domain/reciter.dart';
import '../domain/reciter_repository.dart';
import 'audio_playback_service.dart';
import 'audio_queue.dart';
import 'reciter_audio_directory.dart';

/// Everything the reciter picker needs, in one dependency: the catalog to
/// list, which reciters already have local downloads, and how to make a
/// chosen reciter the one [AudioPlaybackService] actually plays next.
///
/// A facade rather than handing the picker four separate repositories,
/// since the same "build a queue for this reciter, at the same position,
/// and remember the choice" sequence belongs in one place regardless of how
/// many screens end up opening the picker.
class ReciterSelectionController {
  final ReciterRepository reciters;
  final AudioDownloadRepository downloads;
  final AudioPlaybackService playback;
  final AppSettings appSettings;
  final QuranMetadataRepository quranMetadata;
  final Directory audioRoot;

  const ReciterSelectionController({
    required this.reciters,
    required this.downloads,
    required this.playback,
    required this.appSettings,
    required this.quranMetadata,
    required this.audioRoot,
  });

  /// Every reciter in display order — see [ReciterRepository.getReciters].
  List<Reciter> get allReciters => reciters.getReciters();

  /// The reciter [playback] is currently loaded onto.
  Reciter get activeReciter => playback.queue.reciter;

  /// Every reciter id with at least one ayah already downloaded.
  Future<Set<int>> reciterIdsWithDownloads() =>
      downloads.reciterIdsWithDownloads();

  /// Makes [reciter] the one [playback] plays next, picking up at the same
  /// position the previous reciter was at (or [AudioQueue.startAyah] if
  /// nothing had played yet), and remembers the choice for the next launch.
  ///
  /// A no-op when [reciter] is already [activeReciter] — nothing to switch,
  /// and re-loading the same reciter would only stop audio already playing.
  ///
  /// [keepSessionOpen] leaves a live session preparing at its ayah instead of
  /// stopping it — see [AudioPlaybackService.switchQueue].
  Future<void> selectReciter(
    Reciter reciter, {
    bool keepSessionOpen = false,
  }) async {
    if (reciter == activeReciter) return;

    final current = playback.queue;
    final newQueue = AudioQueue(
      reciter,
      current.startAyah,
      current.endAyah,
      quranMetadata: quranMetadata,
      audioDirectory: reciterAudioDirectory(audioRoot, reciter),
      extension: current.extension,
      timings: current.timings,
      ayahRepeatCount: current.ayahRepeatCount,
      rangeRepeatCount: current.rangeRepeatCount,
    );
    if (!current.isOutOfBounds) {
      newQueue.playAt(current.currentSurah, current.currentAyah);
    }

    await playback.switchQueue(newQueue, keepSessionOpen: keepSessionOpen);
    await appSettings.setLastReciterKey(reciter.id.toString());
  }
}
