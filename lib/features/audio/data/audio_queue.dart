import 'dart:io';

import 'package:path/path.dart' as p;

import '../../quran/domain/quran_metadata_repository.dart';
import '../../quran/domain/surah.dart';
import '../domain/audio_file_naming.dart';
import '../domain/ayah_position.dart';
import '../domain/local_audio_files.dart';
import '../domain/reciter.dart';
import 'recitation_timings.dart';

/// What to play for one ayah: the local file, and — for a gapless reciter,
/// whose file holds the whole surah — the span of it that is the ayah. Both
/// bounds are null for a per-ayah file, which is the ayah from end to end.
typedef AyahClip = ({String path, Duration? start, Duration? end});

/// Controls ayah-by-ayah playback order over a range of one [reciter]'s
/// already-downloaded EveryAyah/data audio.
///
/// Tracks exactly one position at a time — [currentSurah]/[currentAyah] —
/// and moves it forward or backward one ayah at a time within
/// `[startAyah, endAyah]`. [quranMetadata] supplies each surah's ayah count,
/// the same source of truth [GappedDownloadStrategy] uses to cross surah
/// boundaries, so the two agree on where one surah ends and the next begins.
///
/// This class only ever answers "what ayah, and what local file, is current
/// right now" — it holds no player, timer, or audio session of its own; a
/// presentation-layer playback controller drives an actual player off of it.
class AudioQueue {
  final Reciter reciter;
  final AyahPosition startAyah;
  final AyahPosition endAyah;
  final QuranMetadataRepository quranMetadata;
  final Directory audioDirectory;
  final String extension;

  /// Where each ayah sits in its surah file — consulted only for an
  /// [Reciter.isGapless] [reciter]; without it such a reciter has nothing it
  /// can play.
  final RecitationTimings? timings;

  /// How many times in a row to play one ayah before moving on. 1 means no
  /// repeat; [infiniteRepeat] means the current ayah plays on forever and
  /// the queue never advances past it on its own.
  ///
  /// Not `final`: [setAyahRepeatCount] — the ayah action toolbar's Repeat
  /// picker — changes it mid-session, in place, rather than requiring a
  /// fresh queue the way a different reciter or a different range does.
  int ayahRepeatCount;

  /// How many times to play through `[startAyah, endAyah]` before stopping.
  /// 1 means no repeat. Setting this so the range covers the whole Quran is
  /// how a continuous "loop the Mushaf" playthrough is built: reaching
  /// Surah 114's last ayah with a repeat still remaining loops back to
  /// [startAyah] (Surah 1 Ayah 1), the same way the printed Mushaf itself
  /// cycles from An-Nas back to Al-Fatihah.
  int rangeRepeatCount;

  /// The reader-selected span (the mini player's range button), or null for
  /// none. While set, [playNextAyah] and [playPreviousAyah] stay inside it
  /// instead of `[startAyah, endAyah]`; tafsir reads it too, so one selection
  /// bounds both. Survives a reciter switch via [AudioPlaybackService.switchQueue].
  AyahPosition? rangeFirst;
  AyahPosition? rangeLast;

  AyahPosition get _first => rangeFirst ?? startAyah;
  AyahPosition get _last => rangeLast ?? endAyah;

  /// Limits playback to [first]..[last] and jumps to [first].
  ///
  /// [setRepeat] is how many times to play the whole range ([infiniteRepeat]
  /// for forever).
  void setRange(AyahPosition first, AyahPosition last, {int setRepeat = 1}) {
    rangeFirst = first;
    rangeLast = last;
    rangeRepeatCount = setRepeat;
    playAt(first.surah, first.ayah);
  }

  void clearRange() {
    rangeFirst = null;
    rangeLast = null;
    rangeRepeatCount = 1;
  }

  /// Drops the range when [position] lies outside it: a reader who jumps to
  /// another ayah has made that ayah the selection, and a range left over
  /// from before would pull Play, Next and Previous back to where it was.
  /// A jump inside the range keeps it. Tafsir, which never moves the queue,
  /// calls this for its own jumps; [playAt] does for recitation's.
  void dropRangeUnlessContains(AyahPosition position) {
    final first = rangeFirst;
    final last = rangeLast;
    if (first == null || last == null) return;
    if (_compare(position, first) < 0 || _compare(position, last) > 0) {
      clearRange();
    }
  }

