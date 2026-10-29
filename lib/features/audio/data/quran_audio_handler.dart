import 'dart:async';

import 'package:audio_service/audio_service.dart' as media;
import 'package:audio_session/audio_session.dart';
import 'package:flutter/widgets.dart';

import '../../../l10n/l10n.dart';
import '../../hadith/data/hadith_audio_controller.dart';
import '../../quran/domain/quran_metadata_repository.dart';
import '../../quran/domain/surah.dart';
import '../domain/playback_state.dart';
import '../domain/playback_status.dart';
import 'audio_download_controller.dart';
import 'now_playing_artwork.dart';
import 'playback_state_repository.dart';
import 'tafsir_playback_controller.dart';

/// Puts the app's one audio session — recitation and tafsir alike — behind the
/// system media controls: the Android media notification, the lock screen,
/// headset and Bluetooth buttons, and audio-focus interruptions.
///
/// Not a second player. It owns no audio at all: it *observes*
/// [PlaybackStateRepository] (and [TafsirPlaybackController], for which of the
/// two is running) and publishes that as the notification, and it routes the
/// notification's buttons back into the very same calls the reader's mini
/// player makes — through the tafsir session while one is active, through
/// recitation otherwise. Created once at startup and held for the app's whole
/// life, so no screen being disposed can end playback or take the controls
/// with it.
///
/// Two rules the reader already keeps, kept here too for when no screen is
/// open: an interruption (a call, another app taking audio, headphones pulled
/// out) pauses, and nothing ever resumes on its own afterwards.
///
/// A hadith recording ([HadithAudioController]) plays on a player of its own,
/// but shares these controls: while a hadith session is active the
/// notification describes it and its buttons drive it, and an interruption
/// pauses it the same as recitation.
class QuranAudioHandler extends media.BaseAudioHandler {
  QuranAudioHandler({
    required PlaybackStateRepository playbackState,
    required AudioDownloadController downloads,
    required QuranMetadataRepository metadata,
    TafsirPlaybackController? tafsir,
    HadithAudioController? hadith,
    NowPlayingArtwork? artwork,
  }) : _playbackState = playbackState,
       _downloads = downloads,
       _metadata = metadata,
       _tafsir = tafsir,
       _hadith = hadith,
       _artwork = artwork {
    _playbackState.addListener(_publish);
    _tafsir?.addListener(_publish);
    _hadith?.addListener(_publish);
    _publish();
  }

  final PlaybackStateRepository _playbackState;
  final AudioDownloadController _downloads;
  final QuranMetadataRepository _metadata;
  final TafsirPlaybackController? _tafsir;
  final HadithAudioController? _hadith;
  final NowPlayingArtwork? _artwork;

  AppLocalizations _l10n = lookupAppLocalizations(const Locale('en'));

  final List<StreamSubscription<Object?>> _sessionSubscriptions = [];

  /// Registers this handler with the platform and returns it, or null where
  /// there is no media session to register with (a desktop build, a test).
  static Future<QuranAudioHandler?> start(
    QuranAudioHandler Function() create,
  ) async {
    try {
      final session = await AudioSession.instance;
      // Speech, not music: another app's short sound (a navigation prompt)
      // pauses recitation rather than talking over a ducked verse.
      await session.configure(const AudioSessionConfiguration.speech());
      final handler = await media.AudioService.init(
        builder: create,
        config: const media.AudioServiceConfig(
          androidNotificationChannelId: 'com.example.quran_app.playback',
          androidNotificationChannelName: 'Recitation',
          androidNotificationChannelDescription:
              'Controls for Qur’an recitation and Tafsiir while they play.',
          androidNotificationIcon: 'drawable/ic_launcher_monochrome',
          // Left at their defaults: paused, the notification can be swiped
          // away and the app let go (playing, it stays, as the system expects
          // of media), and a skip is 10 s — [PlaybackStateRepository.seekStep].
        ),
      );
      handler._listenToSession(session);
      return handler;
    } on Object catch (error) {
      debugPrint('QuranAudioHandler: background audio unavailable ($error)');
      return null;
    }
  }

