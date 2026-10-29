// Fakes shared by the Macalin lesson tests: a teacher that "recites" for three
// seconds, an ear whose reader is scripted, and a tiny two-Surah Quran.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/hifz/data/hifz_block_repository.dart';
import 'package:quran_app/features/hifz/data/hifz_ear.dart';
import 'package:quran_app/features/hifz/data/hifz_teacher.dart';
import 'package:quran_app/features/hifz/domain/hifz_word.dart';

String _p(AyahPosition a) => '${a.surah}:${a.ayah}';

class FakeTeacher implements HifzTeacher {
  final log = <String>[];
  Timer? _playing;

  /// How long the teacher takes to recite an ayah.
  static const length = Duration(seconds: 3);

  @override
  Future<void> prepare(AyahPosition first, AyahPosition last) async =>
      log.add('prepare ${_p(first)}-${_p(last)}');

  @override
  Future<void> recite(
    AyahPosition ayah, {
    required void Function(Duration) onEnded,
  }) async {
    log.add('recite ${_p(ayah)}');
    _playing = Timer(length, () => onEnded(length));
  }

  @override
  Future<void> stop() async {
    _playing?.cancel();
    log.add('stop');
  }

  List<String> get recited => [
    for (final e in log)
      if (e.startsWith('recite ')) e.substring(7),
  ];
}

/// How the reader does on one turn: every word right, only the first (the
/// rest never reached), every word but the first only close, or nothing —
/// or (Tasmee') the first word wrong, or the second skipped with the rest
/// right.
enum Try { good, bad, close, silent, firstWrong, skipSecond }

class FakeEar implements HifzEar {
  bool permission = true;
  HifzEarError? prepareError;
  final List<Try> script;
  Try fallback;
  int turns = 0;

  /// The `keepMic` of each [finish], in order.
  final finishes = <bool>[];

  /// Times matching started over with the mic left open ([rematch]); each
  /// takes the next entry of [script], as a turn does.
  int rematches = 0;
  Timer? _speaking;
  void Function(List<HifzWordResult>)? _onUpdate;
  List<HifzWordResult> _last = const [];
  DateTime? _lastVoice;

  /// How long opening the mic takes (the real one waits on the platform).
  Duration startDelay = Duration.zero;

  FakeEar({this.script = const [], this.fallback = Try.good});

  @override
  void warmUp() {}

  @override
  Future<void> prepare({
    void Function(double)? onDownload,
    VoidCallback? onLoading,
  }) async {
    if (prepareError != null) throw HifzEarException(prepareError!);
    onDownload?.call(0.5);
    onLoading?.call();
  }

  @override
  Future<bool> requestPermission() async => permission;

  @override
  Future<void> start(
    List<HifzWord> words,
    void Function(List<HifzWordResult>) onUpdate,
  ) async {
    final kind = _next();
    turns++;
    if (startDelay > Duration.zero) await Future<void>.delayed(startDelay);
    _lastVoice = null;
    _onUpdate = onUpdate;
    _speak(words, kind);
  }

  Try _next() {
    final i = turns + rematches;
    return i < script.length ? script[i] : fallback;
  }

  @override
  void rematch(List<HifzWord> words) {
    final onUpdate = _onUpdate;
    if (onUpdate == null) return;
    final kind = _next();
    rematches++;
    _speaking?.cancel();
    _speak(words, kind);
  }

  void _speak(List<HifzWord> words, Try kind) {
    final onUpdate = _onUpdate!;
    _last = [for (final w in words) HifzWordResult(w, HifzWordStatus.pending)];
    if (kind == Try.silent) return;
    // The reader speaks for a second, then the recogniser reports.
    _speaking = Timer(const Duration(seconds: 1), () {
      _lastVoice = clock.now();
      _last = [
        for (var i = 0; i < words.length; i++)
          HifzWordResult(words[i], switch (kind) {
            Try.firstWrong =>
              i == 0 ? HifzWordStatus.wrong : HifzWordStatus.pending,
            Try.skipSecond =>
              i == 1 ? HifzWordStatus.missed : HifzWordStatus.correct,
            _ =>
              kind == Try.good || i == 0
                  ? HifzWordStatus.correct
                  : kind == Try.close
                  ? HifzWordStatus.unclear
                  : HifzWordStatus.pending,
          }),
      ];
      onUpdate(_last);
    });
  }

  @override
  Future<List<HifzWordResult>> finish({bool keepMic = false}) async {
    finishes.add(keepMic);
    _speaking?.cancel();
    _onUpdate = null;
    return _last;
  }

  @override
  Future<void> cancel() async {
    _speaking?.cancel();
    _onUpdate = null;
  }

  @override
  DateTime? get lastVoice => _lastVoice;

  @override
  final ValueNotifier<double> level = ValueNotifier(0);

  @override
  void dispose() {}
}

/// Surah 1 (7 ayahs) and Surah 2 (286), three words per ayah.
class FakeSource implements HifzLessonSource {
  static const counts = {1: 7, 2: 286};

  @override
  List<AyahPosition> between(AyahPosition from, AyahPosition to) => [
    for (var s = from.surah; s <= to.surah; s++)
      for (
        var a = s == from.surah ? from.ayah : 1;
        a <= (s == to.surah ? to.ayah : counts[s]!);
        a++
      )
        AyahPosition(s, a),
  ];

  @override
  AyahPosition? after(AyahPosition pos) {
    if (pos.ayah < counts[pos.surah]!) {
      return AyahPosition(pos.surah, pos.ayah + 1);
    }
    return counts.containsKey(pos.surah + 1)
        ? AyahPosition(pos.surah + 1, 1)
        : null;
  }

  @override
  Future<List<HifzWord>> wordsOf(AyahPosition pos) async => [
    for (var i = 0; i < 3; i++)
      HifzWord(
        index: i,
        display: 'w$i',
        letters: 'ب',
        surah: pos.surah,
        ayah: pos.ayah,
        position: i + 1,
      ),
  ];
}
