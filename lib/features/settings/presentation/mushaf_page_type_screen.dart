import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/mushaf_colors.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../quran/data/mushaf_edition_downloader.dart';
import '../../quran/data/mushaf_page_store.dart';
import '../../quran/data/page_raster.dart';
import '../../quran/presentation/page_fit.dart';
import '../domain/mushaf_page_type.dart';
import 'reading_preferences_provider.dart';
import 'settings_labels.dart';

/// Choose the Mushaf the reader's pages come from.
///
/// One Mushaf per screen, its page shown as large as the screen allows — the
/// same page in each (the last three Surahs, page 604), so swiping from one to
/// the other is turning between two printed copies. A switch at the top names
/// the two and follows the swipe; the panel at the foot says what the Mushaf
/// on screen is, where it stands on this device, and the one thing to do with
/// it. Choosing one that is ready — or the moment a download finishes — goes
/// straight back to reading, at the page the reader was on, in the new
/// Mushaf.
class MushafPageTypeScreen extends StatefulWidget {
  const MushafPageTypeScreen({super.key});

  /// The page both previews show: Surahs al-Ikhlas, al-Falaq and an-Nas.
  static const int previewPage = 604;

  @override
  State<MushafPageTypeScreen> createState() => _MushafPageTypeScreenState();
}

class _MushafPageTypeScreenState extends State<MushafPageTypeScreen> {
  late final MushafEditionDownloader _downloader;
  late final PageController _pages;
  late MushafPageType _shown;

  /// True while a download started here should open the reader in the
  /// Madani Mushaf the moment it is whole.
  bool _useWhenReady = false;

  @override
  void initState() {
    super.initState();
    _shown = context.read<ReadingPreferencesProvider>().pageType;
    _pages = PageController(initialPage: MushafPageType.values.indexOf(_shown));
    _downloader = context.read<MushafEditionDownloader>();
    unawaited(_downloader.loadSize());
    unawaited(_downloader.checkForUpdate());
    _downloader.addListener(_onDownloadChanged);
  }

  @override
  void dispose() {
    _downloader.removeListener(_onDownloadChanged);
    _pages.dispose();
    super.dispose();
  }

  void _onDownloadChanged() {
    if (_useWhenReady && _downloader.isInstalled) {
      _useWhenReady = false;
      unawaited(_useAndRead(MushafPageType.madani));
    }
  }

  void _show(MushafPageType type) {
    if (type == _shown) return;
    setState(() => _shown = type);
    unawaited(
      _pages.animateToPage(
        MushafPageType.values.indexOf(type),
        duration: AppMotion.duration(context, AppMotion.slow),
        curve: AppMotion.emphasized,
      ),
    );
  }

