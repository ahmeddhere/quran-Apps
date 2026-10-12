// The Hifz speech pipeline on a real phone: the downloaded INT8 model run by
// the bundled ONNX runtime, fed real recitations (EveryAyah, Alafasy) through
// the same Dart log-mel → CMVN → streaming chunks → CTC → matcher path a
// lesson uses. Checks every word is recognised and reports the speed.
//
//   flutter test integration_test/hifz_on_device_test.dart -d <device id>
//
// Downloads the 132 MB model on first run if the app has not already.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:quran_app/features/hifz/data/ctc_decoder.dart';
import 'package:quran_app/features/hifz/data/hifz_assets.dart';
import 'package:quran_app/features/hifz/data/hifz_block_repository.dart';
import 'package:quran_app/features/hifz/data/hifz_ear.dart';
import 'package:quran_app/features/hifz/data/hifz_model_store.dart';
import 'package:quran_app/features/hifz/data/log_mel_extractor.dart';
import 'package:quran_app/features/hifz/data/streaming_asr_engine.dart';
import 'package:quran_app/features/hifz/domain/hifz_word.dart';
import 'package:quran_app/features/hifz/domain/recitation_matcher.dart';

import 'hifz_test_audio.dart';

Float32List _samples(String base64Pcm16) {
  final bytes = base64Decode(base64Pcm16);
  final view = ByteData.sublistView(bytes);
  return Float32List.fromList([
    for (var i = 0; i < bytes.length ~/ 2; i++) view.getInt16(i * 2, Endian.little) / 32768.0,
  ]);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late HifzAssets assets;
  late StreamingAsrEngine engine;
  late int openMs;
  late int longestUiGapMs;

  setUpAll(() async {
    assets = await HifzAssets.load();
    final store = HifzModelStore();
    if (!await store.isInstalled()) {
      debugPrint('HIFZ-TEST downloading model…');
      final watch = Stopwatch()..start();
      await store.download();
      debugPrint('HIFZ-TEST model downloaded in ${watch.elapsed.inSeconds} s');
    }
    // Load it the way the app does — on a background isolate — while a
    // 16 ms ticker on this (the UI) isolate records the longest it stalls.
    final watch = Stopwatch()..start();
    final ticks = Stopwatch()..start();
    var longest = 0;
    final ticker = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (ticks.elapsedMilliseconds > longest) longest = ticks.elapsedMilliseconds;
      ticks.reset();
    });
    engine = await StreamingAsrEngine.openInBackground(await store.modelFile());
    ticker.cancel();
    openMs = watch.elapsedMilliseconds;
    longestUiGapMs = longest;
    debugPrint('HIFZ-TEST model opened in $openMs ms in the background; '
        'longest UI stall meanwhile $longestUiGapMs ms');
  });

  tearDownAll(() => engine.dispose());

  /// Streams [audio] in 100 ms mic-sized pieces, as a lesson does.
  Future<(String, List<int>)> recognise(Float32List audio) async {
    engine.reset();
    final mel = LogMelExtractor(assets.filterbank);
    final decoder = CtcDecoder(assets.vocab);
    final pending = <Float32List>[];
    final stepMs = <int>[];
    Future<void> drain({required bool flush}) async {
      const n = StreamingAsrEngine.chunkFrames;
      while (pending.length >= n || (flush && pending.isNotEmpty)) {
        final take = pending.length >= n ? n : pending.length;
        final chunk = packChunk(pending.sublist(0, take), assets.cmvnMean, assets.cmvnStd);
        pending.removeRange(0, take);
        final watch = Stopwatch()..start();
        decoder.addFrames(await engine.step(chunk, take));
        stepMs.add(watch.elapsedMilliseconds);
      }
    }

    for (var i = 0; i < audio.length; i += 1600) {
      final end = i + 1600 < audio.length ? i + 1600 : audio.length;
      pending.addAll(mel.addSamples(Float32List.sublistView(audio, i, end)));
      await drain(flush: false);
    }
    pending.addAll(mel.finish());
    await drain(flush: true);
    return (decoder.text, stepMs);
  }

  Future<void> checkClip(String name, String pcm, int surah, int ayah, String ayahText) async {
    final audio = _samples(pcm);
    final (text, stepMs) = await recognise(audio);
    final seconds = audio.length / LogMelExtractor.sampleRate;
    final avg = stepMs.reduce((a, b) => a + b) / stepMs.length;
    final max = stepMs.reduce((a, b) => a > b ? a : b);
    debugPrint('HIFZ-TEST $name: ${seconds.toStringAsFixed(1)} s audio, '
        '${stepMs.length} chunks, avg ${avg.round()} ms, max $max ms '
        '(real time allows ${(1000 * StreamingAsrEngine.chunkFrames / 100).round()} ms)');
    debugPrint('HIFZ-TEST $name heard: $text');

    final words = HifzBlockRepository.wordsFromRows(surah, [(ayah, ayahText)]);
    final results = (RecitationMatcher(words)..update(text)).results();
    final statuses = results.map((r) => r.status).toList();
    debugPrint('HIFZ-TEST $name words: ${statuses.map((s) => s.name).join(', ')}');
    expect(statuses.every((s) => s == HifzWordStatus.correct), isTrue, reason: '$name: $statuses');
    // Each ~1.1 s chunk must be recognised faster than it is spoken, or the
    // marks would fall further and further behind the reader.
    expect(avg, lessThan(1120), reason: '$name: average step $avg ms');
  }

  testWidgets('loading the model does not freeze the screen', (tester) async {
    expect(openMs, greaterThan(0));
    // A frame is 16 ms; a stall under a quarter second is not a freeze.
    expect(longestUiGapMs, lessThan(250), reason: 'UI stalled $longestUiGapMs ms');
  });

  testWidgets('1:2 is recognised word for word, faster than real time', (tester) async {
    await checkClip('1:2', audio001002, 1, 2, 'الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ');
  });

  testWidgets('3:38 is recognised word for word, faster than real time', (tester) async {
    await checkClip(
      '3:38',
      audio003038,
      3,
      38,
      'هُنَالِكَ دَعَا زَكَرِيَّا رَبَّهُ ۖ قَالَ رَبِّ هَبْ لِي مِن لَّدُنكَ ذُرِّيَّةً طَيِّبَةً ۖ إِنَّكَ سَمِيعُ الدُّعَاءِ',
    );
  });
}
