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
import '../../quran/presentation/quran_labels.dart';
import '../data/tafsir_audio_store.dart';
import '../data/tafsir_download_manager.dart';
import '../domain/reciter_names.dart';
import 'audio_download_error_message.dart';
import 'widgets/circular_status_icon.dart';

/// "1.2 GB", or "340 MB" under a gigabyte — how big a Tafsiir download is.
String formatStorageSize(int bytes) {
  const mb = 1000 * 1000;
  const gb = 1000 * mb;
  if (bytes >= gb) return '${(bytes / gb).toStringAsFixed(1)} GB';
  return '${(bytes / mb).round()} MB';
}

/// A timed sheikh's tafsir, part by part: download every part at
/// once, or download and delete them one at a time — the same shape as
/// `ReciterSurahsScreen` is for a reciter's Surahs.
///
/// The work itself is [TafsirDownloadManager]'s, which outlives this screen,
/// so leaving it does not stop a download and coming back shows where it got
/// to.
class TafsirDownloadsScreen extends StatefulWidget {
  final TafsirDownloadManager manager;

  const TafsirDownloadsScreen({super.key, required this.manager});

  static Future<void> show(
    BuildContext context,
    TafsirDownloadManager manager,
  ) => Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => TafsirDownloadsScreen(manager: manager)),
  );

  @override
  State<TafsirDownloadsScreen> createState() => _TafsirDownloadsScreenState();
}

class _TafsirDownloadsScreenState extends State<TafsirDownloadsScreen> {
  TafsirDownloadManager get _manager => widget.manager;

  @override
  void initState() {
    super.initState();
    // Not while a download runs: it keeps the manager's own record current,
    // and a refresh mid-file would count the file as not downloaded yet.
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

  Future<void> _downloadAll() async {
    final l10n = context.l10n;
    final remaining = _manager.remainingParts.length;
    if (remaining == 0 || _manager.isBusy) return;
    final size = formatStorageSize(remaining * _manager.partBytes);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.tafsirConfirmTitle),
        content: Text(l10n.tafsirConfirmBody(remaining, size)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.tafsirConfirmDownload),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _manager.ensureSpaceForAll();
      await _manager.downloadAll();
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _downloadPart(TafsirPart part) async {
    try {
      await _manager.downloadPart(part);
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _deleteAll() async {
    final l10n = context.l10n;
    final size = formatStorageSize(await _manager.downloadedBytes());
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.tafsirDeleteAllConfirm(size)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed == true) await _manager.deleteAll();
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: _manager, builder: _buildScreen);

  Widget _buildScreen(BuildContext context, Widget? _) {
    final manager = _manager;
    final l10n = context.l10n;
    final parts = manager.parts;
    final surahs = context.read<QuranMetadataRepository>().getSurahs();

    String ayahLabel(int surah, int ayah) =>
        '${surahs[surah - 1].localizedName(l10n)} ${localizeDigits('$ayah', l10n)}';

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
              onPressed: parts == null || manager.remainingParts.isEmpty
                  ? null
                  : _downloadAll,
            ),
          if (manager.downloadedCount > 0 && !manager.isBusy)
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
        child: parts == null
            ? const LoadingView()
            : ListView.builder(
                itemCount: parts.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return _DownloadAllRow(
                      manager: manager,
                      onTap: manager.isBusy
                          ? (manager.isDownloadingAll ? manager.cancel : null)
                          : _downloadAll,
                    );
                  }
                  final part = parts[index - 1];
                  final downloading = manager.currentFile == part.fileName;
                  final downloaded = manager.isDownloaded(part);
                  return _PartRow(
                    title: manager.partsAreHizbs
                        ? l10n.tafsirPartTitle(part.number)
                        : l10n.tafsirLessonTitle(part.number),
                    part: part,
                    range:
                        '${ayahLabel(part.first.surah, part.first.ayah)} – '
                        '${ayahLabel(part.last.surah, part.last.ayah)}',
                    downloaded: downloaded,
                    progress: downloading ? manager.currentProgress : null,
                    onTap: downloading
                        ? manager.cancel
                        : manager.isBusy
                        ? null
                        : downloaded
                        ? () => unawaited(manager.deletePart(part))
                        : () => unawaited(_downloadPart(part)),
                  );
                },
              ),
      ),
    );
  }
}

/// The list's first row: every part at once, with the run's progress while
/// it goes — and, if the last run failed, why, even when the reader was on
/// another screen when it happened.
class _DownloadAllRow extends StatelessWidget {
  final TafsirDownloadManager manager;
  final VoidCallback? onTap;

  const _DownloadAllRow({required this.manager, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final remaining = manager.remainingParts.length;
    final allDone = remaining == 0;
    final progress = manager.allProgress;
    final failure = manager.lastFailure;

    final subtitle = progress != null
        ? l10n.tafsirDownloadingPart(
            manager.runPosition.clamp(1, manager.runTotal),
            manager.runTotal,
            ((manager.currentProgress ?? 0) * 100).round(),
          )
        : failure != null && !manager.isBusy
        ? l10n.tafsirDownloadStoppedBecause(
            tafsirDownloadFailureMessage(l10n, failure),
          )
        : allDone
        ? l10n.tafsirAllDownloaded
        : l10n.tafsirPartsLeft(
            remaining,
            formatStorageSize(remaining * manager.partBytes),
          );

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
                      reciterDisplayName(manager.reciterName, l10n),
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

/// One part's tafsir: downloads it when it is not on the phone, deletes it
/// when it is, and stops it while it downloads.
class _PartRow extends StatelessWidget {
  final String title;
  final TafsirPart part;
  final String range;
  final bool downloaded;
  final double? progress;
  final VoidCallback? onTap;

  const _PartRow({
    required this.title,
    required this.part,
    required this.range,
    required this.downloaded,
    required this.progress,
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
    final isDownloading = progress != null;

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
              IndexBadge(number: part.number),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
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
                          : range,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              CircularStatusIcon(
                icon: isDownloading
                    ? FlutterRemix.stop_line
                    : downloaded
                    ? FlutterRemix.close_line
                    : FlutterRemix.file_download_line,
                background: downloaded && !isDownloading
                    ? scheme.error
                    : scheme.primaryContainer,
                foreground: downloaded && !isDownloading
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