  void _listenToSession(AudioSession session) {
    _sessionSubscriptions
      ..add(session.interruptionEventStream.listen(onInterruption))
      ..add(session.becomingNoisyEventStream.listen((_) => onBecomingNoisy()));
  }

  /// Another app took the audio: a call, a voice note, a video. Pauses, and
  /// does nothing when the interruption ends — the listener resumes by hand.
  /// Ducking is left to the platform (configured for speech, Android reports
  /// it as a pause anyway).
  @visibleForTesting
  void onInterruption(AudioInterruptionEvent event) {
    if (event.begin && event.type != AudioInterruptionType.duck) {
      _pauseEverything();
    }
  }

  /// Headphones pulled out or Bluetooth dropped: never carry on through the
  /// phone's speaker.
  @visibleForTesting
  void onBecomingNoisy() => _pauseEverything();

  void _pauseEverything() {
    unawaited(_playbackState.pause());
    unawaited(_hadith?.pause());
  }

  /// The interface language the notification's text is written in — kept in
  /// step with the app's own by `BackgroundAudioLocaleBinding`.
  void updateLocalizations(AppLocalizations l10n) {
    if (l10n.localeName == _l10n.localeName) return;
    _l10n = l10n;
    _lastItemKey = null;
    _publish();
  }

  bool get _tafsirActive => _tafsir?.isActive ?? false;

  /// The hadith session holding the controls, or null when recitation has
  /// them.
  HadithAudioController? get _activeHadith {
    final hadith = _hadith;
    return hadith != null && hadith.isActive ? hadith : null;
  }

  // ---- transport: the same routing as the reader's mini player -----------

  @override
  Future<void> play() async {
    final hadith = _activeHadith;
    if (hadith != null) {
      if (hadith.phase == HadithAudioPhase.paused) {
        await hadith.togglePlayPause();
      }
      return;
    }
    final tafsir = _tafsir;
    if (tafsir != null && tafsir.isActive) {
      if (_playbackState.value.state != PlaybackState.playing) {
        await tafsir.togglePlayPause();
      }
      return;
    }
    if (_playbackState.value.state == PlaybackState.playing) return;
    try {
      // Downloads the current position's range first if it needs one, as the
      // reader bar's own Play does.
      await _downloads.togglePlayPause();
    } on Object catch (error) {
      debugPrint('QuranAudioHandler: play failed ($error)');
    }
  }

  @override
  Future<void> pause() async {
    final hadith = _activeHadith;
    if (hadith != null) return hadith.pause();
    return _playbackState.pause();
  }

  @override
  Future<void> stop() async {
    final hadith = _activeHadith;
    if (hadith != null) return hadith.stop();
    final tafsir = _tafsir;
    if (tafsir != null && tafsir.isActive) {
      await tafsir.stop();
    } else {
      await _playbackState.stop();
    }
  }

  @override
  Future<void> skipToNext() async {
    // A hadith is a single recording: there is no next track to skip to.
    if (_activeHadith != null) return;
    final tafsir = _tafsir;
    if (tafsir != null && tafsir.isActive) return tafsir.next();
    return _playbackState.next();
  }

  @override
  Future<void> skipToPrevious() async {
    if (_activeHadith != null) return;
    final tafsir = _tafsir;
    if (tafsir != null && tafsir.isActive) return tafsir.previous();
    return _playbackState.previous();
  }

  @override
  Future<void> seek(Duration position) async {
    final hadith = _activeHadith;
    if (hadith != null) {
      await hadith.seek(position);
    } else {
      await _playbackState.seek(position);
    }
    _forcePositionUpdate = true;
    _publish();
  }

  Duration get _position =>
      _activeHadith?.position ?? _playbackState.value.position;

  @override
  Future<void> fastForward() => seek(
    _position +
        (_activeHadith != null
            ? HadithAudioController.forwardStep
            : PlaybackStateRepository.seekStep),
  );

  @override
  Future<void> rewind() => seek(
    _position -
        (_activeHadith != null
            ? HadithAudioController.rewindStep
            : PlaybackStateRepository.seekStep),
  );

