import 'dart:async';

import '../../audio/data/audio_download_controller.dart';
import '../../audio/domain/ayah_position.dart';
import '../../subac/data/subac_controller.dart';

/// The "macalin" of a Hifz lesson: recites one ayah at a time for the reader
/// to repeat. Abstract so the lesson flow does not depend on the audio stack.
abstract class HifzTeacher {
  /// Makes sure every ayah of the lesson can be played (downloads it).
  Future<void> prepare(AyahPosition first, AyahPosition last);

  /// Recites [ayah]; [onEnded] gets how long it took. Completes once
  /// playback has started (or turned out to be impossible — then [onEnded]
  /// is called at once with [Duration.zero]).
  Future<void> recite(
    AyahPosition ayah, {
    required void Function(Duration) onEnded,
  });

  Future<void> stop();
}

/// The teacher is the reciter the reader already chose for listening: its
/// audio is fetched by [AudioDownloadController] into the same folder normal
/// playback uses, and played one ayah at a time with
/// `AudioPlaybackService.playOneAyah` — the same path Subac uses.
class AppReciterTeacher implements HifzTeacher {
  final AudioDownloadController downloads;
  final SubacController? subac;

  AppReciterTeacher(this.downloads, {this.subac});

  @override
  Future<void> prepare(AyahPosition first, AyahPosition last) async {
    // Only one thing should drive the player at a time.
    if (subac?.isActive ?? false) await subac!.stop();
    await downloads.playback.stop();
    await downloads.ensureRangeDownloaded(
      startSurah: first.surah,
      startAyah: first.ayah,
      endSurah: last.surah,
      endAyah: last.ayah,
    );
  }

  @override
  Future<void> recite(
    AyahPosition ayah, {
    required void Function(Duration) onEnded,
  }) async {
    final playback = downloads.playback;
    await playback.playOneAyah(ayah.surah, ayah.ayah, onEnded: onEnded);
    // No file for this ayah: nothing will play, so nothing would ever end.
    if (playback.isCurrentAudioMissing) onEnded(Duration.zero);
  }

  @override
  Future<void> stop() => downloads.playback.stop();
}
