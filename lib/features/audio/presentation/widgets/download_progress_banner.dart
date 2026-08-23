import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../data/download_manager.dart';

/// Shows download progress for the selected reciter, whenever there is
/// anything to show — hidden once a just-finished download's confirmation
/// has had its moment on screen.
///
/// Mounted once, app-wide (alongside [MiniPlayerBar] rather than inside any
/// one screen's body): a download keeps running while the reader navigates
/// between the index and the reader, so progress — and the confirmation once
/// it finishes — has to stay visible in both places, not just the one it was
/// started from.
class DownloadProgressBanner extends StatefulWidget {
  const DownloadProgressBanner({super.key});

  @override
  State<DownloadProgressBanner> createState() =>
      _DownloadProgressBannerState();
}

class _DownloadProgressBannerState extends State<DownloadProgressBanner> {
  /// How long "Download completed" stays up before the banner collapses on
  /// its own — long enough to register, short enough not to linger as chrome
  /// once it's stopped being news.
  static const Duration _completionDisplay = Duration(seconds: 2);

  late final DownloadManager _manager = context.read<DownloadManager>();
  Timer? _completionTimer;
  bool _showingCompletion = false;
  bool _wasComplete = false;

  @override
  void initState() {
    super.initState();
    _wasComplete = _manager.progress.isComplete;
    _manager.addListener(_handleChange);
  }

  @override
  void dispose() {
    _manager.removeListener(_handleChange);
    _completionTimer?.cancel();
    super.dispose();
  }

  /// Fires on every progress tick, not just completion — this is where the
  /// false→true transition is caught, since nothing else observes the
  /// manager continuously enough to notice a change over a single frame.
  void _handleChange() {
    final isComplete = _manager.progress.isComplete;
    if (isComplete && !_wasComplete) {
      _completionTimer?.cancel();
      setState(() => _showingCompletion = true);
      _completionTimer = Timer(_completionDisplay, () {
        if (mounted) setState(() => _showingCompletion = false);
      });
    }
    _wasComplete = isComplete;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<DownloadManager>(
      builder: (context, manager, _) {
        final hasReciter = manager.reciterKey != null;
        final isVisible =
            hasReciter && (!manager.progress.isComplete || _showingCompletion);

        return AnimatedSize(
          duration: AppMotion.duration(context, AppMotion.standard),
          curve: AppMotion.enter,
          alignment: Alignment.topCenter,
          child: !isVisible
              ? const SizedBox(width: double.infinity)
              : _Banner(manager: manager, showingCompletion: _showingCompletion),
        );
      },
    );
  }
}

class _Banner extends StatelessWidget {
  final DownloadManager manager;
  final bool showingCompletion;

  const _Banner({required this.manager, required this.showingCompletion});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (showingCompletion) {
      return Material(
        color: scheme.surfaceContainerHigh,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              Icon(Icons.check_circle, color: scheme.primary, size: 20),
              const SizedBox(width: AppSpacing.sm),
              Text('Download completed', style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
      );
    }

    return Material(
      color: scheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_statusLine(), style: theme.textTheme.bodyMedium),
                  const SizedBox(height: AppSpacing.xs),
                  ClipRRect(
                    borderRadius: AppRadius.small,
                    child: LinearProgressIndicator(
                      value: manager.progress.total == 0
                          ? null
                          : manager.progress.fraction,
                      minHeight: AppSizes.hairline * 2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            _action(context),
          ],
        ),
      ),
    );
  }

  /// "Downloading N/114…" tracks surahs, not the ~6,236 individual ayahs
  /// underneath — a number the reader has an intuition for, the way "surah 24
  /// of 114" already does, where an ayah count would not mean much at a
  /// glance.
  String _statusLine() {
    final progress = manager.progress;
    if (manager.isRunning) {
      return 'Downloading ${manager.currentSurah}/114…';
    }
    if (progress.failed > 0) {
      return 'Download paused · ${progress.failed} ayah${progress.failed == 1 ? '' : 's'} failed';
    }
    return 'Download paused · ${progress.completed}/${progress.total} ayahs';
  }

  Widget _action(BuildContext context) {
    if (manager.isRunning) {
      return IconButton(
        tooltip: 'Cancel',
        icon: const Icon(Icons.close),
        onPressed: manager.cancel,
      );
    }
    if (manager.progress.failed > 0) {
      return TextButton(
        onPressed: manager.retryFailed,
        child: Text('Retry (${manager.progress.failed})'),
      );
    }
    return TextButton(
      onPressed: () {
        final reciterKey = manager.reciterKey;
        if (reciterKey != null) manager.start(reciterKey);
      },
      child: const Text('Resume'),
    );
  }
}
