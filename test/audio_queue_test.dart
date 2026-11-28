import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/data/audio_queue.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/audio/domain/reciter.dart';
import 'package:quran_app/features/quran/domain/surah.dart';

import 'support/fake_quran_metadata_repository.dart';

Surah _surah(int number, int ayahCount) => Surah(
  number: number,
  arabicName: 'surah $number',
  transliteration: 'Surah $number',
  meaning: 'Surah $number',
  ayahCount: ayahCount,
  revelationType: RevelationType.meccan,
  startPage: 1,
);

const _reciter = Reciter(
  id: 1,
  name: 'Test Reciter',
  baseUrl: 'https://everyayah.com/data/Test_Reciter_128kbps/',
  isGapless: false,
);

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('audio_queue_test');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  // Real surah numbers, a trimmed-down list (mirrors the pattern used for
  // GappedDownloadStrategy's tests): 1, 2 and 3 for ordinary surah-boundary
  // crossings, 9 for the no-Bismillah rule, and 114 — last in the list — for
  // the wrap-around tests.
  final metadata = FakeQuranMetadataRepository([
    _surah(1, 7),
    _surah(2, 5),
    _surah(3, 3),
    _surah(9, 5),
    _surah(114, 6),
  ]);

  AudioQueue queue({
    required AyahPosition start,
    required AyahPosition end,
    int ayahRepeatCount = 1,
    int rangeRepeatCount = 1,
  }) => AudioQueue(
    _reciter,
    start,
    end,
    quranMetadata: metadata,
    audioDirectory: tempDir,
    ayahRepeatCount: ayahRepeatCount,
    rangeRepeatCount: rangeRepeatCount,
  );

  group('playNextAyah', () {
    test('advances within the same surah', () {
      final q = queue(start: AyahPosition(2, 1), end: AyahPosition(2, 5));
      q.playNextAyah();
      expect(q.currentSurah, 2);
      expect(q.currentAyah, 2);
    });

    test('crosses into the next surah\'s first ayah at a surah boundary', () {
      final q = queue(start: AyahPosition(1, 1), end: AyahPosition(9, 5));
      q.playAt(1, 7); // Surah 1's last ayah in the fake catalog.
      q.playNextAyah();
      expect(q.currentSurah, 2);
      expect(q.currentAyah, 1);
    });

    test('wraps from Surah 114 to Surah 1', () {
      final q = queue(start: AyahPosition(114, 6), end: AyahPosition(1, 1));
      q.playNextAyah();
      expect(q.currentSurah, 1);
      expect(q.currentAyah, 1);
    });

    test('is a no-op once out of bounds', () {
      final q = queue(start: AyahPosition(2, 1), end: AyahPosition(2, 1));
      q.playNextAyah(); // already at the (single-ayah) range's end -> out of bounds.
      expect(q.isOutOfBounds, isTrue);
      q.playNextAyah();
      expect(q.currentSurah, 2);
      expect(q.currentAyah, 1);
      expect(q.isOutOfBounds, isTrue);
    });
  });

  group('playPreviousAyah', () {
    test('steps back within the same surah', () {
      final q = queue(start: AyahPosition(2, 1), end: AyahPosition(2, 5));
      q.playAt(2, 3);
      q.playPreviousAyah();
      expect(q.currentSurah, 2);
      expect(q.currentAyah, 2);
    });

    test('crosses back into the previous surah\'s last ayah', () {
      final q = queue(start: AyahPosition(1, 1), end: AyahPosition(9, 5));
      q.playAt(2, 1);
      q.playPreviousAyah();
      expect(q.currentSurah, 1);
      expect(q.currentAyah, 7);
    });

    test('is a no-op once out of bounds', () {
      final q = queue(start: AyahPosition(2, 1), end: AyahPosition(2, 3));
      q.playPreviousAyah(); // already at the range's start -> out of bounds.
      expect(q.isOutOfBounds, isTrue);
      q.playPreviousAyah();
      expect(q.currentSurah, 2);
      expect(q.currentAyah, 1);
      expect(q.isOutOfBounds, isTrue);
    });
  });

  group('playAt', () {
    test('jumps directly to the given surah/ayah', () {
      final q = queue(start: AyahPosition(1, 1), end: AyahPosition(9, 5));
      q.playAt(3, 2);
      expect(q.currentSurah, 3);
      expect(q.currentAyah, 2);
    });

    test('clears out-of-bounds state', () {
      final q = queue(start: AyahPosition(2, 1), end: AyahPosition(2, 1));
      q.playNextAyah();
      expect(q.isOutOfBounds, isTrue);
      q.playAt(3, 1);
      expect(q.isOutOfBounds, isFalse);
    });

    test('resets an in-progress ayah repeat', () {
      final q = queue(
        start: AyahPosition(2, 1),
        end: AyahPosition(2, 5),
        ayahRepeatCount: 2,
      );
      q.playNextAyah(); // consumes one of the two repeats, stays on (2, 1).
      expect(q.currentAyah, 1);

      q.playAt(2, 1); // fresh jump to the same ayah.
      q.playNextAyah(); // should repeat again, not advance straight to (2, 2).
      expect(q.currentAyah, 1);
      q.playNextAyah();
      expect(q.currentAyah, 2);
    });
  });

  group('repeat: ayah', () {
    test('repeats the current ayah ayahRepeatCount times before advancing', () {
      final q = queue(
        start: AyahPosition(2, 1),
        end: AyahPosition(2, 3),
        ayahRepeatCount: 3,
      );
      expect(q.currentAyah, 1);
      q.playNextAyah();
      expect(q.currentAyah, 1);
      q.playNextAyah();
      expect(q.currentAyah, 1);
      q.playNextAyah();
      expect(q.currentAyah, 2);
    });
  });

  group('repeat: infinite', () {
    test('never advances once ayahRepeatCount is infiniteRepeat', () {
      final q = queue(
        start: AyahPosition(2, 1),
        end: AyahPosition(2, 3),
        ayahRepeatCount: AudioQueue.infiniteRepeat,
      );
      for (var i = 0; i < 10; i++) {
        q.playNextAyah();
        expect(q.currentAyah, 1);
        expect(q.isOutOfBounds, isFalse);
      }
    });

    test('does not replay Bismillah on the repeat passes', () {
      final q = queue(
        start: AyahPosition(2, 1),
        end: AyahPosition(2, 3),
        ayahRepeatCount: AudioQueue.infiniteRepeat,
      );
      expect(q.shouldPlayBismillah, isTrue);
      q.playNextAyah();
      expect(q.shouldPlayBismillah, isFalse);
    });
  });

  group('setAyahRepeatCount', () {
    test('changes how many passes playNextAyah repeats before advancing', () {
      final q = queue(start: AyahPosition(2, 1), end: AyahPosition(2, 3));
      q.setAyahRepeatCount(2);
      expect(q.ayahRepeatCount, 2);
      q.playNextAyah();
      expect(q.currentAyah, 1);
      q.playNextAyah();
      expect(q.currentAyah, 2);
    });

    test('resets an in-progress pass to a fresh count', () {
      final q = queue(
        start: AyahPosition(2, 1),
        end: AyahPosition(2, 3),
        ayahRepeatCount: 5,
      );
      q.playNextAyah(); // one of five passes consumed.
      q.setAyahRepeatCount(1);
      q.playNextAyah(); // should advance immediately, not resume the old count.
      expect(q.currentAyah, 2);
    });

    test('switches to repeating forever', () {
      final q = queue(start: AyahPosition(2, 1), end: AyahPosition(2, 3));
      q.setAyahRepeatCount(AudioQueue.infiniteRepeat);
      q.playNextAyah();
      q.playNextAyah();
      expect(q.currentAyah, 1);
    });
  });

  group('repeat: range', () {
    test('repeats the whole range rangeRepeatCount times before stopping', () {
      final q = queue(
        start: AyahPosition(2, 1),
        end: AyahPosition(2, 2),
        rangeRepeatCount: 2,
      );
      expect(q.currentAyah, 1);
      q.playNextAyah();
      expect(q.currentAyah, 2);
      q.playNextAyah(); // end of range, one repeat left -> loops to start.
      expect(q.currentSurah, 2);
      expect(q.currentAyah, 1);
      expect(q.isOutOfBounds, isFalse);
      q.playNextAyah();
      expect(q.currentAyah, 2);
      q.playNextAyah(); // end of range, no repeats left -> out of bounds.
      expect(q.isOutOfBounds, isTrue);
    });
  });

  group('Bismillah', () {
    test('plays when entering a surah opener that requires it', () {
      final q = queue(start: AyahPosition(2, 1), end: AyahPosition(2, 5));
      expect(q.shouldPlayBismillah, isTrue);
    });

    test('does not play for Surah 9\'s opener', () {
      final q = queue(start: AyahPosition(9, 1), end: AyahPosition(9, 5));
      expect(q.shouldPlayBismillah, isFalse);
    });

    test(
      'does not play for Surah 1\'s own opener, which is Bismillah itself',
      () {
        final q = queue(start: AyahPosition(1, 1), end: AyahPosition(1, 7));
        expect(q.shouldPlayBismillah, isFalse);
      },
    );

    test('does not play for a non-opening ayah', () {
      final q = queue(start: AyahPosition(2, 2), end: AyahPosition(2, 5));
      expect(q.shouldPlayBismillah, isFalse);
    });

    test('does not replay when repeating the same ayah', () {
      final q = queue(
        start: AyahPosition(2, 1),
        end: AyahPosition(2, 3),
        ayahRepeatCount: 2,
      );
      expect(q.shouldPlayBismillah, isTrue);
      q.playNextAyah(); // repeat pass, still on (2, 1).
      expect(q.currentAyah, 1);
      expect(q.shouldPlayBismillah, isFalse);
    });

    test('plays again on a genuine move back to a surah opener', () {
      final q = queue(
        start: AyahPosition(2, 1),
        end: AyahPosition(2, 2),
        rangeRepeatCount: 2,
      );
      q.playNextAyah(); // -> (2, 2)
      q.playNextAyah(); // end of range -> loops back to (2, 1), a real move.
      expect(q.currentAyah, 1);
      expect(q.shouldPlayBismillah, isTrue);
    });

    test('is false once out of bounds', () {
      final q = queue(start: AyahPosition(2, 1), end: AyahPosition(2, 1));
      q.playNextAyah();
      expect(q.isOutOfBounds, isTrue);
      expect(q.shouldPlayBismillah, isFalse);
    });
  });

  group('getAudioPath', () {
    test('returns the local path when the file has been downloaded', () {
      File('${tempDir.path}/002001.mp3').writeAsBytesSync([1, 2, 3]);
      final q = queue(start: AyahPosition(2, 1), end: AyahPosition(2, 5));

      final path = q.getAudioPath();
      expect(path, isNotNull);
      expect(File(path!).readAsBytesSync(), [1, 2, 3]);
    });

    test('returns null when the file has not been downloaded', () {
      final q = queue(start: AyahPosition(2, 1), end: AyahPosition(2, 5));
      expect(q.getAudioPath(), isNull);
    });

    test('is never a network URL', () {
      File('${tempDir.path}/002001.mp3').writeAsBytesSync([1]);
      final q = queue(start: AyahPosition(2, 1), end: AyahPosition(2, 5));
      expect(q.getAudioPath(), isNot(startsWith('http')));
    });

    test('follows the current position as it moves', () {
      File('${tempDir.path}/002001.mp3').writeAsBytesSync([1]);
      File('${tempDir.path}/002002.mp3').writeAsBytesSync([2]);
      final q = queue(start: AyahPosition(2, 1), end: AyahPosition(2, 5));

      expect(q.getAudioPath(), endsWith('002001.mp3'));
      q.playNextAyah();
      expect(q.getAudioPath(), endsWith('002002.mp3'));
    });
  });

  group('getBismillahAudioPath', () {
    test('returns the local path when the shared Bismillah file exists', () {
      File('${tempDir.path}/bismillah.mp3').writeAsBytesSync([9]);
      final q = queue(start: AyahPosition(2, 1), end: AyahPosition(2, 5));
      expect(q.getBismillahAudioPath(), endsWith('bismillah.mp3'));
    });

    test('returns null when it has not been downloaded', () {
      final q = queue(start: AyahPosition(2, 1), end: AyahPosition(2, 5));
      expect(q.getBismillahAudioPath(), isNull);
    });
  });

  group('selected range', () {
    final whole = (start: AyahPosition(1, 1), end: AyahPosition(114, 6));

    test('single ayah: plays it once, then goes out of bounds', () {
      final q = queue(start: whole.start, end: whole.end);
      q.setRange(AyahPosition(2, 3), AyahPosition(2, 3));
      expect((q.currentSurah, q.currentAyah), (2, 3));
      q.playNextAyah();
      expect(q.isOutOfBounds, isTrue);
    });

    test('multiple ayahs: starts at first, stops after last', () {
      final q = queue(start: whole.start, end: whole.end);
      q.setRange(AyahPosition(1, 6), AyahPosition(2, 2));
      final heard = <(int, int)>[(q.currentSurah, q.currentAyah)];
      while (true) {
        q.playNextAyah();
        if (q.isOutOfBounds) break;
        heard.add((q.currentSurah, q.currentAyah));
      }
      expect(heard, [(1, 6), (1, 7), (2, 1), (2, 2)]);
    });

    test('previous at the first ayah does not leave the range', () {
      final q = queue(start: whole.start, end: whole.end);
      q.setRange(AyahPosition(2, 2), AyahPosition(2, 4));
      q.playPreviousAyah();
      expect(q.isOutOfBounds, isTrue);
    });

    test('set repeat plays the range twice; infinite never ends', () {
      final q = queue(start: whole.start, end: whole.end);
      q.setRange(AyahPosition(2, 1), AyahPosition(2, 2), setRepeat: 2);
      final heard = <int>[q.currentAyah];
      while (true) {
        q.playNextAyah();
        if (q.isOutOfBounds) break;
        heard.add(q.currentAyah);
      }
      expect(heard, [1, 2, 1, 2]);

      q.setRange(
        AyahPosition(2, 1),
        AyahPosition(2, 2),
        setRepeat: AudioQueue.infiniteRepeat,
      );
      for (var i = 0; i < 20; i++) {
        q.playNextAyah();
      }
      expect(q.isOutOfBounds, isFalse);
      q.clearRange();
      expect(q.rangeRepeatCount, 1);
    });

    test('full range, and clearing the range restores the old bounds', () {
      final q = queue(start: AyahPosition(2, 1), end: AyahPosition(2, 2));
      q.setRange(AyahPosition(2, 1), AyahPosition(2, 5));
      q.playAt(2, 2);
      q.playNextAyah();
      expect(q.currentAyah, 3);
      q.clearRange();
      q.playAt(2, 2);
      q.playNextAyah();
      expect(q.isOutOfBounds, isTrue);
    });

    test('a jump inside the range keeps it', () {
      final q = queue(start: whole.start, end: whole.end);
      q.setRange(AyahPosition(2, 1), AyahPosition(2, 3));
      q.playAt(2, 2);
      expect(q.rangeFirst, AyahPosition(2, 1));
      expect(q.rangeLast, AyahPosition(2, 3));
      q.playNextAyah();
      q.playNextAyah();
      expect(q.isOutOfBounds, isTrue);
    });

    test('a jump outside the range drops it, never returning to it', () {
      final q = queue(start: whole.start, end: whole.end);
      q.setRange(AyahPosition(2, 1), AyahPosition(2, 2), setRepeat: 3);
      q.playAt(3, 1);
      expect(q.rangeFirst, isNull);
      expect(q.rangeLast, isNull);
      expect(q.rangeRepeatCount, 1);
      q.playPreviousAyah();
      expect((q.currentSurah, q.currentAyah), (2, 5));
    });
  });
}
