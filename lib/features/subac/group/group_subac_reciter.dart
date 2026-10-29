import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import '../../hifz/data/hifz_block_repository.dart';
import '../../hifz/data/hifz_ear.dart';
import '../../hifz/domain/hifz_lesson.dart';
import '../../hifz/domain/hifz_word.dart';
import '../data/subac_controller.dart';
import '../domain/subac_recall.dart';
import 'group_subac_controller.dart';
import 'group_subac_message.dart';

/// This phone's ear in a group Subac: on its turn it listens to the ayah
/// being recited from memory, exactly as solo Subac does (see
/// [SubacRecall] for the tries and hints), shows every phone the words as
/// they come right ([GroupSubacController.publishWords]), and ends the turn
/// with its grade ([GroupSubacController.finishMyTurn]).
///
/// Should the mic or the speech model not be had, [manual] turns true and
/// the reciter ends each turn by hand instead — a session never waits on
/// the ear. Uses the reader's [ear] without owning it.
class GroupSubacReciter extends ChangeNotifier {
  final GroupSubacController session;
  final HifzEar ear;
  final HifzLessonSource words;

  GroupSubacReciter({
    required this.session,
    required this.ear,
    required this.words,
  }) {
    session.addListener(_onSession);
    _onSession();
  }

  /// The turn being listened to, as `index:memberId`; null off turn.
  String? _turn;

  /// Bumped whenever a turn ends or is dropped, so a late callback from an
  /// earlier one is recognised and ignored.
  int _epoch = 0;

  SubacRecall? _recall;
  Timer? _listenTimer;
  Timer? _endTimer;
  DateTime? _tryStartedAt;
  bool _ready = false;
  bool _disposed = false;

  /// The ear is not to be had: turns end by hand.
  bool get manual => _manual;
  bool _manual = false;

  /// The mic is open on this phone's turn.
  bool get isListening => _listening;
  bool _listening = false;

  /// A try just ended with words to fix; the next opens in a moment.
  bool get isBetweenTries => _betweenTries;
  bool _betweenTries = false;

  /// The current try, 1-based.
  int get recallTry => (_recall?.tries ?? 0) + 1;

  /// How loud the mic hears the reciter, 0..1.
  ValueListenable<double> get voiceLevel => ear.level;

  void _onSession() {
    if (_disposed) return;
    final s = session.state;
    final turn = session.isMyTurn ? '${s!.index}:${s.turnOf}' : null;
    if (turn == _turn) return;
    _turn = turn;
    unawaited(_drop());
    if (turn != null) unawaited(_beginTurn());
  }

  Future<void> _beginTurn() async {
    final epoch = _epoch;
    final ayah = session.currentAyah;
    if (ayah == null) return;
    if (!_manual && !_ready) _ready = await _readyEar();
    if (epoch != _epoch || _disposed) return;
    if (!_ready) {
      _setManual();
      return;
    }
    final list = await words.wordsOf(ayah);
    if (epoch != _epoch || _disposed) return;
    if (list.isEmpty) {
      // Nothing to listen for: this turn is ended by hand.
      _setManual();
      return;
    }
    _recall = SubacRecall(ayah, list);
    await _listen(epoch);
  }

  Future<bool> _readyEar() async {
    try {
      if (!await ear.requestPermission()) return false;
      await ear.prepare();
      return true;
    } catch (e) {
      debugPrint('Group Subac: listening unavailable ($e); turns end by hand');
      return false;
    }
  }

  void _setManual() {
    _manual = true;
    notifyListeners();
  }

  Future<void> _listen(int epoch) async {
    final recall = _recall!;
    recall.beginTry();
    _betweenTries = false;
    _listening = true;
    _publish();
    try {
      await ear.start(recall.words, (results) {
        if (epoch != _epoch) return;
        recall.hear(results);
        _publish();
        if (_endTimer == null && HifzLessonRules.reachedEnd(results)) {
          _endTimer = Timer(SubacController.endGrace, () {
            if (epoch == _epoch) unawaited(finishTry());
          });
        }
      });
    } catch (e) {
      debugPrint('Group Subac: mic failed ($e); turns end by hand');
      _listening = false;
      if (epoch == _epoch) _setManual();
      return;
    }
    if (epoch != _epoch) return;
    _tryStartedAt = clock.now();
    _listenTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (epoch == _epoch) _checkListenEnd();
    });
  }

  /// Ends the try on a pause in the reciter's voice, or when they never
  /// started.
  void _checkListenEnd() {
    if (!_listening || _endTimer != null) return;
    final now = clock.now();
    final lastVoice = ear.lastVoice;
    final started = _tryStartedAt ?? now;
    if ((lastVoice != null &&
            now.difference(lastVoice) >= SubacController.silenceToFinish) ||
        (lastVoice == null &&
            now.difference(started) >= SubacController.noVoiceTimeout)) {
      unawaited(finishTry());
    }
  }

  /// Ends the try now — the reciter's ✓. Either another try follows or the
  /// turn is over and its grade goes to the host.
  Future<void> finishTry() async {
    final recall = _recall;
    if (recall == null || !_listening) return;
    final epoch = _epoch;
    _cancelTimers();
    _listening = false;
    notifyListeners();
    final results = await ear.finish();
    if (epoch != _epoch || _disposed) return;
    final again = recall.endTry(
      results.isEmpty
          ? [
              for (final w in recall.words)
                HifzWordResult(w, HifzWordStatus.pending),
            ]
          : results,
    );
    if (again) {
      _betweenTries = true;
      _publish();
      _listenTimer = Timer(SubacController.betweenTries, () {
        if (epoch == _epoch) unawaited(_listen(epoch));
      });
      return;
    }
    recall.settled = true;
    _publish();
    session.finishMyTurn(recall.grade);
  }

  /// Ends the turn by hand, when the ear is not listening.
  void finishByHand() => session.finishMyTurn(null);

  void _publish() {
    final recall = _recall;
    if (recall != null) {
      session.publishWords([
        for (var i = 0; i < recall.words.length; i++)
          GroupWordMark(
            recall.words[i].position,
            shown: recall.isShown(i),
            status: recall.markOf(i),
          ),
      ]);
    }
    if (!_disposed) notifyListeners();
  }

  void _cancelTimers() {
    _listenTimer?.cancel();
    _listenTimer = null;
    _endTimer?.cancel();
    _endTimer = null;
  }

  /// Drops whatever turn was being listened to.
  Future<void> _drop() async {
    _epoch++;
    _cancelTimers();
    _recall = null;
    _betweenTries = false;
    if (_listening) {
      _listening = false;
      await ear.cancel();
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    session.removeListener(_onSession);
    unawaited(_drop());
    super.dispose();
  }
}
