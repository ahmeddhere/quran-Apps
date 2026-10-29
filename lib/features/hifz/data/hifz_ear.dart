import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

import '../domain/hifz_word.dart';
import '../domain/recitation_matcher.dart';
import 'ctc_decoder.dart';
import 'hifz_assets.dart';
import 'hifz_model_store.dart';
import 'log_mel_extractor.dart';
import 'streaming_asr_engine.dart';

/// Why the ear could not get ready or listen.
enum HifzEarError {
  modelNotConfigured,
  downloadFailed,
  modelFailed,
  micDenied,
  micFailed,
}

class HifzEarException implements Exception {
  final HifzEarError error;
  const HifzEarException(this.error);

  @override
  String toString() => 'HifzEarException(${error.name})';
}

/// What listens to the reader during a Hifz lesson and marks their words.
/// Abstract so the lesson flow (`HifzController`) can be tested without a
/// microphone or the speech model.
abstract class HifzEar {
  /// Starts opening the speech model ahead of a lesson, if it is already on
  /// the device — never downloads. Safe to call any number of times.
  void warmUp();

  /// Makes the ear ready: downloads the speech model on first use
  /// ([onDownload] gets 0..1) and opens it ([onLoading] just before).
  /// Throws [HifzEarException].
  Future<void> prepare({
    void Function(double)? onDownload,
    VoidCallback? onLoading,
  });

  /// Asks for the microphone if needed; whether it may be used.
  Future<bool> requestPermission();

  /// Starts listening for the reader reciting [words]; [onUpdate] gets the
  /// live per-word results. Throws [HifzEarException] if the mic fails.
  Future<void> start(
    List<HifzWord> words,
    void Function(List<HifzWordResult>) onUpdate,
  );

  /// Without closing the mic, starts matching over on [words] from what the
  /// reader says from now on — what was heard before no longer counts.
  /// Tasmee' uses it to have the reader say a missed word again. A no-op
  /// with no turn on.
  void rematch(List<HifzWord> words);

  /// Ends the turn: recognises what is left and returns the final results
  /// (words not reached still pending). The mic is stopped too, unless
  /// [keepMic] leaves it open for the next [start] (audio between turns is
  /// dropped); [cancel] closes it.
  Future<List<HifzWordResult>> finish({bool keepMic = false});

  /// Abandons the turn without a result.
  Future<void> cancel();

  /// When the mic last heard a voice in this turn; null until it has.
  DateTime? get lastVoice;

  /// How loud the mic hears the reader right now, 0..1 (0 between turns).
  ValueListenable<double> get level;

  void dispose();
}

/// The on-device ear: mic (16 kHz PCM16) → [LogMelExtractor] → CMVN →
/// [StreamingAsrEngine] (≈1.1 s chunks) → [CtcDecoder] → [RecitationMatcher].
/// Nothing leaves the device.
class OnDeviceEar implements HifzEar {
  final HifzModelStore _store;

  OnDeviceEar({HifzModelStore? store}) : _store = store ?? HifzModelStore();

  /// RMS level (of samples in [-1, 1]) above which the mic is hearing a voice.
  static const double _voiceLevel = 0.02;

  /// The start of a turn is not counted as the reader's voice: the phone's
  /// own speaker is still ringing out the teacher's last sound, and taking
  /// that for the reader would start the "they have finished" clock at once.
  static const Duration _echoGrace = Duration(milliseconds: 1200);

  HifzAssets? _assets;
  StreamingAsrEngine? _engine;

  /// The model being opened, shared by [warmUp] and [prepare].
  Future<StreamingAsrEngine>? _opening;

  /// Created on first use: a recorder claims the platform's audio plugin, and
  /// the reader builds this ear long before (if ever) a lesson needs the mic.
  AudioRecorder? _recorderInstance;
  AudioRecorder get _recorder => _recorderInstance ??= AudioRecorder();

  /// The open mic stream, kept across turns when [finish] gets `keepMic`.
  /// Its one listener hands audio to the turn in progress, if any.
  StreamSubscription<Uint8List>? _micSub;

  // The turn in progress.
  _Turn? _turn;
  Future<void> _pipeline = Future.value();
  bool _disposed = false;

  @override
  DateTime? get lastVoice => _turn?.lastVoice;

  final ValueNotifier<double> _level = ValueNotifier(0);

  @override
  ValueListenable<double> get level => _level;

  /// RMS at which [level] reads full: a firm recitation voice on a phone mic.
  static const double _fullLevel = 0.15;

  @override
  void warmUp() {
    if (_engine != null || _opening != null) return;
    unawaited(() async {
      try {
        if (!await _store.isInstalled()) return;
        await _open();
      } catch (_) {
        // [prepare] reports it, when a lesson actually needs the model.
      }
    }());
  }

