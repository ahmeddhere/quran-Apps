import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/platform/download_keep_alive.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/index_badge.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../quran/domain/surah.dart';
import '../../quran/presentation/quran_labels.dart';
import '../data/audio_manager_controller.dart';
import '../domain/audio_download_failed_exception.dart';
import '../domain/reciter.dart';
import '../domain/surah_download_status.dart';
import 'audio_download_error_message.dart';
import 'widgets/circular_status_icon.dart';

/// One reciter's 114 Surahs, each downloadable or deletable on its own, plus
/// an "Audio Database" row and app bar action that download every Surah at
/// once.
///
/// Only one download or delete runs at a time — [_busy] guards every action
/// the same way `AudioDownloadController` guards its own single run, so two
/// taps never race over the same files.
class ReciterSurahsScreen extends StatefulWidget {
  final Reciter reciter;

  const ReciterSurahsScreen({super.key, required this.reciter});

  @override
  State<ReciterSurahsScreen> createState() => _ReciterSurahsScreenState();
}

class _ReciterSurahsScreenState extends State<ReciterSurahsScreen> {
  late final AudioManagerController _controller;

  Map<int, SurahDownloadStatus>? _statuses;
  final Map<int, double> _surahProgress = {};
  bool _busy = false;
  bool _downloadingAll = false;
  double? _allProgress;

  @override
  void initState() {
    super.initState();
    _controller = context.read<AudioManagerController>();
    unawaited(_loadStatuses());
  }

  Future<void> _loadStatuses() async {
    // Off the synchronous initState path: this scans the reciter's whole
    // download folder, which is cheap but not free for a reciter with the
    // full Quran already on disk.
    final statuses = await Future(
      () => _controller.surahStatuses(widget.reciter),
    );
    if (!mounted) return;
    setState(() => _statuses = statuses);
  }

  bool get _allComplete =>
      _statuses != null &&
      _statuses!.values.every(
        (status) => status == SurahDownloadStatus.complete,
      );

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(audioDownloadErrorMessage(context.l10n, error))),
    );
  }

  Future<void> _downloadSurah(Surah surah) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _surahProgress[surah.number] = 0;
    });
    try {
      void Function(double?)? report;
      final strategy = _controller.strategyForSurah(
        widget.reciter,
        surah,
        onProgress: (completed, total) {
          report?.call(total == 0 ? 1 : completed / total);
          if (!mounted) return;
          setState(
            () => _surahProgress[surah.number] = total == 0
                ? 1
                : completed / total,
          );
        },
      );
      final ok = await DownloadKeepAlive.instance.track(
        'Downloading ${widget.reciter.name}',
        (r) {
          report = r;
          return strategy.downloadFiles();
        },
      );
      if (!ok) throw const AudioDownloadFailedException();
      if (mounted) {
        setState(
          () => _statuses = {
            ...?_statuses,
            surah.number: SurahDownloadStatus.complete,
          },
        );
      }
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _surahProgress.remove(surah.number);
        });
      }
    }
  }

  Future<void> _deleteSurah(Surah surah) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _controller.deleteSurah(widget.reciter, surah);
      if (mounted) {
        setState(
          () => _statuses = {
            ...?_statuses,
            surah.number: SurahDownloadStatus.none,
          },
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _downloadAll() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _downloadingAll = true;
      _allProgress = 0;
    });
    try {
      void Function(double?)? report;
      final strategy = _controller.strategyForAllSurahs(
        widget.reciter,
        onProgress: (completed, total) {
          report?.call(total == 0 ? 1 : completed / total);
          if (!mounted) return;
          setState(() => _allProgress = total == 0 ? 1 : completed / total);
        },
      );
      final ok = await DownloadKeepAlive.instance.track(
        'Downloading ${widget.reciter.name}',
        (r) {
          report = r;
          return strategy.downloadFiles();
        },
      );
      if (!ok) throw const AudioDownloadFailedException();
      if (mounted) {
        setState(
          () => _statuses = {
            for (final surah in _controller.surahs)
              surah.number: SurahDownloadStatus.complete,
          },
        );
      }
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _downloadingAll = false;
          _allProgress = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final statuses = _statuses;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.reciter.name),
        actions: [
          IconButton(
            icon: const Icon(
              FlutterRemix.download_line,
              size: AppIconSize.appBar,
            ),
            tooltip: context.l10n.audioDownloadAllSurahs,
            onPressed: _busy || statuses == null ? null : _downloadAll,
          ),
        ],
      ),
      body: SheetBody(
        child: statuses == null
            ? const LoadingView()
            : ListView.builder(
                itemCount: _controller.surahs.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return _AudioDatabaseRow(
                      allComplete: _allComplete,
                      downloading: _downloadingAll,
                      progress: _allProgress,
                      onTap: _busy ? null : _downloadAll,
                    );
                  }
                  final surah = _controller.surahs[index - 1];
                  final status =
                      statuses[surah.number] ?? SurahDownloadStatus.none;
                  final progress = _surahProgress[surah.number];
                  return _SurahManagerRow(
                    surah: surah,
                    status: status,
                    progress: progress,
                    onTap: _busy
                        ? null
                        : () => status == SurahDownloadStatus.complete
                              ? _deleteSurah(surah)
                              : _downloadSurah(surah),
                  );
                },
              ),
      ),
    );
  }
}

/// The list's first row: downloads every Surah at once, the same action as
/// the app bar's download button — kept as its own row too, for a reciter
/// whose whole catalog a reader wants downloaded without hunting for the
/// smaller app bar icon.
class _AudioDatabaseRow extends StatelessWidget {
  final bool allComplete;
  final bool downloading;
  final double? progress;
  final VoidCallback? onTap;

  const _AudioDatabaseRow({
    required this.allComplete,
    required this.downloading,
    required this.progress,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    final subtitle = downloading
        ? context.l10n.audioDownloadingPercent(((progress ?? 0) * 100).round())
        : allComplete
        ? context.l10n.audioAllSurahsDownloaded
        : context.l10n.audioDownloadDatabase;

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
                icon: allComplete
                    ? FlutterRemix.check_line
                    : FlutterRemix.file_download_line,
                background: allComplete
                    ? scheme.primary
                    : scheme.primaryContainer,
                foreground: allComplete
                    ? scheme.onPrimary
                    : scheme.onPrimaryContainer,
                progress: downloading ? progress : null,
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.l10n.audioDatabase,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(subtitle, maxLines: 1, style: muted),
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

/// One Surah: downloads it when it isn't fully on disk, deletes its files
/// when it already is — the two states swap the trailing icon's colour and
/// icon between them, never adding a third control.
class _SurahManagerRow extends StatelessWidget {
  final Surah surah;
  final SurahDownloadStatus status;
  final double? progress;
  final VoidCallback? onTap;

  const _SurahManagerRow({
    required this.surah,
    required this.status,
    required this.progress,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final isDownloading = progress != null;
    final isComplete = status == SurahDownloadStatus.complete;

    final subtitle = isDownloading
        ? context.l10n.audioDownloadingPercent((progress! * 100).round())
        : isComplete
        ? context.l10n.audioDeleteSurah
        : context.l10n.audioDownloadSurah;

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
              IndexBadge(number: surah.number),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      surah.displayTitle(context.l10n),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(subtitle, maxLines: 1, style: muted),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              CircularStatusIcon(
                icon: isComplete
                    ? FlutterRemix.close_line
                    : FlutterRemix.file_download_line,
                background: isComplete ? scheme.error : scheme.primaryContainer,
                foreground: isComplete
                    ? scheme.onError
                    : scheme.onPrimaryContainer,
                progress: progress,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
