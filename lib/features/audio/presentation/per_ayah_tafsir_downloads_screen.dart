import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/index_badge.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../quran/domain/quran_metadata_repository.dart';
import '../../quran/domain/surah.dart';
import '../../quran/presentation/quran_labels.dart';
import '../data/per_ayah_tafsir_download_manager.dart';
import '../data/tafsir_audio_store.dart';
import '../domain/reciter_names.dart';
import '../domain/tafsir_reciter.dart';
import 'audio_download_error_message.dart';
import 'tafsir_downloads_screen.dart';
import 'widgets/circular_status_icon.dart';

/// A per-ayah tafsir sheikh's downloads, Surah by Surah: download every Surah
/// at once, or download and delete them one at a time — the same shape as
/// [TafsirDownloadsScreen] is for Sheekh Abdiqani's parts.
///
/// His recording is one file per ayah (`SSSAAA.mp3`), but a Surah is what the
/// reader sees: its ayahs download, count and delete together. The work is
/// [PerAyahTafsirDownloadManager]'s, which outlives this screen.
class PerAyahTafsirDownloadsScreen extends StatefulWidget {
  final TafsirReciter reciter;
  final TafsirAudioStore store;

  const PerAyahTafsirDownloadsScreen({
    super.key,
    required this.reciter,
    required this.store,
  });

  static Future<void> show(
    BuildContext context, {
    required TafsirReciter reciter,
    required TafsirAudioStore store,
  }) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) =>
          PerAyahTafsirDownloadsScreen(reciter: reciter, store: store),
    ),
  );

  @override
  State<PerAyahTafsirDownloadsScreen> createState() =>
      _PerAyahTafsirDownloadsScreenState();
}

class _PerAyahTafsirDownloadsScreenState
    extends State<PerAyahTafsirDownloadsScreen> {
  late final PerAyahTafsirDownloadManager _manager;

  @override
  void initState() {
    super.initState();
    _manager = PerAyahTafsirDownloadManager.forStore(
      widget.store,
      context.read<QuranMetadataRepository>().getSurahs(),
    );
    // Not while a download runs: it keeps the manager's own record current.
    if (!_manager.isBusy) unawaited(_manager.refresh());
  }

  void _showError(Object error) {
    if (!mounted) return;
    final l10n = context.l10n;
    final message = error is TafsirDownloadException
        ? l10n.tafsirDownloadStoppedBecause(
            tafsirDownloadFailureMessage(l10n, error.reason),
          )
        : audioDownloadErrorMessage(l10n, error);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _confirm({
    String? title,
    required String message,
    required String action,
    bool destructive = false,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final scheme = Theme.of(context).colorScheme;
        return AlertDialog(
          title: title == null ? null : Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(context.l10n.commonCancel),
            ),
            FilledButton(
              style: destructive
                  ? FilledButton.styleFrom(
                      backgroundColor: scheme.error,
                      foregroundColor: scheme.onError,
                    )
                  : null,
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(action),
            ),
          ],
        );
      },
    );
    return confirmed == true;
  }

  Future<void> _downloadAll() async {
    final l10n = context.l10n;
    if (_manager.isBusy) return;
    final remaining = _manager.remainingSurahs.length;
    if (remaining == 0) return;
    final confirmed = await _confirm(
      title: l10n.tafsirConfirmTitle,
      message: l10n.tafsirConfirmSurahsBody(remaining),
      action: l10n.tafsirConfirmDownload,
    );
    if (!confirmed) return;
    try {
      await _manager.downloadAll();
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _downloadSurah(Surah surah) async {
    try {
      await _manager.downloadSurah(surah);
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _deleteSurah(Surah surah) async {
    final l10n = context.l10n;
    final confirmed = await _confirm(
      message: l10n.tafsirDeleteSurahConfirm(surah.displayTitle(l10n)),
      action: l10n.commonDelete,
      destructive: true,
    );
    if (confirmed) await _manager.deleteSurah(surah);
  }

  Future<void> _deleteAll() async {
    final l10n = context.l10n;
    final size = formatStorageSize(await _manager.downloadedBytes());
    if (!mounted) return;
    final confirmed = await _confirm(
      message: l10n.tafsirDeleteAllConfirm(size),
      action: l10n.commonDelete,
      destructive: true,
    );
    if (confirmed) await _manager.deleteAll();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: _manager,
      builder: (context, _) {
        final manager = _manager;
        final surahs = manager.surahs;
        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.tafsirDownloadsTitle),
            actions: [
              if (manager.isBusy)
                IconButton(
                  icon: const Icon(
                    FlutterRemix.stop_circle_line,
                    size: AppIconSize.appBar,
                  ),
                  tooltip: l10n.tafsirStopDownload,
                  onPressed: manager.cancel,
                )
              else
                IconButton(
                  icon: const Icon(
                    FlutterRemix.download_line,
                    size: AppIconSize.appBar,
                  ),
                  tooltip: l10n.tafsirDownloadAll,
                  onPressed:
                      !manager.isLoaded || manager.remainingSurahs.isEmpty
                      ? null
                      : _downloadAll,
                ),
              if (manager.totalDownloadedAyahs > 0 && !manager.isBusy)
                PopupMenuButton<void>(
                  itemBuilder: (context) => [
                    PopupMenuItem<void>(
                      onTap: () => unawaited(_deleteAll()),
                      child: Text(l10n.tafsirDeleteAll),
                    ),
                  ],
                ),
            ],
          ),
          body: SheetBody(
            child: !manager.isLoaded
                ? const LoadingView()
                : ListView.builder(
                    itemCount: surahs.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return _DownloadAllRow(
                          manager: manager,
                          reciter: widget.reciter,
                          onTap: manager.isBusy
                              ? (manager.isDownloadingAll
                                    ? manager.cancel
                                    : null)
                              : _downloadAll,
                        );
                      }
                      final surah = surahs[index - 1];
                      final downloading = manager.currentSurah == surah.number;
                      final complete = manager.isComplete(surah);
                      return _SurahRow(
                        surah: surah,
                        downloadedAyahs: manager.downloadedAyahs(surah),
                        progress: downloading ? manager.currentProgress : null,
                        onTap: downloading
                            ? manager.cancel
                            : manager.isBusy
                            ? null
                            : complete
                            ? () => unawaited(_deleteSurah(surah))
                            : () => unawaited(_downloadSurah(surah)),
                        onDelete:
                            !downloading &&
                                !manager.isBusy &&
                                manager.downloadedAyahs(surah) > 0 &&
                                !complete
                            ? () => unawaited(_deleteSurah(surah))
                            : null,
                      );
                    },
                  ),
          ),
        );
      },
    );
  }
}

