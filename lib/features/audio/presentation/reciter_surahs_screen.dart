import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/index_badge.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../quran/domain/surah.dart';
import '../../quran/presentation/quran_labels.dart';
import '../data/audio_manager_controller.dart';
import '../data/reciter_download_manager.dart';
import '../domain/reciter.dart';
import '../domain/reciter_names.dart';
import '../domain/surah_download_status.dart';
import 'audio_download_error_message.dart';
import 'widgets/circular_status_icon.dart';

/// One reciter's 114 Surahs, each downloadable or deletable on its own, plus
/// an "Audio Database" row and app bar action that download every Surah at
/// once.
///
/// The downloads themselves belong to [ReciterDownloadManager], which lives
/// as long as the app: leaving this screen leaves them running, and opening
/// it again shows them where they are. Tapping a Surah downloading or waiting
/// stops it, keeping what already arrived; tapping it again carries on.
class ReciterSurahsScreen extends StatefulWidget {
  final Reciter reciter;

  const ReciterSurahsScreen({super.key, required this.reciter});

  @override
  State<ReciterSurahsScreen> createState() => _ReciterSurahsScreenState();
}

class _ReciterSurahsScreenState extends State<ReciterSurahsScreen> {
  late final AudioManagerController _controller;
  late final ReciterDownloadManager _downloads;

  Map<int, SurahDownloadStatus>? _statuses;
  bool _deleting = false;

  /// The manager's [ReciterDownloadManager.revision] the statuses were read
  /// at, and the failures already reported (null is the "all" job).
  int _seenRevision = -1;
  final Set<int?> _reportedFailures = {};
  bool _reportedDatabaseFailure = false;

  int get _reciterId => widget.reciter.id;

  @override
  void initState() {
    super.initState();
    _controller = context.read<AudioManagerController>();
    _downloads = context.read<ReciterDownloadManager>();
    _downloads.addListener(_onDownloadsChanged);
    _seenRevision = _downloads.revision;
    unawaited(_loadStatuses());
  }

  @override
  void dispose() {
    _downloads.removeListener(_onDownloadsChanged);
    super.dispose();
  }