  /// Opens the model once, on a background isolate (see
  /// [StreamingAsrEngine.openInBackground]); concurrent callers share it.
  Future<StreamingAsrEngine> _open() {
    return _opening ??= () async {
      final watch = Stopwatch()..start();
      try {
        final engine = await StreamingAsrEngine.openInBackground(
          await _store.modelFile(),
        );
        debugPrint('Hifz: model opened in ${watch.elapsedMilliseconds} ms');
        if (_disposed) {
          engine.dispose();
        } else {
          _engine = engine;
        }
        return engine;
      } catch (e) {
        _opening = null; // a later lesson may try again
        rethrow;
      }
    }();
  }

  @override
  Future<void> prepare({
    void Function(double)? onDownload,
    VoidCallback? onLoading,
  }) async {
    _assets ??= await HifzAssets.load();
    if (_engine != null) return;
    if (!await _store.isInstalled()) {
      if (!_store.isConfigured) {
        throw const HifzEarException(HifzEarError.modelNotConfigured);
      }
      try {
        await _store.download(onProgress: onDownload);
      } catch (e) {
        debugPrint('Hifz: model download failed: $e');
        throw const HifzEarException(HifzEarError.downloadFailed);
      }
    }
    onLoading?.call();
    try {
      await _open();
    } catch (e) {
      debugPrint('Hifz: model failed to load: $e');
      throw const HifzEarException(HifzEarError.modelFailed);
    }
  }

  @override
  Future<bool> requestPermission() => _recorder.hasPermission();

  @override
  Future<void> start(
    List<HifzWord> words,
    void Function(List<HifzWordResult>) onUpdate,
  ) async {
    _turn = null; // the mic, if open, stays open
    _level.value = 0;
    // A step left over from a turn cut short must finish before the model's
    // caches are reset, or it would write stale caches back.
    await _pipeline;
    final engine = _engine!;
    engine.reset();
    final turn = _Turn(
      mel: LogMelExtractor(_assets!.filterbank),
      decoder: CtcDecoder(_assets!.vocab),
      matcher: RecitationMatcher(words),
      onUpdate: onUpdate,
    );
    _turn = turn;
    try {
      if (_micSub == null) {
        final stream = await _recorder.startStream(
          const RecordConfig(
            encoder: AudioEncoder.pcm16bits,
            sampleRate: LogMelExtractor.sampleRate,
            numChannels: 1,
            // autoGain / echoCancel / noiseSuppress stay at their default
            // (off): the model was trained on unprocessed phone audio.
          ),
        );
        if (!identical(_turn, turn)) {
          await _recorder.stop();
          return;
        }
        // One listener for as long as the mic is open; audio that arrives
        // with no turn on (the teacher's voice) is dropped.
        _micSub = stream.listen((bytes) {
          final current = _turn;
          if (current != null) _onAudio(current, bytes);
        });
      }
    } catch (e) {
      debugPrint('Hifz: mic failed: $e');
      _turn = null;
      throw const HifzEarException(HifzEarError.micFailed);
    }
  }

  @override
  void rematch(List<HifzWord> words) {
    final turn = _turn;
    if (turn == null) return;
    turn.matcher = RecitationMatcher(words);
    // Audio already captured belongs to what came before: its letters, as
    // they are recognised, are skipped (see [_recognise]).
    turn.cutoffFrame = turn.framesIn;
    turn.letterOffset = hifzLetters(turn.decoder.text).length;
  }

  @override
  Future<List<HifzWordResult>> finish({bool keepMic = false}) async {
    final turn = _turn;
    if (turn == null) return const [];
    // Audio from here on belongs to no turn.
    _turn = null;
    if (!keepMic) await _closeMic();
    _level.value = 0;
    final last = turn.mel.finish();
    turn.framesIn += last.length;
    turn.pending.addAll(last);
    _drain(turn, flush: true);
    await _pipeline;
    if (identical(_turn, turn)) _turn = null;
    return turn.matcher.results();
  }

  @override
  Future<void> cancel() async {
    _turn = null;
    _level.value = 0;
    await _closeMic();
  }

  Future<void> _closeMic() async {
    final sub = _micSub;
    _micSub = null;
    if (sub == null) return;
    await _recorder.stop();
    await sub.cancel();
  }

