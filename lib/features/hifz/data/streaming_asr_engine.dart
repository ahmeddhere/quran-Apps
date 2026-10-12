import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:onnxruntime/onnxruntime.dart';

/// The cache-aware streaming recogniser (Muno459/fastconformer-quran-streaming,
/// INT8 ONNX) running on the device.
///
/// Each [step] takes one chunk of normalised log-mel frames and returns the
/// best token per output frame. The model's attention and convolution caches
/// are carried from one step to the next as native tensors: the outputs of a
/// step are handed straight back in as the inputs of the next, so the 2.4 MB
/// cache never crosses into Dart.
///
/// Inference runs on the session's own background isolate (`runAsync`), so
/// the UI keeps animating while a chunk is being recognised.
class StreamingAsrEngine {
  static const int melBins = 80;
  static const int chunkFrames = 112; // ≈ 1.12 s of audio per step
  static const int _layers = 17;
  static const int _dModel = 512;
  static const int _leftCache = 70;
  static const int _timeCache = 8;
  static const int vocabSize = 1025;

  static const List<String> _outputNames = [
    'logprobs',
    'cache_last_channel_next',
    'cache_last_time_next',
    'cache_last_channel_next_len',
  ];

  static bool _envReady = false;

  final OrtSession _session;
  final OrtRunOptions _runOptions = OrtRunOptions();
  OrtValue? _cacheChannel;
  OrtValue? _cacheTime;
  OrtValue? _cacheLen;

  StreamingAsrEngine._(this._session);

  /// Loads the model file on this isolate. Throws if it cannot be opened.
  /// Blocks for as long as loading takes — over 12 s on a budget phone —
  /// so the app uses [openInBackground]; this is for tests and tools.
  static StreamingAsrEngine open(
    File modelFile, {
    GraphOptimizationLevel level = GraphOptimizationLevel.ortEnableAll,
  }) {
    _ensureEnv();
    return StreamingAsrEngine._(
      OrtSession.fromAddress(_createSession(modelFile.path, level)),
    )..reset();
  }

  /// Loads the model file on a background isolate, so the UI keeps running
  /// while ONNX Runtime reads and optimises the graph. The session is native
  /// and process-wide (as is the runtime's environment, which every isolate
  /// shares), so this isolate takes it over by its address.
  static Future<StreamingAsrEngine> openInBackground(
    File modelFile, {
    GraphOptimizationLevel level = GraphOptimizationLevel.ortEnableAll,
  }) async {
    _ensureEnv();
    final path = modelFile.path;
    final address = await Isolate.run(() {
      _ensureEnv();
      return _createSession(path, level);
    }, debugName: 'HifzModelLoader');
    return StreamingAsrEngine._(OrtSession.fromAddress(address))..reset();
  }

  static void _ensureEnv() {
    if (_envReady) return;
    OrtEnv.instance.init();
    _envReady = true;
  }

  static int _createSession(String path, GraphOptimizationLevel level) {
    final options = OrtSessionOptions()
      ..setIntraOpNumThreads(Platform.numberOfProcessors >= 4 ? 4 : 2)
      ..setSessionGraphOptimizationLevel(level);
    final session = OrtSession.fromFile(File(path), options);
    options.release();
    return session.address;
  }

  /// Back to the start of a recitation: zeroed caches.
  void reset() {
    _releaseCaches();
    _cacheChannel = OrtValueTensor.createTensorWithDataList(
      Float32List(_layers * _leftCache * _dModel),
      [1, _layers, _leftCache, _dModel],
    );
    _cacheTime = OrtValueTensor.createTensorWithDataList(
      Float32List(_layers * _dModel * _timeCache),
      [1, _layers, _dModel, _timeCache],
    );
    _cacheLen = OrtValueTensor.createTensorWithDataList(Int64List(1), [1]);
  }

  /// Runs one chunk. [features] is channel-major ([melBins] × [chunkFrames]),
  /// already normalised; [validFrames] ≤ [chunkFrames] are real (the rest is
  /// zero padding at the end of a recording).
  Future<List<int>> step(Float32List features, int validFrames) async {
    final signal = OrtValueTensor.createTensorWithDataList(
      features,
      [1, melBins, chunkFrames],
    );
    final length = OrtValueTensor.createTensorWithDataList(
      Int64List.fromList([validFrames]),
      [1],
    );
    final outputs = await _session.runAsync(
      _runOptions,
      {
        'audio_signal': signal,
        'length': length,
        'cache_last_channel': _cacheChannel!,
        'cache_last_time': _cacheTime!,
        'cache_last_channel_len': _cacheLen!,
      },
      _outputNames,
    );
    signal.release();
    length.release();
    if (outputs == null || outputs.length != _outputNames.length) {
      throw StateError('Recogniser returned no output');
    }

    _releaseCaches();
    _cacheChannel = outputs[1];
    _cacheTime = outputs[2];
    _cacheLen = outputs[3];

    final logprobs = outputs[0]!;
    final value = logprobs.value as List<dynamic>; // [1][T][1025]
    logprobs.release();
    final frames = value.first as List<dynamic>;
    return [
      for (final frame in frames) _argmax(frame as List<dynamic>),
    ];
  }

  static int _argmax(List<dynamic> row) {
    var best = 0;
    var bestValue = (row[0] as num).toDouble();
    for (var i = 1; i < row.length; i++) {
      final v = (row[i] as num).toDouble();
      if (v > bestValue) {
        bestValue = v;
        best = i;
      }
    }
    return best;
  }

  void _releaseCaches() {
    _cacheChannel?.release();
    _cacheTime?.release();
    _cacheLen?.release();
    _cacheChannel = _cacheTime = _cacheLen = null;
  }

  void dispose() {
    _releaseCaches();
    _runOptions.release();
    _session.release();
  }
}
