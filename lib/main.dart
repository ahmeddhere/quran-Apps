import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'app/app.dart';
import 'app/dependencies.dart';
import 'features/audio/data/now_playing_artwork.dart';
import 'features/audio/data/quran_audio_handler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Every screen keeps the system status and navigation bars on screen for as
  // long as the app is open: Back, Home and Recent Apps are always one tap
  // away, and no screen — the reader included — hides them or goes immersive.
  // Edge to edge rather than opaque bars, so the app still paints the full
  // window and the bars sit over it; the layouts inset themselves from
  // MediaQuery padding where content must not run under them.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Mushaf pages do not go through Flutter's image cache — MushafPageStore
  // holds its own small set of rendered pages, and caps that itself. This cap
  // is for everything else the app decodes, and is kept modest so those never
  // compete with the pages for memory on a low-end device.
  PaintingBinding.instance.imageCache
    ..maximumSize = 30
    ..maximumSizeBytes = 20 << 20; // 20 MB

  final dependencies = await AppDependencies.bootstrap();

  // Recitation, Tafsiir and hadith audio outlive every screen: the handler is registered
  // once, here, over the app-wide playback service, and holds the system
  // media notification for as long as something is playing.
  final backgroundAudio = await QuranAudioHandler.start(
    () => QuranAudioHandler(
      playbackState: dependencies.playbackState,
      downloads: dependencies.audioDownloadController,
      metadata: dependencies.quranMetadata,
      tafsir: dependencies.tafsirPlayback,
      hadith: dependencies.hadithAudio,
      artwork: NowPlayingArtwork(getApplicationSupportDirectory),
    ),
  );

  runApp(
    QuranApp(dependencies: dependencies, backgroundAudio: backgroundAudio),
  );
}
