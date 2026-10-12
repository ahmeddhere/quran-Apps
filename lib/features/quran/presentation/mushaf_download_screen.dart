import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/mushaf_colors.dart';
import '../../../core/utils/keep_screen_awake.dart';
import '../../../l10n/l10n.dart';
import '../data/mushaf_download_controller.dart';

/// The first-run gate: while every Mushaf page is being downloaded from the
/// `quran-image` server and cached to disk, this is the only thing on screen.
/// It clears itself once [MushafDownloadController] reports
/// [MushafDownloadStatus.complete] — see `QuranApp`, which swaps in the real
/// app then.
///
/// One screen, one number. Every phase — finding what is already saved,
/// fetching the pages, checking them, and a run that stalled — shows the same
/// three things in the same three places: a percentage, a bar, and an
/// `N / 604 pages` count. Only the wording under the title changes, so the
/// screen never reshuffles itself while it is being watched. A stalled run adds
/// a Retry button, in a slot that is reserved at all times so nothing moves
/// when it appears.
///
/// The percentage is download progress while fetching and verification
/// progress while checking (see [MushafDownloadController.percent]) — so it
/// always means "how far through the current phase", and never sits at 100%
/// while work is still going on.
///
/// Both the number and the bar ease to each new value through [AppMotion],
/// which collapses to no motion when the platform asks for reduced motion.
class MushafDownloadScreen extends StatelessWidget {
  const MushafDownloadScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final download = context.watch<MushafDownloadController>();
    final colors = MushafColors.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final failed = download.status == MushafDownloadStatus.failed;

    final motion = AppMotion.duration(context, AppMotion.slow);
    final target = (download.percent / 100).clamp(0.0, 1.0);

    // The reader is unreachable until this finishes, so the user has nothing to
    // do but watch — and a 604-page download runs for minutes. Holding the
    // screen awake keeps the OS from dimming out and then throttling the
    // download in the background. Same widget, same reason, as the reader.
    return KeepScreenAwake(
      child: Scaffold(
        backgroundColor: colors.pageBackground,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xxl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.l10n.mushafDownloadTitle,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: colors.pageInk,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    // Only this line changes between phases.
                    AnimatedSwitcher(
                      duration: AppMotion.duration(context, AppMotion.standard),
                      child: Text(
                        _subtitle(context.l10n, download.status),
                        key: ValueKey(download.status),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    // The number, counting up rather than snapping between the
                    // values a batch of six pages lands on.
                    TweenAnimationBuilder<double>(
                      // begin: 0 so it counts up on its first appearance too;
                      // every later change animates from where it already is.
                      tween: Tween(begin: 0, end: download.percent.toDouble()),
                      duration: motion,
                      curve: AppMotion.enter,
                      builder: (context, value, _) => Text(
                        '${value.round()}%',
                        // Deliberately a small readout rather than the display
                        // size this used to be: the figure is something to
                        // glance at while waiting, not the subject of the
                        // screen, and at display size it dominated the title
                        // above it. Tabular figures either way, so a counting
                        // number does not jitter as its digits change width.
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: colors.pageInk,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: target),
                      duration: motion,
                      curve: AppMotion.enter,
                      builder: (context, value, _) => ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: value,
                          minHeight: 8,
                          backgroundColor: scheme.surfaceContainerHighest,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            failed ? scheme.onSurfaceVariant : scheme.primary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AnimatedSwitcher(
                      duration: AppMotion.duration(context, AppMotion.fast),
                      child: Text(
                        _detail(context.l10n, download),
                        key: ValueKey(_detail(context.l10n, download)),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    // Reserved at all times so the column does not jump when a
                    // run fails and the button appears.
                    const SizedBox(height: AppSpacing.xxl),
                    SizedBox(
                      height: AppSizes.minTapTarget,
                      child: AnimatedSwitcher(
                        duration: AppMotion.duration(context, AppMotion.fast),
                        child: failed
                            ? FilledButton.tonalIcon(
                                key: const ValueKey('retry'),
                                onPressed: download.start,
                                icon: const Icon(FlutterRemix.refresh_line),
                                label: Text(context.l10n.commonRetry),
                              )
                            : const SizedBox.shrink(key: ValueKey('none')),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _subtitle(AppLocalizations l10n, MushafDownloadStatus status) {
    switch (status) {
      case MushafDownloadStatus.checking:
        return l10n.commonPreparing;
      case MushafDownloadStatus.downloading:
        return l10n.mushafDownloadDownloading;
      case MushafDownloadStatus.verifying:
        return l10n.mushafDownloadProcessing;
      case MushafDownloadStatus.failed:
        return l10n.mushafDownloadFailed;
      case MushafDownloadStatus.complete:
        return l10n.mushafDownloadReady;
    }
  }

  /// The count under the bar — always an `N / 604 pages` line so its shape
  /// never changes, with a short trailing clause where one is worth having.
  String _detail(AppLocalizations l10n, MushafDownloadController download) {
    final total = download.totalPages;
    switch (download.status) {
      case MushafDownloadStatus.checking:
        return l10n.mushafPagesProgress(0, total);
      case MushafDownloadStatus.downloading:
        return l10n.mushafPagesProgress(download.downloadedPages, total);
      case MushafDownloadStatus.verifying:
        return l10n.mushafPagesChecked(download.verifiedPages, total);
      case MushafDownloadStatus.failed:
        return l10n.mushafPagesSavedReconnecting(
          download.downloadedPages,
          total,
        );
      case MushafDownloadStatus.complete:
        return l10n.mushafPagesProgress(total, total);
    }
  }
}