  void _onAudio(_Turn turn, Uint8List bytes) {
    var data = bytes;
    if (turn.oddByte != null) {
      data = Uint8List(bytes.length + 1)
        ..[0] = turn.oddByte!
        ..setRange(1, bytes.length + 1, bytes);
      turn.oddByte = null;
    }
    final count = data.length ~/ 2;
    if (data.length.isOdd) turn.oddByte = data.last;
    final view = ByteData.sublistView(data);
    final samples = Float32List(count);
    var energy = 0.0;
    for (var i = 0; i < count; i++) {
      final s = view.getInt16(i * 2, Endian.little) / 32768.0;
      samples[i] = s;
      energy += s * s;
    }
    final heardAt = clock.now();
    if (count > 0 &&
        energy / count >= _voiceLevel * _voiceLevel &&
        heardAt.difference(turn.startedAt) >= _echoGrace) {
      turn.lastVoice = heardAt;
    }
    if (count > 0) {
      // Rises at once with the voice, falls back gently between words.
      final now = (math.sqrt(energy / count) / _fullLevel).clamp(0.0, 1.0);
      _level.value = math.max(now, _level.value * 0.8);
    }
    final frames = turn.mel.addSamples(samples);
    turn.framesIn += frames.length;
    turn.pending.addAll(frames);
    _drain(turn, flush: false);
  }

  /// Packs full chunks of frames (or, on [flush], the last partial one) and
  /// queues them for the recogniser, one at a time and in order.
  void _drain(_Turn turn, {required bool flush}) {
    const n = StreamingAsrEngine.chunkFrames;
    while (turn.pending.length >= n || (flush && turn.pending.isNotEmpty)) {
      final take = turn.pending.length >= n ? n : turn.pending.length;
      final chunk = packChunk(
        turn.pending.sublist(0, take),
        _assets!.cmvnMean,
        _assets!.cmvnStd,
      );
      turn.pending.removeRange(0, take);
      turn.framesOut += take;
      final endFrame = turn.framesOut;
      _pipeline = _pipeline.then(
        (_) => _recognise(turn, chunk, take, endFrame),
      );
    }
  }

  /// [endFrame] is the count of frames through this chunk's last, so a
  /// chunk wholly before a [rematch] is told apart from one after it.
  Future<void> _recognise(
    _Turn turn,
    Float32List chunk,
    int validFrames,
    int endFrame,
  ) async {
    final engine = _engine;
    if (engine == null || _disposed || !identical(_turn, turn)) return;
    try {
      final ids = await engine.step(chunk, validFrames);
      if (_disposed || !identical(_turn, turn)) return;
      final changed = turn.decoder.addFrames(ids);
      final letters = hifzLetters(turn.decoder.text);
      if (endFrame <= turn.cutoffFrame) {
        // Heard before the last [rematch]: not part of what is matched now.
        turn.letterOffset = letters.length;
        return;
      }
      if (changed) {
        turn.matcher.update(letters.substring(turn.letterOffset));
        turn.onUpdate(turn.matcher.results());
      }
    } catch (e) {
      debugPrint('Hifz: recognition step failed: $e');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _level.dispose();
    _turn = null;
    unawaited(_micSub?.cancel());
    _micSub = null;
    unawaited(_recorderInstance?.dispose());
    // Let a step still in flight finish before freeing the native session.
    final engine = _engine;
    _engine = null;
    unawaited(_pipeline.whenComplete(() => engine?.dispose()));
  }
}

class _Turn {
  final LogMelExtractor mel;
  final CtcDecoder decoder;

  /// Replaced by [OnDeviceEar.rematch].
  RecitationMatcher matcher;
  final void Function(List<HifzWordResult>) onUpdate;
  final List<Float32List> pending = [];
  int? oddByte; // a PCM16 sample split across two mic buffers
  DateTime? lastVoice;
  final DateTime startedAt = clock.now();

  /// Log-mel frames made from the mic so far, and packed for the recogniser.
  int framesIn = 0;
  int framesOut = 0;

  /// Since the last [OnDeviceEar.rematch]: frames before [cutoffFrame] are
  /// not matched, and the matcher reads the recognised letters from
  /// [letterOffset] on.
  int cutoffFrame = 0;
  int letterOffset = 0;

  _Turn({
    required this.mel,
    required this.decoder,
    required this.matcher,
    required this.onUpdate,
  });
}

/// Normalises log-mel frames with the fixed CMVN and lays them out
/// channel-major ([LogMelExtractor.nMels] × [StreamingAsrEngine.chunkFrames]),
/// zero-padding a short final chunk — the recogniser's input layout.
Float32List packChunk(
  List<Float32List> frames,
  Float32List mean,
  Float32List std,
) {
  const n = StreamingAsrEngine.chunkFrames;
  final out = Float32List(LogMelExtractor.nMels * n);
  for (var t = 0; t < frames.length; t++) {
    final f = frames[t];
    for (var c = 0; c < LogMelExtractor.nMels; c++) {
      out[c * n + t] = (f[c] - mean[c]) / (std[c] + 1e-5);
    }
  }
  return out;
}
