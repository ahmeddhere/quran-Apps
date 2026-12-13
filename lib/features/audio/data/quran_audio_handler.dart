import 'dart:async';

import 'package:audio_service/audio_service.dart' as media;
import 'package:audio_session/audio_session.dart';
import 'package:flutter/widgets.dart';

import '../../../core/platform/phone_call_state.dart';

import '../../../l10n/l10n.dart';
import '../../hadith/data/hadith_audio_controller.dart';
import '../../quran/domain/quran_metadata_repository.dart';
import '../../quran/domain/surah.dart';
import '../../quran/presentation/quran_labels.dart';
import '../domain/playback_state.dart';
import '../domain/playback_status.dart';
import '../domain/reciter_names.dart';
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
/// Interruptions, with or without a screen open: a phone call (or any other
/// app taking the audio for a while) pauses, and the call ending resumes
/// exactly where it stopped — unless the listener paused, stopped or played
/// it by hand meanwhile. Headphones pulled out, or another app taking the
/// audio for good, pause and never resume on their own.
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
    DateTime Function() clock = DateTime.now,
  }) : _now = clock,
       _playbackState = playbackState,
       _downloads = downloads,
       _metadata = metadata,
       _tafsir = tafsir,
       _hadith = hadith,
       _artwork = artwork {
    _playbackState.addListener(_publish);
    _tafsir?.addListener(_publish);
    _hadith?.addListener(_publish);
    _publish();
    _instance = this;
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
          // Android Auto: the library ([getChildren]) is drawn as lists, not
          // a grid of artless tiles.
          androidBrowsableRootExtras: {
            'android.media.browse.CONTENT_STYLE_SUPPORTED': true,
            'android.media.browse.CONTENT_STYLE_BROWSABLE_HINT': 1,
            'android.media.browse.CONTENT_STYLE_PLAYABLE_HINT': 1,
          },
          // Off: left on, the session stays registered as the system's
          // media-button receiver after the app is gone, and the Play key a
          // car stereo or Bluetooth device sends as it connects boots the
          // app headless and starts reciting. Buttons still reach a session
          // that is alive; a dead app stays dead.
          androidResumeOnClick: false,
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
      // Audio focus and the phone's call state: a ringing call takes no
      // focus on some phones (Samsung), so focus alone misses it.
      ..add(PhoneCallState.interruptions(session).listen(onInterruption))
      ..add(session.becomingNoisyEventStream.listen((_) => onBecomingNoisy()))
      ..add(session.devicesChangedEventStream.listen((_) => onRouteChanged()));
  }

  /// How long after an audio output connects or drops a Play from outside
  /// the app is ignored. A car or Bluetooth device sends one on its own as it
  /// connects — and some send a Pause as they drop, which the platform hands
  /// over as a play/pause toggle — and neither is the listener asking.
  static const _routeChangeGrace = Duration(seconds: 5);

  /// The same, after a media browser connects — Android Auto, a car's own
  /// media screen, Bluetooth browsing. Android Auto asks the app it last
  /// used to play as it connects, through the very call its Play button
  /// makes, with nothing to tell the two apart but when it comes. Longer
  /// than [_routeChangeGrace]: the car takes its time.
  static const _browserConnectGrace = Duration(seconds: 15);

  final DateTime Function() _now;
  DateTime? _remotePlayHeldUntil;

  /// Whether the listener has had something playing since the last device or
  /// browser connected. Only then may a Play from outside start a *stopped*
  /// session: it is the listener pressing Play on what they just stopped,
  /// not a car that has only now arrived asking for audio.
  bool _startedSinceConnect = false;
  bool _wasSounding = false;

  /// An audio output appeared or went away (a car, a headset, Bluetooth).
  @visibleForTesting
  void onRouteChanged() => _holdRemotePlay(_routeChangeGrace);

  /// A media browser asked for the library's root, which it does as it
  /// connects.
  @visibleForTesting
  void onBrowserConnected() => _holdRemotePlay(_browserConnectGrace);

  /// Nothing is held while something is sounding (unless [evenIfSounding]):
  /// there is no pause to protect, and the listener's own Pause then Play
  /// must both work.
  void _holdRemotePlay(Duration grace, {bool evenIfSounding = false}) {
    final sounding = _isSounding;
    _startedSinceConnect = sounding;
    if (sounding && !evenIfSounding) return;
    final until = _now().add(grace);
    final held = _remotePlayHeldUntil;
    if (held == null || until.isAfter(held)) _remotePlayHeldUntil = until;
  }

  bool get _remotePlayHeld {
    final until = _remotePlayHeldUntil;
    return until != null && _now().isBefore(until);
  }

  /// Something starting to sound while Play from outside is held was started
  /// by hand — in the app, or picked in the car's list — so the hold is over.
  void _trackStart() {
    final sounding = _isSounding;
    if (sounding && !_wasSounding) {
      _remotePlayHeldUntil = null;
      _startedSinceConnect = true;
    }
    _wasSounding = sounding;
  }

  /// Set when an interruption paused something that was sounding, so its end
  /// can resume it; cleared by anything the listener does in between (Pause,
  /// Stop, playing again by hand) and by headphones being pulled out.
  bool _resumeAfterInterruption = false;

  /// Whether the pause [_resumeAfterInterruption] waits on has landed yet —
  /// a session seen playing *after* it was paused was resumed by hand.
  bool _interruptionPauseLanded = false;

  /// Whether what the interruption paused was a hadith recording, not
  /// recitation or tafsir — only that one is ever resumed.
  bool _interruptedHadith = false;

  static QuranAudioHandler? _instance;

  /// For a screen that handled an interruption itself (a Subac session it
  /// paused, a lesson it stopped): the end of the interruption must not
  /// resume the audio underneath it.
  static void keepPausedAfterInterruption() =>
      _instance?._clearInterruptionResume();

  void _clearInterruptionResume() {
    _resumeAfterInterruption = false;
    _interruptionPauseLanded = false;
  }

  /// Another app took the audio: a phone call (incoming or outgoing), a voice
  /// note, a video. Pauses; when a *transient* interruption ends (Android
  /// gives the focus back — the call hung up), resumes exactly where it
  /// paused, but only what was actually sounding and only if the listener did
  /// not pause, stop or play it by hand meanwhile. A permanent loss (another
  /// media app starting) never resumes. Ducking is left to the platform
  /// (configured for speech, Android reports it as a pause anyway).
  @visibleForTesting
  void onInterruption(AudioInterruptionEvent event) {
    if (event.type == AudioInterruptionType.duck) return;
    if (event.begin) {
      // A second begin while already paused for the first keeps that one's
      // resume: nothing is sounding now, but it was when the call came.
      if (!_resumeAfterInterruption) {
        _resumeAfterInterruption = _isSounding;
        _interruptionPauseLanded = false;
        _interruptedHadith = _activeHadith != null;
      }
      _pauseEverything();
      return;
    }
    final resume =
        _resumeAfterInterruption && event.type == AudioInterruptionType.pause;
    final wasHadith = _interruptedHadith;
    _clearInterruptionResume();
    if (resume) unawaited(_resumeInterrupted(wasHadith: wasHadith));
  }

  /// Something audible right now (or a hop between two ayahs of it).
  bool get _isSounding {
    final hadith = _activeHadith;
    if (hadith != null) {
      return hadith.phase == HadithAudioPhase.playing ||
          hadith.phase == HadithAudioPhase.loading;
    }
    final state = _playbackState.value.state;
    return state == PlaybackState.playing || state == PlaybackState.preparing;
  }

  /// Watches the session an interruption paused: stopped, or played again
  /// after the pause landed, and it is no longer the interruption's to resume.
  void _trackInterruptedSession() {
    if (!_resumeAfterInterruption) return;
    final hadith = _activeHadith;
    final bool paused;
    final bool stopped;
    if (_interruptedHadith) {
      paused = hadith?.phase == HadithAudioPhase.paused;
      stopped = hadith == null;
    } else if (hadith != null) {
      // A hadith started by hand over the paused recitation.
      paused = false;
      stopped = true;
    } else {
      final state = _playbackState.value.state;
      paused = state == PlaybackState.paused;
      // Between two tafsir segments the service reads stopped mid-session.
      stopped = state == PlaybackState.stopped && !_tafsirActive;
    }
    if (stopped) {
      _clearInterruptionResume();
    } else if (paused) {
      _interruptionPauseLanded = true;
    } else if (_interruptionPauseLanded) {
      _clearInterruptionResume();
    }
  }

  /// Picks up exactly where the interruption paused — never restarting the
  /// ayah, as the reader's Play from paused does.
  Future<void> _resumeInterrupted({required bool wasHadith}) async {
    try {
      final hadith = _activeHadith;
      if (wasHadith || hadith != null) {
        if (wasHadith && hadith?.phase == HadithAudioPhase.paused) {
          await hadith!.togglePlayPause();
        }
        return;
      }
      if (_playbackState.value.state == PlaybackState.paused) {
        await _playbackState.resume();
      }
    } on Object catch (error) {
      debugPrint(
        'QuranAudioHandler: resume after interruption failed ($error)',
      );
    }
  }

  /// Headphones pulled out or Bluetooth dropped: never carry on through the
  /// phone's speaker — not even when a call also under way ends.
  @visibleForTesting
  void onBecomingNoisy() {
    // Held even though it is still sounding: the pause below has not landed.
    _holdRemotePlay(_routeChangeGrace, evenIfSounding: true);
    _clearInterruptionResume();
    _pauseEverything();
  }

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

  /// Whether something is playing or paused — not stopped, and not the
  /// saved position a fresh process starts with.
  bool get _hasLiveSession =>
      _activeHadith != null ||
      _tafsirActive ||
      _playbackState.value.state != PlaybackState.stopped;

  /// The hadith session holding the controls, or null when recitation has
  /// them.
  HadithAudioController? get _activeHadith {
    final hadith = _hadith;
    return hadith != null && hadith.isActive ? hadith : null;
  }

  // ---- transport: the same routing as the reader's mini player -----------

  /// Play from outside the app: the notification, a headset or car button,
  /// Android Auto, the system's media controls. A car asks for this by
  /// itself as it connects, so:
  ///
  ///  * just after a device or media browser connects it is ignored — a
  ///    session the listener paused or stopped stays that way;
  ///  * otherwise it resumes a paused session;
  ///  * it starts a *stopped* one only if the listener had something playing
  ///    since the last connection (see [_startedSinceConnect]). A stopped
  ///    session is also what a freshly started process has, and that one is
  ///    started from the app, or by picking something in the car's list.
  @override
  Future<void> play() async {
    if (_remotePlayHeld) return;
    await _playCurrent(startIfStopped: _startedSinceConnect);
  }

  Future<void> _playCurrent({required bool startIfStopped}) async {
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
    final state = _playbackState.value.state;
    if (state != PlaybackState.paused &&
        !(startIfStopped && state == PlaybackState.stopped)) {
      return;
    }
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
    // Paused by hand (the notification, a headset) during a call: it stays so.
    _clearInterruptionResume();
    final hadith = _activeHadith;
    if (hadith != null) return hadith.pause();
    return _playbackState.pause();
  }

  @override
  Future<void> stop() async {
    _clearInterruptionResume();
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
    // A hadith moves on through the reader's list, as an ayah does.
    final hadith = _activeHadith;
    if (hadith != null) return hadith.next();
    final tafsir = _tafsir;
    if (tafsir != null && tafsir.isActive) return tafsir.next();
    return _playbackState.next();
  }

  @override
  Future<void> skipToPrevious() async {
    final hadith = _activeHadith;
    if (hadith != null) return hadith.previous();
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

  // ---- browsing: Android Auto and other media browsers --------------------
  //
  // The same service the notification lives in answers the car's browse
  // requests, so a surah picked there plays on the one player, through the
  // same download-then-play path as the ayah toolbar's Play.

  static const _surahsFolderId = 'surahs';
  static const _resumeId = 'resume';
  static const _surahIdPrefix = 'surah:';

  /// What a media browser may ask of the session besides the transport
  /// buttons: seeking, and starting something from its library or by voice.
  static const _systemActions = {
    media.MediaAction.seek,
    media.MediaAction.fastForward,
    media.MediaAction.rewind,
    media.MediaAction.playFromMediaId,
    media.MediaAction.playFromSearch,
  };

  @override
  Future<List<media.MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]) async {
    final resume = _resumeItem();
    switch (parentMediaId) {
      case media.AudioService.browsableRootId:
        onBrowserConnected();
        return [
          ?resume,
          media.MediaItem(
            id: _surahsFolderId,
            title: _l10n.downloadAmountSurahs,
            playable: false,
          ),
        ];
      case media.AudioService.recentRootId:
        // What the system builds its "resume" card from, in the shade, after
        // the app is closed or the phone restarted. Offered only while a
        // session is paused: one that was stopped must not come back.
        return [if (_hasLiveSession) ?resume];
      case _surahsFolderId:
        return [for (final surah in _metadata.getSurahs()) _surahItem(surah)];
    }
    return const [];
  }

  @override
  Future<media.MediaItem?> getMediaItem(String mediaId) async {
    if (mediaId == _resumeId) return _resumeItem();
    final surah = _surahFromMediaId(mediaId);
    return surah == null ? null : _surahItem(surah);
  }

  @override
  Future<void> playFromMediaId(
    String mediaId, [
    Map<String, dynamic>? extras,
  ]) async {
    // Picked by hand from the car's list, so it may start a stopped session.
    if (mediaId == _resumeId) return _playCurrent(startIfStopped: true);
    final surah = _surahFromMediaId(mediaId);
    if (surah != null) await _playSurah(surah.number);
  }

  /// "Play Surah Al-Kahf" (or "… 18") said to the car or the Assistant. An
  /// empty query is a plain "play": whatever was last playing carries on.
  @override
  Future<void> playFromSearch(
    String query, [
    Map<String, dynamic>? extras,
  ]) async {
    final surah = matchSurah(query);
    if (surah == null) return play();
    await _playSurah(surah.number);
  }

  /// The surah [query] names, by number or by name, or null.
  @visibleForTesting
  Surah? matchSurah(String query) {
    String normalize(String text) => text
        .toLowerCase()
        .replaceAll(RegExp(r'\b(surah|surat|sura|suurat|suurad)\b'), '')
        .replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
    final wanted = normalize(query);
    if (wanted.isEmpty) return null;
    final surahs = _metadata.getSurahs();
    final number = int.tryParse(wanted);
    if (number != null) {
      for (final surah in surahs) {
        if (surah.number == number) return surah;
      }
      return null;
    }
    // Spoken "Al Kahf" and written "Al-Kahf" alike, with or without the "al".
    String bare(String name) =>
        name.startsWith('al') && name.length > 4 ? name.substring(2) : name;
    Surah? partial;
    for (final surah in surahs) {
      for (final name in [surah.transliteration, surah.arabicName]) {
        final candidate = normalize(name);
        if (candidate == wanted || bare(candidate) == bare(wanted)) {
          return surah;
        }
        if (partial == null &&
            wanted.length >= 3 &&
            candidate.contains(bare(wanted))) {
          partial = surah;
        }
      }
    }
    return partial;
  }

  /// Ends any tafsir or hadith session (the car asked for recitation), then
  /// plays [number] from its first ayah, downloading it first if need be.
  Future<void> _playSurah(int number) async {
    try {
      final hadith = _activeHadith;
      if (hadith != null) await hadith.stop();
      final tafsir = _tafsir;
      if (tafsir != null && tafsir.isActive) await tafsir.stop();
      await _downloads.playAyah(number, 1);
    } on Object catch (error) {
      debugPrint('QuranAudioHandler: play from browser failed ($error)');
    }
  }

  /// The browser's "carry on" entry: whatever the notification describes,
  /// or null while there is nothing to carry on with.
  media.MediaItem? _resumeItem() {
    final current = mediaItem.value;
    if (current == null) return null;
    return media.MediaItem(
      id: _resumeId,
      title: current.title,
      artist: current.artist,
      album: _l10n.commonResume,
      artUri: current.artUri,
    );
  }

  media.MediaItem _surahItem(Surah surah) => media.MediaItem(
    id: '$_surahIdPrefix${surah.number}',
    title:
        '${localizeDigits('${surah.number}', _l10n)}. '
        '${_l10n.localeName == 'ar' ? surah.arabicName : surah.transliteration}',
    album: _l10n.appTitle,
  );

  Surah? _surahFromMediaId(String mediaId) {
    if (!mediaId.startsWith(_surahIdPrefix)) return null;
    final number = int.tryParse(mediaId.substring(_surahIdPrefix.length));
    return number == null ? null : _surah(number);
  }

  // ---- publishing ---------------------------------------------------------

  String? _lastItemKey;
  bool _forcePositionUpdate = false;

  void _publish() {
    _trackStart();
    _trackInterruptedSession();
    final hadith = _activeHadith;
    if (hadith != null) {
      _publishHadith(hadith);
      return;
    }
    final status = _playbackState.value;
    _publishState(status);
    // Stopped: idle has just told audio_service to stop and cancel the
    // notification. A media item sent after it (the stop resets the duration,
    // so the key always changes) re-posts that notification on the dying
    // service — a card left in the shade whose Stop reaches nothing. The
    // item is sent again with the next play; only a fresh process, with no
    // item yet, still gets one, for the media browser's resume entry.
    if (playbackState.value.processingState ==
            media.AudioProcessingState.idle &&
        mediaItem.value != null) {
      _lastItemKey = null;
      return;
    }
    _publishItem(status);
  }

  /// The notification for a hadith recording: its book and number, and the
  /// same controls as recitation's — previous, play or pause, next, stop —
  /// with a seek bar.
  void _publishHadith(HadithAudioController hadith) {
    final track = hadith.track;
    if (track == null) return;
    final key =
        'hadith:${track.hadith.id}:${track.explanation}:'
        '${hadith.duration.inMilliseconds}';
    if (key != _lastItemKey) {
      _lastItemKey = key;
      final bookName = _l10n.localeName == 'ar'
          ? track.book.nameAr
          : track.book.nameEn;
      mediaItem.add(
        media.MediaItem(
          id: 'hadith:${track.book.slug}:${track.number}',
          // Every number of a joined entry, as the reader shows it.
          title: _l10n.hadithAudioTrackTitle(
            bookName,
            track.hadith.numberLabel(
              separator: _l10n.localeName == 'ar' ? '، ' : ', ',
            )!,
          ),
          album: track.explanation
              ? _l10n.hadithExplanationSheikh
              : _l10n.commonHadith,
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
          media.MediaControl.skipToPrevious,
          if (playing) media.MediaControl.pause else media.MediaControl.play,
          media.MediaControl.skipToNext,
          media.MediaControl.stop,
        ],
        androidCompactActionIndices: const [0, 1, 2],
        systemActions: _systemActions,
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
        systemActions: _systemActions,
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
      title:
          '$surahName, ${localizeDigits(_l10n.commonAyahNumber(ayah.ayah), _l10n)}',
      artist: tafsirName != null
          ? '${reciterDisplayName(tafsirName, _l10n)} (${_l10n.ayahActionTafsir})'
          : status.reciter == null
          ? null
          : reciterDisplayName(status.reciter!.name, _l10n),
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
    if (identical(_instance, this)) _instance = null;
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