  /// The app swiped out of Recents. A session that is sounding keeps going —
  /// that is what the notification is for; one that is not is ended, so
  /// nothing lingers in the shade for audio no one is listening to.
  @override
  Future<void> onTaskRemoved() async {
    final hadith = _activeHadith;
    if (hadith != null) {
      if (hadith.phase != HadithAudioPhase.playing) await hadith.stop();
      return;
    }
    if (_playbackState.value.state != PlaybackState.playing) await stop();
  }

  // ---- publishing ---------------------------------------------------------

  String? _lastItemKey;
  bool _forcePositionUpdate = false;

  void _publish() {
    final hadith = _activeHadith;
    if (hadith != null) {
      _publishHadith(hadith);
      return;
    }
    final status = _playbackState.value;
    _publishState(status);
    _publishItem(status);
  }

  /// The notification for a hadith recording: its book and number, play or
  /// pause, stop and a seek bar — no skip buttons, there being no next track.
  void _publishHadith(HadithAudioController hadith) {
    final track = hadith.track;
    if (track == null) return;
    final key = 'hadith:${track.hadith.id}:${hadith.duration.inMilliseconds}';
    if (key != _lastItemKey) {
      _lastItemKey = key;
      final bookName = _l10n.localeName == 'ar'
          ? track.book.nameAr
          : track.book.nameEn;
      mediaItem.add(
        media.MediaItem(
          id: 'hadith:${track.book.slug}:${track.number}',
          title: _l10n.hadithAudioTrackTitle(bookName, track.number),
          album: _l10n.commonHadith,
          duration: hadith.duration > Duration.zero ? hadith.duration : null,
        ),
      );
      _forcePositionUpdate = true;
    }

    final playing = hadith.phase == HadithAudioPhase.playing;
    final processing = hadith.phase == HadithAudioPhase.loading
        ? media.AudioProcessingState.loading
        : media.AudioProcessingState.ready;
    final previous = playbackState.value;
    final expected = previous.playing
        ? previous.updatePosition +
              DateTime.now().difference(previous.updateTime) * previous.speed
        : previous.updatePosition;
    final drifted =
        (hadith.position - expected).abs() > const Duration(seconds: 1);
    if (!_forcePositionUpdate &&
        !drifted &&
        previous.processingState == processing &&
        // Loading counts as playing, as an ayah's does: the foreground
        // service must not drop while the file arrives.
        previous.playing ==
            (playing || hadith.phase == HadithAudioPhase.loading) &&
        previous.speed == hadith.speed) {
      return;
    }
    _forcePositionUpdate = false;
    playbackState.add(
      media.PlaybackState(
        processingState: processing,
        playing: playing || hadith.phase == HadithAudioPhase.loading,
        controls: [
          if (playing) media.MediaControl.pause else media.MediaControl.play,
          media.MediaControl.stop,
        ],
        androidCompactActionIndices: const [0, 1],
        systemActions: const {
          media.MediaAction.seek,
          media.MediaAction.fastForward,
          media.MediaAction.rewind,
        },
        updatePosition: hadith.position,
        bufferedPosition: hadith.duration,
        speed: hadith.speed,
      ),
    );
  }

  void _publishState(PlaybackStatus status) {
    final tafsirActive = _tafsirActive;
    // Between two ayahs' tafsir the service reads stopped while the next
    // segment is found (or its file downloaded) — still one session, so the
    // notification stays up as loading instead of vanishing and returning.
    final continuing = status.state == PlaybackState.stopped && tafsirActive;
    final processing = switch (status.state) {
      PlaybackState.playing ||
      PlaybackState.paused => media.AudioProcessingState.ready,
      PlaybackState.preparing => media.AudioProcessingState.loading,
      PlaybackState.stopped =>
        continuing
            ? media.AudioProcessingState.loading
            : media.AudioProcessingState.idle,
    };
    // Preparing counts as playing: it is the hop to the next ayah, and
    // dropping out of the foreground there would let the system kill the
    // app between two verses.
    final playing =
        status.state == PlaybackState.playing ||
        status.state == PlaybackState.preparing ||
        continuing;

    final previous = playbackState.value;
    final expected = previous.playing
        ? previous.updatePosition +
              DateTime.now().difference(previous.updateTime) * previous.speed
        : previous.updatePosition;
    // Only what the notification cannot extrapolate for itself crosses the
    // platform channel — not every position tick.
    final drifted =
        (status.position - expected).abs() > const Duration(seconds: 1);
    if (!_forcePositionUpdate &&
        !drifted &&
        previous.processingState == processing &&
        previous.playing == playing &&
        previous.speed == status.speed) {
      return;
    }
    _forcePositionUpdate = false;

    playbackState.add(
      media.PlaybackState(
        processingState: processing,
        playing: playing,
        controls: [
          media.MediaControl.skipToPrevious,
          if (status.state == PlaybackState.playing)
            media.MediaControl.pause
          else
            media.MediaControl.play,
          media.MediaControl.skipToNext,
          media.MediaControl.stop,
        ],
        androidCompactActionIndices: const [0, 1, 2],
        systemActions: const {
          media.MediaAction.seek,
          media.MediaAction.fastForward,
          media.MediaAction.rewind,
        },
        updatePosition: status.position,
        bufferedPosition: status.duration,
        speed: status.speed,
      ),
    );
  }

