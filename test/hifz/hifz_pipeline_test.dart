// Checks the Dart Hifz pipeline against the Python reference in the quran-Asr
// folder (fixtures exported by tools/export_flutter_assets.py there). The ONNX
// model itself is not run here — it needs the native runtime on a device.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/hifz/data/ctc_decoder.dart';
import 'package:quran_app/features/hifz/data/hifz_assets.dart';
import 'package:quran_app/features/hifz/data/hifz_block_repository.dart';
import 'package:quran_app/features/hifz/data/log_mel_extractor.dart';
import 'package:quran_app/features/hifz/domain/hifz_word.dart';
import 'package:quran_app/features/hifz/domain/recitation_matcher.dart';

const _fx = 'test/hifz/fixtures';

Float32List _f32(String path) =>
    float32FromLittleEndian(ByteData.sublistView(File(path).readAsBytesSync()));

dynamic _json(String path) => jsonDecode(File(path).readAsStringSync());

List<String> _vocab() =>
    (_json('assets/hifz/vocab.json') as List<dynamic>).cast<String>();

const _statusNames = {
  'correct': HifzWordStatus.correct,
  'unclear': HifzWordStatus.unclear,
  'wrong': HifzWordStatus.wrong,
  'missed': HifzWordStatus.missed,
  'current': HifzWordStatus.current,
  'pending': HifzWordStatus.pending,
  'skipped_optional': HifzWordStatus.skippedOptional,
};

List<HifzWord> _block(Map<String, dynamic> blocks, String key) {
  final words = (blocks[key] as List<dynamic>).cast<Map<String, dynamic>>();
  final surah = words.first['surah'] as int;
  final byAyah = <int, List<String>>{};
  for (final w in words) {
    byAyah.putIfAbsent(w['ayah'] as int, () => []).add(w['display'] as String);
  }
  return HifzBlockRepository.wordsFromRows(surah, [
    for (final e in byAyah.entries) (e.key, e.value.join(' ')),
  ]);
}

void main() {
  test('log-mel matches the Python reference, fed in uneven pieces', () {
    final audio = _f32('$_fx/audio_001002.f32');
    final expected = _f32('$_fx/mel_001002.f32');
    final meta = _json('$_fx/mel_meta.json') as Map<String, dynamic>;
    final mel = LogMelExtractor(_f32('assets/hifz/mel_filterbank.f32'));

    final frames = <Float32List>[];
    var pos = 0, piece = 0;
    const sizes = [1, 799, 1600, 3333, 160, 4096];
    while (pos < audio.length) {
      final n = math.min(sizes[piece++ % sizes.length], audio.length - pos);
      frames.addAll(
        mel.addSamples(Float32List.sublistView(audio, pos, pos + n)),
      );
      pos += n;
    }
    frames.addAll(mel.finish());

    expect(frames.length, meta['frames']);
    var maxDiff = 0.0;
    for (var t = 0; t < frames.length; t++) {
      for (var c = 0; c < LogMelExtractor.nMels; c++) {
        maxDiff = math.max(
          maxDiff,
          (frames[t][c] - expected[t * 80 + c]).abs(),
        );
      }
    }
    // Python computes partly in float32; this is float64 throughout.
    expect(maxDiff, lessThan(1e-2), reason: 'max |Δ log-mel| = $maxDiff');
  });

  test('CTC decoding reproduces the reference transcripts', () {
    final vocab = _vocab();
    for (final c
        in (_json('$_fx/ctc_cases.json') as List<dynamic>)
            .cast<Map<String, dynamic>>()) {
      final decoder = CtcDecoder(vocab);
      for (final chunk in c['chunks'] as List<dynamic>) {
        decoder.addFrames((chunk as List<dynamic>).cast<int>());
      }
      expect(decoder.text, c['text'], reason: c['clip'] as String);
    }
  });

  group('recitation matcher', () {
    final data = _json('$_fx/matcher_cases.json') as Map<String, dynamic>;
    final blocks = data['blocks'] as Map<String, dynamic>;

    test('basmala of ayah 1 is detected as optional', () {
      for (final key in blocks.keys) {
        final words = _block(blocks, key);
        final c = (data['cases'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .firstWhere((c) => c['block'] == key);
        expect(
          words.map((w) => w.optional).toList(),
          c['optional'],
          reason: key,
        );
      }
    });

    for (final c
        in (data['cases'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      test('${c['block']}: "${c['asr']}"', () {
        final matcher = RecitationMatcher(_block(blocks, c['block'] as String))
          ..update(c['asr'] as String);
        expect(matcher.results().map((r) => r.status).toList(), [
          for (final s in c['statuses'] as List<dynamic>) _statusNames[s],
        ]);
      });
    }

    test('a long block slides its window without losing words', () {
      final words = _block(blocks, '2:255');
      final full = words.map((w) => w.display).join(' ');
      final matcher = RecitationMatcher(words, windowWords: 10);
      // Fed a few letters at a time, as the recogniser streams it.
      final letters = hifzLetters(full);
      for (var i = 0; i < full.length; i += 7) {
        matcher.update(full.substring(0, math.min(full.length, i + 7)));
      }
      final statuses = matcher.results().map((r) => r.status).toList();
      expect(statuses.length, words.length);
      expect(
        statuses.every((s) => s == HifzWordStatus.correct),
        isTrue,
        reason: '$statuses (${letters.length} letters)',
      );
    });

    test('a skipped word is flagged after the window has slid past it', () {
      final words = _block(blocks, '2:255');
      final spoken = [
        for (var k = 0; k < words.length; k++)
          if (k != 30) words[k].display,
      ].join(' ');
      final matcher = RecitationMatcher(words, windowWords: 10)..update(spoken);
      final statuses = matcher.results().map((r) => r.status).toList();
      expect(statuses[30], HifzWordStatus.missed, reason: '$statuses');
      expect(
        statuses.where((s) => s == HifzWordStatus.correct).length,
        words.length - 1,
      );
    });
  });
}
