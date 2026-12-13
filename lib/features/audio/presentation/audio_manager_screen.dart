import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../data/audio_manager_controller.dart';
import '../data/tafsir_download_manager.dart';
import '../data/tafsir_playback_controller.dart';
import '../domain/reciter.dart';
import '../domain/reciter_names.dart';
import 'reciter_surahs_screen.dart';
import 'tafsir_sheikhs_screen.dart';
import 'widgets/audio_manager_row.dart';

/// The two kinds of audio the app downloads, kept apart: the Qur'an's
/// recitations ([RecitationDownloadsScreen]) and the Tafsiir
/// ([TafsirSheikhsScreen]) — each a list of its reciters or sheikhs, each of
/// those opening what of theirs is downloaded.
class AudioManagerScreen extends StatelessWidget {
  const AudioManagerScreen({super.key});

  static Future<void> show(BuildContext context) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AudioManagerScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final reciterCount = context
        .read<AudioManagerController>()
        .allReciters
        .length;
    final sheikhCount = TafsirSheikhsScreen.sheikhCount(
      timed: context.read<List<TafsirDownloadManager>?>() ?? const [],
      playback: context.read<TafsirPlaybackController?>(),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.audioManagerTitle)),
      body: SheetBody(
        child: ListView(
          children: [
            AudioManagerRow(
              icon: FlutterRemix.music_2_line,
              title: l10n.audioRecitationsTitle,
              subtitle: l10n.audioRecitersCount(reciterCount),
              onTap: () => RecitationDownloadsScreen.show(context),
            ),
            if (sheikhCount > 0)
              AudioManagerRow(
                icon: FlutterRemix.headphone_line,
                title: l10n.tafsirSheikhsTitle,
                subtitle: l10n.tafsirSheikhsCount(sheikhCount),
                onTap: () => TafsirSheikhsScreen.show(context),
              ),
          ],
        ),
      ),
    );
  }
}

/// Every reciter, with how many of their Surahs are downloaded — the entry
/// point to managing (downloading or deleting) a reciter's audio Surah by
/// Surah, via [ReciterSurahsScreen].
class RecitationDownloadsScreen extends StatefulWidget {
  const RecitationDownloadsScreen({super.key});

  static Future<void> show(BuildContext context) => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const RecitationDownloadsScreen()));

  @override
  State<RecitationDownloadsScreen> createState() =>
      _RecitationDownloadsScreenState();
}

class _RecitationDownloadsScreenState extends State<RecitationDownloadsScreen> {
  late final AudioManagerController _controller;
  late Future<Set<int>> _downloadedIds;

  @override
  void initState() {
    super.initState();
    _controller = context.read<AudioManagerController>();
    _downloadedIds = _controller.reciterIdsWithDownloads();
  }

  Future<void> _openReciter(Reciter reciter) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ReciterSurahsScreen(reciter: reciter)),
    );
    // Downloads may have changed while that screen was open — refresh so
    // this list's counts reflect it once the reader is back.
    if (!mounted) return;
    setState(() => _downloadedIds = _controller.reciterIdsWithDownloads());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.audioRecitationsTitle)),
      body: SheetBody(
        child: FutureBuilder<Set<int>>(
          future: _downloadedIds,
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const LoadingView();
            }
            final downloadedIds = snapshot.data!;
            final allReciters = _controller.allReciters;
            return ListView.builder(
              itemCount: allReciters.length,
              itemBuilder: (context, index) {
                final reciter = allReciters[index];
                final surahCount = downloadedIds.contains(reciter.id)
                    ? _controller.downloadedSurahCount(reciter)
                    : 0;
                return AudioManagerRow(
                  icon: FlutterRemix.file_download_line,
                  title: reciterDisplayName(reciter.name, context.l10n),
                  subtitle: context.l10n.audioSurahsDownloaded(surahCount),
                  hasDownloads: surahCount > 0,
                  showChevron: false,
                  onTap: () => _openReciter(reciter),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
