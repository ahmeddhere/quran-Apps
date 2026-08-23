import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../../quran/domain/quran_metadata_repository.dart';
import '../../settings/domain/settings_repository.dart';
import '../domain/audio_repository.dart';

/// Drives continuous playback of a reciter's downloaded Quran audio.
///
/// A `ChangeNotifier`-based engine, the same shape as `DownloadManager`: it
/// owns its own state and the mini-player bar observes it. Playback only ever
/// plays what [AudioRepository] already has stored — this never reaches the
/// network, which keeps it a strict consumer of what `DownloadManager` has
/// already fetched rather than a second downloader.
class PlaybackController extends ChangeNotifier {
  final AudioRepository _audioRepository;
  final QuranMetadataRepository _quranMetadata;
  final SettingsRepository _settings;
  final AudioPlayer _player;

  /// Writes are held back this long, so a run of quick ayah changes produces
  /// one write instead of many — same idea as `ReadingProgressProvider`.
  static const Duration _writeDelay = Duration(milliseconds: 400);

  PlaybackController({
    required this._audioRepository,
    required this._quranMetadata,
    required this._settings,
    AudioPlayer? player,
  }) : _player = player ?? AudioPlayer() {
    _completionSubscription = _player.onPlayerComplete.listen((_) => _onTrackFinished());
  }

  String? _reciterKey;
  int _currentSurah = 1;
  int _currentAyah = 1;
  bool _isPlaying = false;

  /// True while an ayah that turned out not to be downloaded stopped
  /// playback — the mini-player shows this rather than silently doing
  /// nothing, since "nothing happened" looks identical to "nothing is wrong".
  bool _stalledOnMissingAudio = false;

  Timer? _positionDebounce;
  late final StreamSubscription<void> _completionSubscription;

  String? get reciterKey => _reciterKey;
  int get currentSurah => _currentSurah;
  int get currentAyah => _currentAyah;
  bool get isPlaying => _isPlaying;
  bool get stalledOnMissingAudio => _stalledOnMissingAudio;

  /// Reads the last saved position, so the bar shows where playback left off
  /// before the first tap of Play.
  Future<void> loadInitialPosition() async {
    final position = await _settings.getPlaybackPosition();
    if (position != null) {
      _currentSurah = position.$1;
      _currentAyah = position.$2;
      notifyListeners();
    }
  }

  /// Starts playback for [reciterKey] from the current position, or resumes
  /// if already paused on the same reciter.
  Future<void> play(String reciterKey) async {
    if (_isPlaying) return;

    if (_reciterKey == reciterKey && _player.state == PlayerState.paused) {
      _isPlaying = true;
      notifyListeners();
      await _player.resume();
      return;
    }

    _reciterKey = reciterKey;
    _isPlaying = true;
    notifyListeners();
    await _playCurrent();
  }

  Future<void> pause() async {
    if (!_isPlaying) return;
    _isPlaying = false;
    notifyListeners();
    await _player.pause();
  }

  Future<void> toggle(String reciterKey) => _isPlaying ? pause() : play(reciterKey);

  /// Jumps playback straight to [surah]/[ayah] for [reciterKey], replacing
  /// whatever is currently playing or paused — unlike [play], which resumes
  /// in place, this always retargets, since choosing "Play" on a specific
  /// ayah is a request to start exactly there. Auto-advance afterward is
  /// unchanged: this only ever sets where playback starts, and
  /// [_onTrackFinished] carries on exactly as it does from any other start.
  Future<void> playAyah(String reciterKey, int surah, int ayah) async {
    _reciterKey = reciterKey;
    _currentSurah = surah;
    _currentAyah = ayah;
    _isPlaying = true;
    notifyListeners();
    _persistPositionDebounced();
    await _playCurrent();
  }

  Future<void> _playCurrent() async {
    final reciterKey = _reciterKey;
    if (reciterKey == null) return;

    final bytes = await _audioRepository.getAudioBytes(
      reciterKey,
      _currentSurah,
      _currentAyah,
    );
    if (bytes == null) {
      _isPlaying = false;
      _stalledOnMissingAudio = true;
      notifyListeners();
      return;
    }

    _stalledOnMissingAudio = false;
    await _player.play(BytesSource(bytes));
  }

  Future<void> _onTrackFinished() async {
    if (!_isPlaying) return;
    _advance();
    await _playCurrent();
  }

  void _advance() {
    final surahs = _quranMetadata.getSurahs();
    final surah = surahs.firstWhere((s) => s.number == _currentSurah, orElse: () => surahs.first);

    if (_currentAyah < surah.ayahCount) {
      _currentAyah += 1;
    } else {
      _currentSurah = _currentSurah >= 114 ? 1 : _currentSurah + 1;
      _currentAyah = 1;
    }
    notifyListeners();
    _persistPositionDebounced();
  }

  void _persistPositionDebounced() {
    _positionDebounce?.cancel();
    _positionDebounce = Timer(
      _writeDelay,
      () => _settings.savePlaybackPosition(_currentSurah, _currentAyah),
    );
  }

  @override
  void dispose() {
    _positionDebounce?.cancel();
    _completionSubscription.cancel();
    _player.dispose();
    super.dispose();
  }
}
