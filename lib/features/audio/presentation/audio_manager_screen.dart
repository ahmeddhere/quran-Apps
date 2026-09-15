import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../data/audio_manager_controller.dart';
import '../domain/reciter.dart';
import 'reciter_surahs_screen.dart';
import 'widgets/circular_status_icon.dart';

/// Every reciter, with how many of their Surahs are downloaded — the entry
/// point to managing (downloading or deleting) a reciter's audio Surah by
/// Surah, via [ReciterSurahsScreen].
class AudioManagerScreen extends StatefulWidget {
  const AudioManagerScreen({super.key});

  static Future<void> show(BuildContext context) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AudioManagerScreen()));
  }

  @override
  State<AudioManagerScreen> createState() => _AudioManagerScreenState();
}

class _AudioManagerScreenState extends State<AudioManagerScreen> {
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
      appBar: AppBar(title: const Text('Audio Manager')),
      body: FutureBuilder<Set<int>>(
        future: _downloadedIds,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final downloadedIds = snapshot.data!;
          final allReciters = _controller.allReciters;
          return ListView.builder(
            itemCount: allReciters.length,
            itemBuilder: (context, index) {
              final reciter = allReciters[index];
              final hasDownloads = downloadedIds.contains(reciter.id);
              return _ReciterManagerRow(
                reciter: reciter,
                surahCount: hasDownloads
                    ? _controller.downloadedSurahCount(reciter)
                    : 0,
                onTap: () => _openReciter(reciter),
              );
            },
          );
        },
      ),
    );
  }
}

class _ReciterManagerRow extends StatelessWidget {
  final Reciter reciter;
  final int surahCount;
  final VoidCallback onTap;

  const _ReciterManagerRow({
    required this.reciter,
    required this.surahCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasDownloads = surahCount > 0;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSizes.indexRowHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              CircularStatusIcon(
                icon: FlutterRemix.file_download_line,
                background: hasDownloads
                    ? scheme.primary
                    : scheme.primaryContainer,
                foreground: hasDownloads
                    ? scheme.onPrimary
                    : scheme.onPrimaryContainer,
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      reciter.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '$surahCount ${surahCount == 1 ? 'surah' : 'surahs'} downloaded',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