  void _publishItem(PlaybackStatus status) {
    final tafsirActive = _tafsirActive;
    final tafsirName = tafsirActive
        ? _tafsir!.reciterName
        : status.tafsirReciterName;
    // Recitation is titled by its queue, so a Bismillah reads as the ayah it
    // opens rather than as nothing, or as the ayah before it.
    final ayah = tafsirName == null && status.state != PlaybackState.stopped
        ? _playbackState.queuePosition
        : status.currentAyah;
    if (ayah == null) return;
    final key =
        '${ayah.surah}:${ayah.ayah}:${tafsirName != null}:${status.duration.inMilliseconds}';
    if (key == _lastItemKey) return;
    _lastItemKey = key;

    final surah = _surah(ayah.surah);
    final surahName = surah == null
        ? '${ayah.surah}'
        : (_l10n.localeName == 'ar' ? surah.arabicName : surah.transliteration);
    final item = media.MediaItem(
      id: 'quran:${ayah.surah}:${ayah.ayah}:${tafsirName != null ? 'tafsir' : 'recitation'}',
      title: '$surahName, ${_l10n.commonAyahNumber(ayah.ayah)}',
      artist: tafsirName != null
          ? '$tafsirName (${_l10n.ayahActionTafsir})'
          : status.reciter?.name,
      album: tafsirName != null ? _l10n.ayahActionTafsir : _l10n.appTitle,
      duration: status.duration > Duration.zero ? status.duration : null,
      artUri: mediaItem.value?.extras?['surah'] == ayah.surah
          ? mediaItem.value?.artUri
          : null,
      extras: {'surah': ayah.surah, 'ayah': ayah.ayah},
    );
    mediaItem.add(item);
    // A new ayah is a new track: its position starts over.
    _forcePositionUpdate = true;
    _publishState(status);

    final artwork = _artwork;
    if (surah != null && artwork != null && item.artUri == null) {
      unawaited(
        artwork.forSurah(surah).then((uri) {
          // Still the same track by the time the art is ready?
          if (uri == null || mediaItem.value?.id != item.id) return;
          mediaItem.add(item.copyWith(artUri: uri));
        }),
      );
    }
  }

  Surah? _surah(int number) {
    for (final surah in _metadata.getSurahs()) {
      if (surah.number == number) return surah;
    }
    return null;
  }

  @visibleForTesting
  Future<void> close() async {
    _playbackState.removeListener(_publish);
    _tafsir?.removeListener(_publish);
    _hadith?.removeListener(_publish);
    for (final subscription in _sessionSubscriptions) {
      await subscription.cancel();
    }
  }
}

/// Keeps [QuranAudioHandler]'s notification text in the interface language
/// the reader chose, following it when it changes in Settings.
class BackgroundAudioLocaleBinding extends StatefulWidget {
  const BackgroundAudioLocaleBinding({
    super.key,
    required this.handler,
    required this.child,
  });

  final QuranAudioHandler? handler;
  final Widget child;

  @override
  State<BackgroundAudioLocaleBinding> createState() =>
      _BackgroundAudioLocaleBindingState();
}

class _BackgroundAudioLocaleBindingState
    extends State<BackgroundAudioLocaleBinding> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.handler?.updateLocalizations(context.l10n);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