  static int _compare(AyahPosition a, AyahPosition b) =>
      a.surah != b.surah ? a.surah - b.surah : a.ayah - b.ayah;

  /// Tafsir's counterpart of the loop in [playNextAyah]: true when the range
  /// has another pass left, using one up.
  bool takeRangeRepeat() {
    if (rangeFirst == null) return false;
    if (rangeRepeatCount == infiniteRepeat) return true;
    if (_rangeRepeatsRemaining > 1) {
      _rangeRepeatsRemaining--;
      return true;
    }
    return false;
  }

  AyahPosition _current;

  /// The position before the current one, or null before anything has moved.
  /// Only ever used to answer [shouldPlayBismillah] — see there.
  AyahPosition? _previous;

  int _ayahRepeatsRemaining;
  int _rangeRepeatsRemaining;
  bool _outOfBounds = false;

  AudioQueue(
    this.reciter,
    this.startAyah,
    this.endAyah, {
    required this.quranMetadata,
    required this.audioDirectory,
    this.extension = 'mp3',
    this.timings,
    this.ayahRepeatCount = 1,
    this.rangeRepeatCount = 1,
  }) : assert(allowedExtensions.contains(extension)),
       assert(ayahRepeatCount == infiniteRepeat || ayahRepeatCount >= 1),
       assert(rangeRepeatCount >= 1),
       _current = startAyah,
       _ayahRepeatsRemaining = ayahRepeatCount,
       _rangeRepeatsRemaining = rangeRepeatCount;

  /// The sentinel [ayahRepeatCount] takes for "repeat forever" — never a
  /// number of passes to count down, unlike every positive value.
  static const int infiniteRepeat = -1;

  int get currentSurah => _current.surah;
  int get currentAyah => _current.ayah;

  /// True once playback has run past `[startAyah, endAyah]` with no repeat
  /// left to take it back in bounds. [playNextAyah] and [playPreviousAyah]
  /// are no-ops while this is true; [playAt] always clears it, since a
  /// direct jump is a fresh, explicit instruction regardless of where the
  /// queue previously stopped.
  bool get isOutOfBounds => _outOfBounds;

  /// Whether Bismillah should play before the current ayah is heard.
  ///
  /// False while [isOutOfBounds]. False when the current position is the
  /// same one just played — an ayah-repeat pass — even if that ayah is a
  /// surah opener, so Bismillah is heard once per surah entry, not once per
  /// repeat. False for Surah 1 specifically: Surah 1 Ayah 1 *is* the
  /// Bismillah recitation (see [GappedDownloadStrategy]'s own doc comment for
  /// why its download is never duplicated either), so playing a separate
  /// Bismillah clip immediately before it would say the same words twice in a
  /// row. Otherwise, exactly [AudioFileNaming.requiresBasmallah].
  bool get shouldPlayBismillah {
    if (_outOfBounds) return false;
    if (_previous == _current) return false;
    if (currentSurah == 1) return false;
    return AudioFileNaming.requiresBasmallah(currentSurah, currentAyah);
  }

  /// Jumps directly to [surah]/[ayah], resetting any repeat in progress —
  /// the same way tapping a different ayah in the reader would — and
  /// dropping a selected range it lands outside of (see
  /// [dropRangeUnlessContains]).
  void playAt(int surah, int ayah) {
    final position = AyahPosition(surah, ayah);
    dropRangeUnlessContains(position);
    _moveTo(position);
    _ayahRepeatsRemaining = ayahRepeatCount;
    _rangeRepeatsRemaining = rangeRepeatCount;
    _outOfBounds = false;
  }

  /// Changes how many times the current (and every following) ayah repeats
  /// before the queue moves on — what the ayah action toolbar's Repeat
  /// picker calls. [count] is either a positive pass count or
  /// [infiniteRepeat].
  ///
  /// Takes hold from right now: the pass already in progress is replaced by
  /// a fresh [count] passes (or an unending run, for [infiniteRepeat])
  /// rather than carrying over whatever was left of the old count, since a
  /// reader who just changed how many repeats they want plainly means that
  /// count starting now, not folded into the repeat already under way.
  void setAyahRepeatCount(int count) {
    assert(count == infiniteRepeat || count >= 1);
    ayahRepeatCount = count;
    _ayahRepeatsRemaining = count;
  }

