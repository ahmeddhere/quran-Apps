import 'dart:math' as math;
import 'dart:typed_data';

/// Streaming 80-bin log-mel features, matching the recognition model's own
/// preprocessing exactly (NeMo `FilterbankFeatures`):
///
///   16 kHz mono · pre-emphasis 0.97 · n_fft 512 · 25 ms periodic Hann window
///   centred in the FFT frame · 10 ms hop · power spectrum · slaney mel
///   filterbank · ln(x + 2^-24) · centre padding by reflection.
///
/// Frames come out the moment enough audio has arrived for them, and the
/// sequence is identical to computing the whole recording at once — the last
/// frames, which need the end of the recording to reflect against, come out
/// of [finish]. `test/hifz/log_mel_extractor_test.dart` checks it against the
/// Python reference.
class LogMelExtractor {
  static const int sampleRate = 16000;
  static const int nFft = 512;
  static const int winLength = 400;
  static const int hop = 160;
  static const int nMels = 80;
  static const int _bins = nFft ~/ 2 + 1;
  static const int _pad = nFft ~/ 2;
  static const double _preemph = 0.97;
  static final double _logGuard = math.pow(2, -24).toDouble();

  /// [nMels] × 257, row-major (the `mel_filterbank.f32` asset).
  final Float32List filterbank;

  final Float64List _window = Float64List(nFft);
  final _Fft _fft = _Fft(nFft);

  /// Pre-emphasised samples, starting at absolute index [_base].
  Float64List _buf = Float64List(16000 * 4);
  int _len = 0;
  int _base = 0;
  int _total = 0;
  double _lastRaw = 0;
  bool _first = true;

  /// The first [_pad] + 1 samples, kept for the start's reflection padding.
  final Float64List _head = Float64List(_pad + 1);
  int _nextFrame = 0;

  final Float64List _frame = Float64List(nFft);
  final Float64List _power = Float64List(_bins);

  LogMelExtractor(this.filterbank) {
    assert(filterbank.length == nMels * _bins);
    const offset = (nFft - winLength) ~/ 2;
    for (var n = 0; n < winLength; n++) {
      _window[offset + n] = 0.5 - 0.5 * math.cos(2 * math.pi * n / winLength);
    }
  }

  /// Adds samples in [-1, 1]; returns every frame now complete, each
  /// [nMels] long.
  List<Float32List> addSamples(Float32List samples) {
    for (final raw in samples) {
      final x = _first ? raw.toDouble() : raw - _preemph * _lastRaw;
      _first = false;
      _lastRaw = raw.toDouble();
      _append(x);
    }
    final out = <Float32List>[];
    // Frame t needs absolute samples up to t*hop + _pad - 1 (its right half).
    while (_nextFrame * hop + _pad <= _total) {
      out.add(_computeFrame(_nextFrame++, finished: false));
    }
    _trim();
    return out;
  }

  /// The remaining frames, using the end of the recording for reflection —
  /// call once, when the recording stops.
  List<Float32List> finish() {
    final out = <Float32List>[];
    if (_total == 0) return out;
    final frames = 1 + _total ~/ hop;
    while (_nextFrame < frames) {
      out.add(_computeFrame(_nextFrame++, finished: true));
    }
    return out;
  }

  void _append(double x) {
    if (_total <= _pad) _head[_total] = x;
    if (_len == _buf.length) {
      final bigger = Float64List(_buf.length * 2)..setRange(0, _len, _buf);
      _buf = bigger;
    }
    _buf[_len++] = x;
    _total++;
  }

  /// Drops samples no future frame can reach.
  void _trim() {
    final keepFrom = _nextFrame * hop - _pad;
    final drop = keepFrom - _base;
    if (drop < 16000) return;
    _buf.setRange(0, _len - drop, _buf, drop);
    _len -= drop;
    _base += drop;
  }

  double _sample(int k, {required bool finished}) {
    // k is an index into the centre-padded signal.
    var a = k - _pad;
    if (a < 0) return _head[-a]; // reflect at the start
    if (finished && a >= _total) a = 2 * (_total - 1) - a; // reflect at the end
    return _buf[a - _base];
  }

  Float32List _computeFrame(int t, {required bool finished}) {
    final start = t * hop;
    for (var n = 0; n < nFft; n++) {
      _frame[n] = _sample(start + n, finished: finished) * _window[n];
    }
    _fft.powerSpectrum(_frame, _power);
    final mel = Float32List(nMels);
    for (var m = 0; m < nMels; m++) {
      var acc = 0.0;
      final row = m * _bins;
      for (var b = 0; b < _bins; b++) {
        final w = filterbank[row + b];
        if (w != 0) acc += w * _power[b];
      }
      mel[m] = math.log(acc + _logGuard);
    }
    return mel;
  }
}

/// In-place radix-2 FFT of a real frame, returning |X[k]|² for k ≤ n/2.
class _Fft {
  final int n;
  final Int32List _rev;
  final Float64List _cos, _sin;
  final Float64List _re, _im;

  _Fft(this.n)
      : _rev = Int32List(n),
        _cos = Float64List(n ~/ 2),
        _sin = Float64List(n ~/ 2),
        _re = Float64List(n),
        _im = Float64List(n) {
    final bits = (math.log(n) / math.ln2).round();
    for (var i = 0; i < n; i++) {
      var r = 0, x = i;
      for (var b = 0; b < bits; b++) {
        r = (r << 1) | (x & 1);
        x >>= 1;
      }
      _rev[i] = r;
    }
    for (var i = 0; i < n ~/ 2; i++) {
      _cos[i] = math.cos(-2 * math.pi * i / n);
      _sin[i] = math.sin(-2 * math.pi * i / n);
    }
  }

  void powerSpectrum(Float64List input, Float64List power) {
    for (var i = 0; i < n; i++) {
      _re[_rev[i]] = input[i];
      _im[_rev[i]] = 0;
    }
    for (var size = 2; size <= n; size <<= 1) {
      final half = size >> 1, step = n ~/ size;
      for (var s = 0; s < n; s += size) {
        for (var k = 0; k < half; k++) {
          final c = _cos[k * step], si = _sin[k * step];
          final a = s + k, b = a + half;
          final tr = _re[b] * c - _im[b] * si;
          final ti = _re[b] * si + _im[b] * c;
          _re[b] = _re[a] - tr;
          _im[b] = _im[a] - ti;
          _re[a] += tr;
          _im[a] += ti;
        }
      }
    }
    for (var k = 0; k < power.length; k++) {
      power[k] = _re[k] * _re[k] + _im[k] * _im[k];
    }
  }
}
