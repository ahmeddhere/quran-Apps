import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../quran/domain/quran_metadata_repository.dart';
import '../../quran/presentation/quran_labels.dart';
import '../data/per_ayah_tafsir_download_manager.dart';
import '../data/tafsir_audio_store.dart';
import '../data/tafsir_download_manager.dart';
import '../data/tafsir_playback_controller.dart';
import '../data/tafsir_timing_table.dart';
import '../domain/reciter_names.dart';
import '../domain/tafsir_reciter.dart';
import 'per_ayah_tafsir_downloads_screen.dart';
import 'tafsir_downloads_screen.dart';
import 'widgets/audio_manager_row.dart';

/// Every tafsir sheikh, with how much of his tafsir is on the phone: Sheekh
/// Ali's by part ([TafsirDownloadsScreen]), each per-ayah sheikh's by ayah
/// ([PerAyahTafsirDownloadsScreen]).
class TafsirSheikhsScreen extends StatefulWidget {
  const TafsirSheikhsScreen({super.key});

  static Future<void> show(BuildContext context) => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const TafsirSheikhsScreen()));

  /// How many sheikhs this screen lists.
  static int sheikhCount({
    required TafsirDownloadManager? timed,
    required TafsirPlaybackController? playback,
  }) => (timed == null ? 0 : 1) + (playback?.perAyahReciters.length ?? 0);

  @override
  State<TafsirSheikhsScreen> createState() => _TafsirSheikhsScreenState();
}

class _TafsirSheikhsScreenState extends State<TafsirSheikhsScreen> {
  /// Each per-ayah sheikh's downloads, which outlive this screen.
  late final Map<TafsirReciter, PerAyahTafsirDownloadManager> _perAyah;
  late final Map<TafsirReciter, TafsirAudioStore> _stores;

  @override
  void initState() {
    super.initState();
    final surahs = context.read<QuranMetadataRepository>().getSurahs();
    _stores =
        context.read<TafsirPlaybackController?>()?.perAyahReciters ?? const {};
    _perAyah = {
      for (final MapEntry(key: reciter, value: store) in _stores.entries)
        reciter: PerAyahTafsirDownloadManager.forStore(store, surahs),
    };
    final timed = context.read<TafsirDownloadManager?>();
    if (timed != null && !timed.isBusy) unawaited(timed.refresh());
    for (final manager in _perAyah.values) {
      if (!manager.isBusy) unawaited(manager.refresh());
    }
  }

  Future<void> _openPerAyah(TafsirReciter reciter) =>
      PerAyahTafsirDownloadsScreen.show(
        context,
        reciter: reciter,
        store: _stores[reciter]!,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final timed = context.watch<TafsirDownloadManager?>();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tafsirSheikhsTitle)),
      body: SheetBody(
        child: ListView(
          children: [
            if (timed != null) _TimedSheikhRow(manager: timed),
            for (final MapEntry(key: reciter, value: manager)
                in _perAyah.entries)
              ListenableBuilder(
                listenable: manager,
                builder: (context, _) {
                  final progress = manager.allProgress;
                  return AudioManagerRow(
                    icon: FlutterRemix.headphone_line,
                    title: reciterDisplayName(reciter.name, l10n),
                    subtitle: localizeDigits(
                      progress != null
                          ? l10n.audioDownloadingPercent(
                              (progress * 100).round(),
                            )
                          : l10n.tafsirAyahsDownloaded(
                              manager.totalDownloadedAyahs,
                            ),
                      l10n,
                    ),
                    hasDownloads: manager.totalDownloadedAyahs > 0,
                    progress: progress,
                    onTap: () => _openPerAyah(reciter),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// Sheekh Abdiqani Cayni: how many of his parts are on the phone, or how
/// far a download of them has got.
class _TimedSheikhRow extends StatelessWidget {
  final TafsirDownloadManager manager;

  const _TimedSheikhRow({required this.manager});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final parts = manager.parts;
    final allProgress = manager.allProgress;

    return AudioManagerRow(
      icon: FlutterRemix.headphone_line,
      title: reciterDisplayName(TafsirReciterTable.abdiqaniCayniName, l10n),
      subtitle: allProgress != null
          ? localizeDigits(
              l10n.audioDownloadingPercent((allProgress * 100).round()),
              l10n,
            )
          : parts == null
          ? ''
          : localizeDigits(
              l10n.tafsirPartsDownloaded(manager.downloadedCount, parts.length),
              l10n,
            ),
      hasDownloads: manager.downloadedCount > 0,
      progress: allProgress,
      onTap: () => TafsirDownloadsScreen.show(context),
    );
  }
}
