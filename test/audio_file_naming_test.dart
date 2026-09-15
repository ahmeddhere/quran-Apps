import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/domain/audio_file_naming.dart';

void main() {
  group('fileNameFor', () {
    test('pads surah and ayah to three digits each', () {
      expect(AudioFileNaming.fileNameFor(1, 1, 'mp3'), '001001.mp3');
      expect(AudioFileNaming.fileNameFor(2, 1, 'mp3'), '002001.mp3');
      expect(AudioFileNaming.fileNameFor(1, 2, 'mp3'), '001002.mp3');
      expect(AudioFileNaming.fileNameFor(114, 6, 'mp3'), '114006.mp3');
    });

    test('uses the given extension verbatim', () {
      expect(AudioFileNaming.fileNameFor(1, 1, 'ogg'), '001001.ogg');
    });
  });

  group('requiresBasmallah', () {
    test('is true for the first ayah of a normal surah', () {
      expect(AudioFileNaming.requiresBasmallah(2, 1), isTrue);
      expect(AudioFileNaming.requiresBasmallah(1, 1), isTrue);
    });

    test('is false for any ayah after the first', () {
      expect(AudioFileNaming.requiresBasmallah(1, 5), isFalse);
      expect(AudioFileNaming.requiresBasmallah(2, 2), isFalse);
    });

    test('is false for Surah 9, which has no Bismillah', () {
      expect(AudioFileNaming.requiresBasmallah(9, 1), isFalse);
    });

    test('repeating the same opening ayah answers the same way every time', () {
      expect(AudioFileNaming.requiresBasmallah(2, 1), isTrue);
      expect(AudioFileNaming.requiresBasmallah(2, 1), isTrue);
      expect(AudioFileNaming.requiresBasmallah(9, 1), isFalse);
      expect(AudioFileNaming.requiresBasmallah(9, 1), isFalse);
    });
  });

  group('requiresIstiadhah', () {
    test('is true for Surah 9\'s opening ayah, in place of Bismillah', () {
      expect(AudioFileNaming.requiresIstiadhah(9, 1), isTrue);
    });

    test(
      'is false for a normal surah opening, which uses Bismillah instead',
      () {
        expect(AudioFileNaming.requiresIstiadhah(2, 1), isFalse);
      },
    );

    test('is false for any ayah after the first', () {
      expect(AudioFileNaming.requiresIstiadhah(9, 2), isFalse);
    });
  });

  group('allowedExtensions', () {
    test('contains mp3, the format EveryAyah/data serves', () {
      expect(allowedExtensions, contains('mp3'));
    });
  });
}
