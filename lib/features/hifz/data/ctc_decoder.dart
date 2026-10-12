/// Greedy CTC decoding of the recogniser's per-frame best tokens into text.
///
/// The previous token is carried across chunks: a letter whose frames
/// straddle two chunks would otherwise be emitted twice.
class CtcDecoder {
  static const int blank = 1024;

  /// SentencePiece pieces by token id; '▁' marks a word start.
  final List<String> vocab;

  final List<int> _ids = [];
  int _prev = -1;
  String? _text;

  CtcDecoder(this.vocab);

  /// Adds one chunk's per-frame argmax ids; returns whether text was added.
  bool addFrames(Iterable<int> frameIds) {
    var added = false;
    for (final t in frameIds) {
      if (t != _prev && t != blank) {
        _ids.add(t);
        added = true;
      }
      _prev = t;
    }
    if (added) _text = null;
    return added;
  }

  String get text => _text ??= _ids
      .map((id) => id >= 0 && id < vocab.length ? vocab[id] : '')
      .join()
      .replaceAll('▁', ' ')
      .trim();

  void reset() {
    _ids.clear();
    _prev = -1;
    _text = null;
  }
}