  /// A job ended: re-read what is on disk, and say so if one of this
  /// reciter's failed.
  void _onDownloadsChanged() {
    if (_downloads.revision != _seenRevision) {
      _seenRevision = _downloads.revision;
      unawaited(_loadStatuses());
      final dbFailure = _downloads.databaseFailureOf(_reciterId);
      if (dbFailure == null) {
        _reportedDatabaseFailure = false;
      } else if (!_reportedDatabaseFailure) {
        _reportedDatabaseFailure = true;
        _showError(dbFailure);
      }
      for (final surah in [null, ..._controller.surahs.map((s) => s.number)]) {
        final failure = _downloads.failureOf(_reciterId, surah: surah);
        if (failure == null) {
          _reportedFailures.remove(surah);
        } else if (_reportedFailures.add(surah)) {
          _showError(failure);
        }
      }
    }
    if (mounted) setState(() {});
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

  /// Downloading now, or waiting its turn.
  bool _isActive(int? surah) =>
      _downloads.isDownloading(_reciterId, surah: surah) ||
      _downloads.isQueued(_reciterId, surah: surah);

  void _onSurahTap(Surah surah, SurahDownloadStatus status) {
    if (_isActive(surah.number)) {
      _downloads.cancel(_reciterId, surah: surah.number);
    } else if (status == SurahDownloadStatus.complete) {
      unawaited(_deleteSurah(surah));
    } else {
      _reportedFailures.remove(surah.number);
      _downloads.downloadSurah(widget.reciter, surah);
    }
  }

  void _onAllTap() {
    if (_isActive(null)) {
      _downloads.cancel(_reciterId);
    } else {
      _reportedFailures.remove(null);
      _downloads.downloadAll(widget.reciter);
    }
  }

  Future<void> _deleteSurah(Surah surah) async {
    // Never under a download still writing this reciter's files.
    if (_deleting || _downloads.hasAllJob(_reciterId)) return;
    setState(() => _deleting = true);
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
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final statuses = _statuses;
    final allJob = _downloads.hasAllJob(_reciterId);

    return Scaffold(
      appBar: AppBar(
        title: Text(reciterDisplayName(widget.reciter.name, context.l10n)),
        actions: [
          IconButton(
            icon: const Icon(
              FlutterRemix.download_line,
              size: AppIconSize.appBar,
            ),
            tooltip: context.l10n.audioDownloadAllSurahs,
            onPressed: allJob || statuses == null || _allComplete
                ? null
                : _onAllTap,
          ),
        ],
      ),
      body: SheetBody(
        child: statuses == null
            ? const LoadingView()
            : ListView.builder(
                itemCount: _controller.surahs.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0 &&
                      _controller.hasTimingDatabase(widget.reciter)) {
                    final downloaded = _controller.isTimingDatabaseDownloaded(
                      widget.reciter,
                    );
                    return _TimingDatabaseRow(
                      downloaded: downloaded,
                      downloading: _downloads.isDownloadingDatabase(_reciterId),
                      queued: _downloads.isDatabaseQueued(_reciterId),
                      failed: _downloads.databaseFailureOf(_reciterId) != null,
                      progress: _downloads.databaseProgressOf(_reciterId),
                      onTap: downloaded
                          ? null
                          : () => _downloads.downloadDatabase(widget.reciter),
                    );
                  }
                  if (index == 0) {
                    return _AudioDatabaseRow(
                      allComplete: _allComplete,
                      downloading: _downloads.isDownloading(_reciterId),
                      queued: _downloads.isQueued(_reciterId),
                      failed: _downloads.failureOf(_reciterId) != null,
                      progress: _downloads.progressOf(_reciterId),
                      onTap: _allComplete ? null : _onAllTap,
                    );
                  }
                  final surah = _controller.surahs[index - 1];
                  final status =
                      statuses[surah.number] ?? SurahDownloadStatus.none;
                  final complete = status == SurahDownloadStatus.complete;
                  // A Surah an "all" run is fetching is that run's to stop,
                  // and one already on disk is not deleted under it.
                  final lockedByAll = allJob && !_isActive(surah.number);
                  final bytes = _downloads.bytesOf(_reciterId);
                  return _SurahManagerRow(
                    surah: surah,
                    status: status,
                    bytes: bytes?.surah == surah.number ? bytes : null,
                    progress: _downloads.progressOf(
                      _reciterId,
                      surah: surah.number,
                    ),
                    queued: _downloads.isQueued(
                      _reciterId,
                      surah: surah.number,
                    ),
                    failed:
                        !complete &&
                        _downloads.failureOf(_reciterId, surah: surah.number) !=
                            null,
                    onTap: _deleting || lockedByAll
                        ? null
                        : () => _onSurahTap(surah, status),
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
  final bool queued;
  final bool failed;
  final double? progress;
  final VoidCallback? onTap;

  const _AudioDatabaseRow({
    required this.allComplete,
    required this.downloading,
    required this.queued,
    required this.failed,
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
        ? localizeDigits(
            context.l10n.audioDownloadingPercent(
              ((progress ?? 0) * 100).round(),
            ),
            context.l10n,
          )
        : queued
        ? context.l10n.audioDownloadQueued
        : allComplete
        ? context.l10n.audioAllSurahsDownloaded
        : failed
        ? context.l10n.audioDownloadTapToRetry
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

  /// The surah file's bytes while it downloads, when the server gives them.
  final ({int surah, int received, int? total})? bytes;
  final double? progress;
  final bool queued;
  final bool failed;
  final VoidCallback? onTap;

  const _SurahManagerRow({
    required this.surah,
    required this.status,
    this.bytes,
    required this.progress,
    required this.queued,
    required this.failed,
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
    final bytes = this.bytes;

    final subtitle = bytes != null && bytes.total != null
        ? localizeDigits(
            context.l10n.audioDownloadedMbOfSurah(
              _megabytes(bytes.received),
              _megabytes(bytes.total!),
              bytes.surah,
            ),
            context.l10n,
          )
        : isDownloading
        ? localizeDigits(
            context.l10n.audioDownloadingPercent((progress! * 100).round()),
            context.l10n,
          )
        : queued
        ? context.l10n.audioDownloadQueued
        : isComplete
        ? context.l10n.audioDeleteSurah
        : failed
        ? context.l10n.audioDownloadTapToRetry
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
                    // Two lines: "Downloaded 34.8 MB / 41.0 MB of surah 3"
                    // does not fit one beside the button on a narrow phone.
                    Text(subtitle, maxLines: 2, style: muted),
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

/// [bytes] in MB with one decimal, e.g. `41.0`.
String _megabytes(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

/// A gapless reciter's quran.app timing database: downloaded once, then it
/// times every ayah for highlighting and seeking (see
/// `QuranAppTimingDatabase`).
class _TimingDatabaseRow extends StatelessWidget {
  final bool downloaded;
  final bool downloading;
  final bool queued;
  final bool failed;
  final double? progress;
  final VoidCallback? onTap;

  const _TimingDatabaseRow({
    required this.downloaded,
    required this.downloading,
    required this.queued,
    required this.failed,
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
        ? localizeDigits(
            context.l10n.audioDownloadingPercent(
              ((progress ?? 0) * 100).round(),
            ),
            context.l10n,
          )
        : queued
        ? context.l10n.audioDownloadQueued
        : downloaded
        ? context.l10n.audioDatabaseDownloaded
        : failed
        ? context.l10n.audioDownloadTapToRetry
        : context.l10n.audioDownloadDatabase;

    return InkWell(
      onTap: downloading || queued ? null : onTap,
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
                icon: downloaded
                    ? FlutterRemix.check_line
                    : FlutterRemix.database_2_line,
                background: downloaded
                    ? scheme.primary
                    : scheme.primaryContainer,
                foreground: downloaded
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
