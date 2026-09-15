import 'package:quran_app/features/audio/data/audio_download_controller.dart';
import 'package:quran_app/features/audio/data/audio_playback_service.dart';
import 'package:quran_app/features/audio/data/playback_state_repository.dart';
import 'package:quran_app/features/quran/domain/quran_metadata_repository.dart';
import 'package:quran_app/features/settings/data/app_settings.dart';

import 'fake_audio_download_repository.dart';
import 'fake_audio_downloader.dart';
import 'fake_free_space_provider.dart';

/// An [AudioDownloadController] wired to fakes for every real-world
/// dependency (network, disk space, the download registry) — for widget
/// trees that need the provider tree satisfied without exercising a real
/// download.
AudioDownloadController buildTestAudioDownloadController({
  required QuranMetadataRepository quranMetadata,
  required AudioPlaybackService playback,
  required PlaybackStateRepository playbackState,
  required AppSettings appSettings,
}) => AudioDownloadController(
  playback: playback,
  playbackState: playbackState,
  appSettings: appSettings,
  quranMetadata: quranMetadata,
  downloader: FakeAudioDownloader(),
  freeSpaceProvider: FakeFreeSpaceProvider(1 << 40),
  downloadRegistry: FakeAudioDownloadRepository(),
);
