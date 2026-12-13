import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/dependencies.dart';
import 'app/startup_guard.dart';
import 'core/notifications/notification_router.dart';
import 'features/audio/data/now_playing_artwork.dart';
import 'features/audio/data/quran_audio_handler.dart';
import 'features/settings/data/settings_repository_impl.dart';
import 'features/settings/domain/settings_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // If startup ever hangs (20 s, far past a normal launch), a navy
  // "starting" screen (then a restart button) shows instead of a frozen
  // white window.
  final startupGuard = StartupGuard()..begin();

  // The reader's blank paper goes up at once, in place of a black window,
  // and the app replaces it the moment it is ready.
  unawaited(_showLaunchPaper(startupGuard));

  // Every screen keeps the system status and navigation bars on screen for as
  // long as the app is open: Back, Home and Recent Apps are always one tap
  // away, and no screen — the reader included — hides them or goes immersive.
  // Edge to edge rather than opaque bars, so the app still paints the full
  // window and the bars sit over it; the layouts inset themselves from
  // MediaQuery padding where content must not run under them.
  //
  // Never awaited. A media button (headset, car, Samsung's lock-screen music
  // widget) can start the audio service with no activity, and the service
  // starts this engine headless. With no activity, Android's Flutter
  // embedding drops this call without ever replying — awaiting it stalled
  // main() before runApp, and the app opened later on that engine showed
  // only the white launch background until it was force-stopped. So it is
  // sent now, and again each time the app comes to the front, when an
  // activity is there to take it.
  _applySystemUiMode();
  _systemUiOnResume = AppLifecycleListener(onResume: _applySystemUiMode);

  // Mushaf pages do not go through Flutter's image cache — MushafPageStore
  // holds its own small set of rendered pages, and caps that itself. This cap
  // is for everything else the app decodes, and is kept modest so those never
  // compete with the pages for memory on a low-end device.
  PaintingBinding.instance.imageCache
    ..maximumSize = 30
    ..maximumSizeBytes = 20 << 20; // 20 MB

  // Registers the notification-tap callback and reads a tap that launched
  // the app, so each notification opens its own section. Never awaited: a
  // headless engine (see above) has no activity to answer it.
  unawaited(NotificationRouter.instance.start());

  final dependencies = await AppDependencies.bootstrap();

  // Recitation, Tafsiir and hadith audio outlive every screen: the handler is registered
  // once, here, over the app-wide playback service, and holds the system
  // media notification for as long as something is playing.
  final backgroundAudio =
      await QuranAudioHandler.start(
        () => QuranAudioHandler(
          playbackState: dependencies.playbackState,
          downloads: dependencies.audioDownloadController,
          metadata: dependencies.quranMetadata,
          tafsir: dependencies.tafsirPlayback,
          hadith: dependencies.hadithAudio,
          artwork: NowPlayingArtwork(getApplicationSupportDirectory),
        ),
      ).timeout(
        // The app works without background audio (the media notification and
        // lock-screen controls); it must never wait forever for it.
        const Duration(seconds: 10),
        onTimeout: () {
          debugPrint('QuranAudioHandler: init timed out; starting without it');
          return null;
        },
      );

  startupGuard.end();
  runApp(
    QuranApp(dependencies: dependencies, backgroundAudio: backgroundAudio),
  );

  // Bulk downloads the system cut short (the app killed in the background,
  // or swiped away) carry on from the files already on disk. Shortly after
  // launch rather than at once, so the app is in front when their foreground
  // service starts and the first frame is not competing with them.
  Timer(const Duration(seconds: 3), () async {
    // Any reciter's download may be cut by his timings (see
    // [RecitationTimings]); they finish loading behind the first screen.
    await dependencies.playback.queue.timings?.ready;
    dependencies.reciterDownloads.resumePending();
    for (final downloads in dependencies.tafsirDownloads) {
      unawaited(downloads.resumePending());
    }
  });
}

/// Puts up [LaunchPaperApp] in the theme the reader chose, unless the app is
/// already on screen. Never awaited by [main], and never fails: with no saved
/// choice it is the light paper, the app's default.
Future<void> _showLaunchPaper(StartupGuard guard) async {
  var dark = false;
  try {
    final prefs = await SharedPreferences.getInstance();
    final mode = prefs.getString(SettingsRepositoryImpl.themeModeKey);
    dark =
        mode == AppThemeMode.dark.name ||
        (mode == AppThemeMode.system.name &&
            WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                Brightness.dark);
  } on Object catch (_) {
    // Light paper, then.
  }
  if (!guard.isDone) runApp(LaunchPaperApp(dark: dark));
}

/// Re-sends the system UI mode whenever the app is resumed; kept for the
/// app's whole life (see [main]).
// ignore: unused_element, the reference keeps the listener alive
AppLifecycleListener? _systemUiOnResume;

void _applySystemUiMode() {
  unawaited(
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.edgeToEdge,
    ).catchError((Object _) {}),
  );
}
