// The "your turn" du-du is made in code: check it is a well-formed WAV of two
// beeps with a silence between.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/platform/turn_cue_player.dart';

void main() {
  test('the cue is a PCM WAV: two beeps with a gap between', () {
    final bytes = TurnCuePlayer.wavBytes();
    final data = ByteData.sublistView(bytes);
    String text(int at) => String.fromCharCodes(bytes.sublist(at, at + 4));
    expect(text(0), 'RIFF');
    expect(text(8), 'WAVE');
    expect(text(36), 'data');
    expect(data.getUint32(4, Endian.little), bytes.length - 8);
    expect(data.getUint32(40, Endian.little), bytes.length - 44);

    int sample(int i) => data.getInt16(44 + i * 2, Endian.little);
    const rate = 22050;
    final beep = rate * 110 ~/ 1000;
    final gap = rate * 90 ~/ 1000;
    int peak(int from, int to) {
      var m = 0;
      for (var i = from; i < to; i++) {
        m = sample(i).abs() > m ? sample(i).abs() : m;
      }
      return m;
    }

    expect(peak(0, beep), greaterThan(10000), reason: 'first beep');
    expect(peak(beep, beep + gap), 0, reason: 'silence between');
    expect(peak(beep + gap, beep * 2 + gap), greaterThan(10000));
  });
}