  /// Advances by one ayah, honouring [ayahRepeatCount] and
  /// [rangeRepeatCount]. A no-op once [isOutOfBounds].
  void playNextAyah() {
    if (_outOfBounds) return;

    if (ayahRepeatCount == infiniteRepeat) {
      // Re-entering the same ayah, not a genuine move — see [_moveTo]'s
      // Bismillah note. There is no count to run down: this ayah is the
      // queue's position until [setAyahRepeatCount] or [playAt] says
      // otherwise.
      _previous = _current;
      return;
    }

    if (_ayahRepeatsRemaining > 1) {
      _ayahRepeatsRemaining--;
      // Re-entering the same ayah, not a genuine move — see [_moveTo]'s
      // Bismillah note.
      _previous = _current;
      return;
    }

    if (_current == _last) {
      if (rangeRepeatCount == infiniteRepeat || _rangeRepeatsRemaining > 1) {
        if (rangeRepeatCount != infiniteRepeat) _rangeRepeatsRemaining--;
        _ayahRepeatsRemaining = ayahRepeatCount;
        _moveTo(_first);
        return;
      }
      _outOfBounds = true;
      return;
    }

    _ayahRepeatsRemaining = ayahRepeatCount;
    _moveTo(_positionAfter(_current));
  }

  /// Steps back by one ayah, honouring [rangeRepeatCount] symmetrically with
  /// [playNextAyah]. A no-op once [isOutOfBounds].
  void playPreviousAyah() {
    if (_outOfBounds) return;

    if (_current == _first) {
      if (rangeRepeatCount == infiniteRepeat || _rangeRepeatsRemaining > 1) {
        if (rangeRepeatCount != infiniteRepeat) _rangeRepeatsRemaining--;
        _ayahRepeatsRemaining = ayahRepeatCount;
        _moveTo(_last);
        return;
      }
      _outOfBounds = true;
      return;
    }

    _ayahRepeatsRemaining = ayahRepeatCount;
    _moveTo(_positionBefore(_current));
  }

  /// The local path to the current ayah's audio, or null if it has not been
  /// downloaded.
  ///
  /// Tries every extension in [AudioFileNaming]'s `allowedExtensions`, in
  /// order, and returns the first one already on disk — never a network
  /// URL: a file that has already been downloaded is always played from
  /// [audioDirectory], never streamed.
  String? getAudioPath() => clipFor(currentSurah, currentAyah)?.path;

  /// What to play for [surah]/[ayah], or null if it cannot be played yet: its
  /// file is not downloaded, or — for a gapless reciter — there is no timing
  /// for it.
  ///
  /// [withLeadIn] starts a gapless surah's first ayah at the very start of
  /// the file, so the Bismillah the recording opens with is heard — the
  /// gapless counterpart of [shouldPlayBismillah]'s separate clip.
  AyahClip? clipFor(int surah, int ayah, {bool withLeadIn = false}) {
    if (!reciter.isGapless) {
      final path = _existingPathFor(surah, ayah);
      return path == null ? null : (path: path, start: null, end: null);
    }
    final span = timings?.spanOf(reciter.id, surah, ayah);
    if (span == null) return null;
    for (final ext in allowedExtensions) {
      final fileName = AudioFileNaming.surahFileNameFor(surah, ext);
      if (audioFileExists(audioDirectory, fileName)) {
        return (
          path: p.join(audioDirectory.path, fileName),
          start: withLeadIn && ayah == 1 ? Duration.zero : span.start,
          end: span.end,
        );
      }
    }
    // Without the surah file, the ayah may be on disk on its own — cut out of
    // it to the Download amount (see `GappedDownloadStrategy`), so the whole
    // file is the ayah.
    final path = _existingPathFor(surah, ayah);
    return path == null ? null : (path: path, start: null, end: null);
  }

