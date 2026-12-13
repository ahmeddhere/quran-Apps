import 'package:flutter/foundation.dart';

import '../../../core/audio/audio_format_policy.dart';
import 'reciter.dart';

/// Which format a [reciter]'s whole-surah files are downloaded in —
/// [AudioFormatPolicy]'s rule with the catalog as the availability check:
/// Opus when the reciter has an [Reciter.opusBaseUrl] (quranicaudio holds all
/// 114 there), MP3 otherwise, so the server is never probed. Platforms that
/// cannot play `.opus` (iOS) always get MP3.
///
/// Returns the file extension and the base URL to fetch it from.
({String extension, String baseUrl}) surahAudioFormatFor(
  Reciter reciter, {
  bool? isIOS,
}) {
  final playsOpus = isIOS == null ? AudioFormatPolicy.playsOpus : !isIOS;
  final opus = reciter.opusBaseUrl;
  if (opus != null && playsOpus) {
    return (extension: AudioFormatPolicy.opus, baseUrl: opus);
  }
  if (opus == null) {
    debugPrint('Opus is not available for qari ${reciter.id}');
  }
  return (extension: 'mp3', baseUrl: reciter.baseUrl);
}
