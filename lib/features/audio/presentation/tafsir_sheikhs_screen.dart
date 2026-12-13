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
import '../domain/reciter_names.dart';
import '../domain/tafsir_reciter.dart';
import 'per_ayah_tafsir_downloads_screen.dart';
import 'tafsir_downloads_screen.dart';
import 'widgets/audio_manager_row.dart';

/// Every tafsir sheikh, with how much of his tafsir is on the phone: a timed
/// sheikh's by part ([TafsirDownloadsScreen]), each per-ayah sheikh's by ayah
/// ([PerAyahTafsirDownloadsScreen]).
class TafsirSheikhsScreen extends StatefulWidget {
  const TafsirSheikhsScreen({super.key});

  static Future<void> show(BuildContext context) => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const TafsirSheikhsScreen()));

  /// How many sheikhs this screen lists.
  static int sheikhCount({
    required List<TafsirDownloadManager> timed,
    required TafsirPlaybackController? playback,
  }) => timed.length + (playback?.perAyahReciters.length ?? 0);

  @override
  State<TafsirSheikhsScreen> createState() => _TafsirSheikhsScreenState();
}

class _TafsirSheikhsScreenState extends State<TafsirSheikhsScreen> {
  /// Each per-ayah sheikh's downloads, which outlive this screen.
  late final Map<TafsirReciter, PerAyahTafsirDownloadManager> _perAyah;
  late final Map<TafsirReciter, TafsirAudioStore> _stores;
  late final List<TafsirDownloadManager> _timed;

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
    _timed = context.read<List<TafsirDownloadManager>?>() ?? const [];
    for (final manager in _timed) {
      if (!manager.isBusy) unawaited(manager.refresh());
    }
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

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tafsirSheikhsTitle)),
      body: SheetBody(
        child: ListView(
          children: [
            // The timed sheikhs first: Sheekh Abdiqani (1), then Sh. Dr. Ali
            // Mohamed Salah (8) second; the per-ayah ones after them.
            for (final manager in _timed) _TimedSheikhRow(manager),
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

/// A timed sheikh: how many of his parts are on the phone, or how
/// far a download of them has got.
class _TimedSheikhRow extends StatelessWidget {
  final TafsirDownloadManager manager;

  const _TimedSheikhRow(this.manager);

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: manager, builder: _buildRow);

  Widget _buildRow(BuildContext context, Widget? _) {
    final l10n = context.l10n;
    final parts = manager.parts;
    final allProgress = manager.allProgress;

    return AudioManagerRow(
      icon: FlutterRemix.headphone_line,
      title: reciterDisplayName(manager.reciterName, l10n),
      subtitle: allProgress != null
          ? localizeDigits(
              l10n.audioDownloadingPercent((allProgress * 100).round()),
              l10n,
            )
          // Empty until his timings have been fetched once.
          : parts == null || parts.isEmpty
          ? ''
          : localizeDigits(
              l10n.tafsirPartsDownloaded(manager.downloadedCount, parts.length),
              l10n,
            ),
      hasDownloads: manager.downloadedCount > 0,
      progress: allProgress,
      onTap: parts == null || parts.isEmpty
          ? null
          : () => TafsirDownloadsScreen.show(context, manager),
    );
  }
}