  /// Where a gapless run starting at [surah]/[ayah] can end, in the surah
  /// file's own time — or null when there is no run to make.
  ///
  /// A run is the stretch of the surah file the player can keep sounding
  /// without stopping between ayahs: from [surah]/[ayah] on through every
  /// following ayah of the same surah that [playNextAyah] would move to
  /// anyway. So it needs a [Reciter.isGapless] reciter whose whole surah file
  /// is on disk (ayahs cut out on their own are separate files), no ayah
  /// repeat (a repeat goes back, not on), and a timing for every ayah in it;
  /// it stops at the surah's last ayah or the range's, whichever comes first.
  /// The playback service moves the queue as the run passes each ayah's end.
  Duration? continuousEndFor(int surah, int ayah) {
    final timings = this.timings;
    if (!reciter.isGapless || timings == null || ayahRepeatCount != 1) {
      return null;
    }
    final clip = clipFor(surah, ayah);
    // Bounds are null for an ayah cut out on its own: no surah file to run on.
    if (clip == null || clip.end == null) return null;
    final ayahCount = _surahs.firstWhere((s) => s.number == surah).ayahCount;
    var end = clip.end!;
    for (var next = ayah + 1; next <= ayahCount; next++) {
      if (AyahPosition(surah, next - 1) == _last) break;
      final span = timings.spanOf(reciter.id, surah, next);
      if (span == null) break;
      end = span.end;
    }
    return end;
  }

  /// The local path to the shared Bismillah clip — see
  /// [GappedDownloadStrategy]'s doc comment for why every surah's Bismillah
  /// but Surah 1's own is one shared file — or null if it has not been
  /// downloaded.
  String? getBismillahAudioPath() {
    for (final ext in allowedExtensions) {
      final fileName = 'bismillah.$ext';
      if (audioFileExists(audioDirectory, fileName)) {
        return p.join(audioDirectory.path, fileName);
      }
    }
    return null;
  }

  /// The local path to [surah]/[ayah]'s already-downloaded audio, or null if
  /// it is not on disk — the same lookup [getAudioPath] does, but for an
  /// arbitrary position rather than the queue's current one. What Subac
  /// probes a not-yet-recited ayah's length from.
  String? audioPathFor(int surah, int ayah) => clipFor(surah, ayah)?.path;

  String? _existingPathFor(int surah, int ayah) {
    for (final ext in allowedExtensions) {
      final fileName = AudioFileNaming.fileNameFor(surah, ayah, ext);
      if (audioFileExists(audioDirectory, fileName)) {
        return p.join(audioDirectory.path, fileName);
      }
    }
    return null;
  }

  void _moveTo(AyahPosition position) {
    _previous = _current;
    _current = position;
  }

  List<Surah> get _surahs => quranMetadata.getSurahs();

  /// The ayah immediately after [position] in Mushaf order, crossing into
  /// the next surah's ayah 1 when [position] is a surah's last ayah.
  ///
  /// Only ever called for a [position] known not to be [endAyah] — see the
  /// `_current == endAyah` check in [playNextAyah] — so this never actually
  /// needs to step past Surah 114's last ayah; wrapping there is
  /// [rangeRepeatCount]'s job, not this helper's.
  AyahPosition _positionAfter(AyahPosition position) {
    final surahs = _surahs;
    final index = surahs.indexWhere((s) => s.number == position.surah);
    if (index == -1) {
      throw ArgumentError('unknown surah ${position.surah}');
    }
    final surah = surahs[index];
    if (position.ayah < surah.ayahCount) {
      return AyahPosition(position.surah, position.ayah + 1);
    }
    final nextSurah = surahs[(index + 1) % surahs.length];
    return AyahPosition(nextSurah.number, 1);
  }

  /// The ayah immediately before [position] in Mushaf order — the mirror of
  /// [_positionAfter], with the same "never called at [startAyah]"
  /// guarantee from [playPreviousAyah].
  AyahPosition _positionBefore(AyahPosition position) {
    final surahs = _surahs;
    final index = surahs.indexWhere((s) => s.number == position.surah);
    if (index == -1) {
      throw ArgumentError('unknown surah ${position.surah}');
    }
    if (position.ayah > 1) {
      return AyahPosition(position.surah, position.ayah - 1);
    }
    final previousSurah = surahs[(index - 1 + surahs.length) % surahs.length];
    return AyahPosition(previousSurah.number, previousSurah.ayahCount);
  }
}
