// [Mp3Layout] — where a constant-bitrate MP3's audio starts and how many
// bytes a millisecond of it takes, so a gapless reciter's surah file can be
// fetched an ayah at a time by HTTP range.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/data/mp3_layout.dart';

/// An ID3v2 tag of [tagBody] bytes, then one 128 kbps / 44.1 kHz MPEG-1
/// Layer III frame (417 bytes) whose side info is followed by [frameTag]
/// ("Info", "Xing", or nothing for a plain audio frame).
Uint8List _head({int tagBody = 100, String? frameTag}) {
  final bytes = <int>[
    ...'ID3'.codeUnits, 4, 0, 0, //
    0, 0, 0, tagBody, // syncsafe size
    ...List.filled(tagBody, 0),
  ];
  final frame = List<int>.filled(417, 0);
  frame.setAll(0, [0xFF, 0xFB, 0x90, 0x44]); // joint stereo, no padding
  if (frameTag != null) frame.setAll(4 + 32, frameTag.codeUnits);
  return Uint8List.fromList([...bytes, ...frame, ...List.filled(64, 0)]);
}

void main() {
  test('skips the ID3 tag and a CBR Info frame', () {
    final layout = Mp3Layout.parse(_head(frameTag: 'Info'))!;

    expect(layout.audioStart, 10 + 100 + 417);
    expect(layout.bytesPerMs, 16);
  });

  test('a file with no Info frame starts at its first frame', () {
    final layout = Mp3Layout.parse(_head())!;

    expect(layout.audioStart, 110);
  });

  test('maps a time span to the bytes that hold it', () {
    final layout = Mp3Layout.parse(_head(frameTag: 'Info'))!;

    expect(layout.byteRange(1000, 2500), (527 + 16000, 527 + 40000 - 1));
    // A span from 0 starts with the audio itself: what comes before the
    // first ayah (the Isti'adha, the Basmala) is kept.
    expect(layout.byteRange(0, 1000).$1, 527);
  });

  test('a VBR (Xing) file cannot be cut by time', () {
    expect(Mp3Layout.parse(_head(frameTag: 'Xing')), isNull);
  });

  test('something that is not an MPEG-1 Layer III stream is refused', () {
    expect(Mp3Layout.parse(Uint8List.fromList(List.filled(600, 0))), isNull);
  });
}