/// The list's first row: every Surah at once, with the run's progress while
/// it goes — and, if the last run failed, why.
class _DownloadAllRow extends StatelessWidget {
  final PerAyahTafsirDownloadManager manager;
  final TafsirReciter reciter;
  final VoidCallback? onTap;

  const _DownloadAllRow({
    required this.manager,
    required this.reciter,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final remaining = manager.remainingSurahs.length;
    final allDone = remaining == 0;
    final progress = manager.allProgress;
    final failure = manager.lastFailure;

    final subtitle = progress != null
        ? localizeDigits(
            l10n.audioDownloadingPercent((progress * 100).round()),
            l10n,
          )
        : failure != null && !manager.isBusy
        ? l10n.tafsirDownloadStoppedBecause(
            tafsirDownloadFailureMessage(l10n, failure),
          )
        : allDone
        ? l10n.tafsirAllSurahsDownloaded
        : localizeDigits(l10n.tafsirSurahsLeft(remaining), l10n);

    return InkWell(
      onTap: allDone ? null : onTap,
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
                icon: allDone
                    ? FlutterRemix.check_line
                    : progress != null
                    ? FlutterRemix.stop_line
                    : FlutterRemix.file_download_line,
                background: allDone ? scheme.primary : scheme.primaryContainer,
                foreground: allDone
                    ? scheme.onPrimary
                    : scheme.onPrimaryContainer,
                progress: progress,
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.tafsirDownloadAll,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      reciterDisplayName(reciter.name, l10n),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                    Text(
                      subtitle,
                      maxLines: 2,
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

/// One Surah's tafsir: downloads it (all its ayahs) when it is not whole on
/// the phone, deletes it when it is, and stops it while it downloads.
///
/// A Surah only partly there — ayahs played, or a download stopped half-way —
/// downloads the rest on tap, and offers [onDelete] as a small second button.
class _SurahRow extends StatelessWidget {
  final Surah surah;
  final int downloadedAyahs;
  final double? progress;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  const _SurahRow({
    required this.surah,
    required this.downloadedAyahs,
    required this.progress,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final isDownloading = progress != null;
    final complete = downloadedAyahs >= surah.ayahCount;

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
                      surah.displayTitle(l10n),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      isDownloading
                          ? localizeDigits(
                              l10n.audioDownloadingPercent(
                                (progress! * 100).round(),
                              ),
                              l10n,
                            )
                          : localizeDigits(
                              l10n.tafsirSurahAyahsDownloaded(
                                downloadedAyahs,
                                surah.ayahCount,
                              ),
                              l10n,
                            ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              if (onDelete != null) ...[
                IconButton(
                  icon: const Icon(FlutterRemix.delete_bin_line),
                  color: scheme.onSurfaceVariant,
                  tooltip: l10n.commonDelete,
                  onPressed: onDelete,
                ),
              ],
              CircularStatusIcon(
                icon: isDownloading
                    ? FlutterRemix.stop_line
                    : complete
                    ? FlutterRemix.close_line
                    : FlutterRemix.file_download_line,
                background: complete && !isDownloading
                    ? scheme.error
                    : scheme.primaryContainer,
                foreground: complete && !isDownloading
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