  /// Switches to [type] and goes back to reading: the reader opens at the
  /// page it was on, now in [type].
  Future<void> _useAndRead(MushafPageType type) async {
    final store = context.read<MushafPageStore>();
    final preferences = context.read<ReadingPreferencesProvider>();
    if (!await store.usePageType(type)) return;
    await preferences.setPageType(type);
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _download() {
    _useWhenReady = true;
    unawaited(_downloader.start());
  }

  void _cancel() {
    _useWhenReady = false;
    _downloader.cancel();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final inUse = context.watch<ReadingPreferencesProvider>().pageType;
    final downloader = context.watch<MushafEditionDownloader>();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsPageType)),
      body: SheetBody(
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.xl,
                  AppSpacing.xl,
                  AppSpacing.md,
                ),
                child: _TypeSwitch(
                  shown: _shown,
                  inUse: inUse,
                  onChanged: _show,
                ),
              ),
              Expanded(
                child: PageView(
                  key: const Key('page-type-pages'),
                  controller: _pages,
                  onPageChanged: (index) =>
                      setState(() => _shown = MushafPageType.values[index]),
                  children: [
                    for (final type in MushafPageType.values)
                      Padding(
                        key: ValueKey('page-type-row-${type.name}'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xl,
                          vertical: AppSpacing.sm,
                        ),
                        child: _PagePreview(type: type),
                      ),
                  ],
                ),
              ),
              _Panel(
                type: _shown,
                inUse: _shown == inUse,
                downloader: downloader,
                onUse: () => unawaited(_useAndRead(_shown)),
                onDownload: _download,
                onCancel: _cancel,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The two Mushafs by name, side by side: the one on screen filled, the one
/// in use carrying a check. Follows the swipe, and turns the page when
/// tapped.
class _TypeSwitch extends StatelessWidget {
  final MushafPageType shown;
  final MushafPageType inUse;
  final ValueChanged<MushafPageType> onChanged;

  const _TypeSwitch({
    required this.shown,
    required this.inUse,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: colors.tint,
        borderRadius: AppRadius.pill,
      ),
      child: Row(
        children: [
          for (final type in MushafPageType.values)
            Expanded(
              child: Semantics(
                button: true,
                selected: type == shown,
                child: GestureDetector(
                  key: ValueKey('page-type-switch-${type.name}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(type),
                  child: AnimatedContainer(
                    duration: AppMotion.duration(context, AppMotion.fast),
                    curve: Curves.easeOut,
                    height: AppSizes.minTapTarget,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: type == shown
                          ? colors.actionFill
                          : Colors.transparent,
                      borderRadius: AppRadius.pill,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (type == inUse) ...[
                          Icon(
                            FlutterRemix.checkbox_circle_fill,
                            size: 16,
                            color: type == shown
                                ? colors.onActionFill
                                : scheme.primary,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                        ],
                        Flexible(
                          child: Text(
                            type.label(l10n),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: type == shown
                                  ? colors.onActionFill
                                  : scheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Page 604 as [type] prints it, as large as the screen allows at its own
/// shape, on the Mushaf's paper. Space is held while it loads, so nothing
/// moves when it arrives; it fades in over the paper.
class _PagePreview extends StatelessWidget {
  final MushafPageType type;

  const _PagePreview({required this.type});

  @override
  Widget build(BuildContext context) {
    final mushaf = MushafColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return FutureBuilder<PageRaster>(
      future: context.read<MushafPageStore>().previewPage(
        type,
        MushafPageTypeScreen.previewPage,
      ),
      builder: (context, snapshot) {
        final raster = snapshot.data;
        final failed =
            snapshot.connectionState == ConnectionState.done && raster == null;
        final ratio = raster == null ? 0.5 : raster.width / raster.height;
        return Center(
          child: AspectRatio(
            aspectRatio: ratio,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: mushaf.pageBackground,
                borderRadius: AppRadius.medium,
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: AnimatedOpacity(
                      opacity: raster == null ? 0 : 1,
                      duration: AppMotion.duration(context, AppMotion.standard),
                      curve: Curves.easeOut,
                      child: raster == null
                          ? const SizedBox.shrink()
                          : CustomPaint(
                              painter: _PreviewPainter(
                                raster: raster,
                                ink: mushaf.pageInk,
                              ),
                            ),
                    ),
                  ),
                  if (failed)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Text(
                          context.l10n.mushafPageTypePreviewUnavailable,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ),
                    )
                  else if (raster == null)
                    const Center(
                      child: SizedBox.square(
                        dimension: AppSizes.inlineSpinner,
                        child: CircularProgressIndicator(
                          strokeWidth: AppSizes.inlineSpinnerStroke,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PreviewPainter extends CustomPainter {
  final PageRaster raster;
  final Color ink;

  const _PreviewPainter({required this.raster, required this.ink});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    raster.paint(
      canvas,
      fitPageRect(size, raster.width, raster.height),
      Paint()
        ..filterQuality = FilterQuality.high
        ..colorFilter = inkFilter(raster, ink),
    );
  }

  @override
  bool shouldRepaint(covariant _PreviewPainter old) =>
      old.raster != raster || old.ink != ink;
}

/// The foot of the screen, for the Mushaf on screen: what it is, where it
/// stands, and the one thing to do with it.
class _Panel extends StatelessWidget {
  final MushafPageType type;
  final bool inUse;
  final MushafEditionDownloader downloader;
  final VoidCallback onUse;
  final VoidCallback onDownload;
  final VoidCallback onCancel;

  const _Panel({
    required this.type,
    required this.inUse,
    required this.downloader,
    required this.onUse,
    required this.onDownload,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final needsDownload =
        type == MushafPageType.madani && !downloader.isInstalled;
    final busy = needsDownload && downloader.isBusy;
    final failed =
        needsDownload && downloader.status == MushafEditionStatus.failed;
    final downloading = downloader.status == MushafEditionStatus.downloading;
    final updating =
        type == MushafPageType.madani &&
        downloader.isInstalled &&
        downloader.isUpdating;
    final updateFailed =
        type == MushafPageType.madani &&
        downloader.isInstalled &&
        !downloader.isUpdating &&
        downloader.updateFailed;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.md,
        AppSpacing.xl,
        AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            type.label(l10n),
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            type.detail(l10n),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (busy) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              downloading
                  ? l10n.mushafPageTypeDownloading(
                      (downloader.progress * 100).round(),
                    )
                  : l10n.mushafPageTypeChecking,
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            ClipRRect(
              borderRadius: AppRadius.pill,
              child: LinearProgressIndicator(
                minHeight: 6,
                value: downloading ? downloader.progress : null,
              ),
            ),
          ],
          if (failed) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Icon(
                  FlutterRemix.error_warning_line,
                  size: 18,
                  color: scheme.error,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    l10n.mushafPageTypeFailed,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.error,
                    ),
                  ),
                ),
              ],
            ),
          ],
          // A newer print from the host, arriving while this one is read.
          if (updating) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              l10n.mushafPageTypeUpdating(
                (downloader.updateProgress * 100).round(),
              ),
              key: const Key('page-type-updating'),
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            ClipRRect(
              borderRadius: AppRadius.pill,
              child: LinearProgressIndicator(
                minHeight: 6,
                value: downloader.updateProgress,
              ),
            ),
          ],
          if (updateFailed) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.mushafPageTypeUpdateFailed,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                TextButton(
                  key: const Key('page-type-update-retry'),
                  onPressed: () => unawaited(downloader.checkForUpdate()),
                  child: Text(l10n.commonRetry),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            height: AppSizes.minTapTarget + AppSpacing.sm,
            child: busy
                ? OutlinedButton.icon(
                    key: const Key('page-type-progress'),
                    onPressed: onCancel,
                    icon: const Icon(FlutterRemix.close_line),
                    label: Text(l10n.mushafPageTypeCancel),
                  )
                : _primary(l10n, needsDownload, failed),
          ),
        ],
      ),
    );
  }

  Widget _primary(AppLocalizations l10n, bool needsDownload, bool failed) {
    final (String label, IconData icon, VoidCallback? action) = switch (()) {
      _ when inUse => (
        l10n.mushafPageTypeInUse,
        FlutterRemix.checkbox_circle_line,
        null,
      ),
      _ when needsDownload => (
        switch (_megabytes(downloader.sizeBytes)) {
          final size? => l10n.mushafPageTypeDownloadSize(size),
          null => l10n.mushafPageTypeDownload,
        },
        failed ? FlutterRemix.refresh_line : FlutterRemix.download_2_line,
        onDownload,
      ),
      _ => (l10n.mushafPageTypeUse, FlutterRemix.book_open_line, onUse),
    };
    return FilledButton.icon(
      key: const Key('page-type-action'),
      onPressed: action,
      icon: Icon(icon),
      label: Text(label),
    );
  }
}

/// [bytes] as whole megabytes ("260 MB"), or null when unknown.
String? _megabytes(int? bytes) =>
    bytes == null ? null : '${(bytes / (1024 * 1024)).round()} MB';
