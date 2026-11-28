import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/edition_badge.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../domain/translation_edition.dart';
import 'translation_provider.dart';

/// Full-screen translation language picker for the standalone Translation
/// reader flow (Tools -> Translation -> Language -> Surah -> Ayahs).
///
/// Downloaded languages are listed first, each with its real on-device
/// status (never assumed — see [TranslationProvider.refreshDownloadStatuses]),
/// followed by every language still to be downloaded. Picking a downloaded
/// language resolves immediately; picking one that isn't downloaded downloads
/// it right here — the row's own ⬇️ turns into a progress spinner — rather
/// than leaving this screen for a separate loading page.
///
/// Distinct from `showTranslationPicker` (a bottom sheet used elsewhere, by
/// the in-reader continuous Translation Mode) so that flow stays untouched.
/// Downloaded editions are ticked or unticked in place; several can be on.
/// Resolves to null — the choice lives in [TranslationProvider.selectedKeys].
class TranslationLanguageScreen extends StatefulWidget {
  const TranslationLanguageScreen({super.key});

  static Future<String?> show(BuildContext context) {
    return Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const TranslationLanguageScreen()),
    );
  }

  @override
  State<TranslationLanguageScreen> createState() =>
      _TranslationLanguageScreenState();
}

class _TranslationLanguageScreenState extends State<TranslationLanguageScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<TranslationProvider>();
      provider.loadEditions();
      provider.refreshDownloadStatuses();
    });
    _search.addListener(() {
      if (_query != _search.text) setState(() => _query = _search.text);
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// A downloaded edition's tap ticks or unticks it — any number can be on at
  /// once, and the reader shows all of them under each ayah. A tap on an
  /// edition that is not downloaded only downloads it: downloading never
  /// selects, so the tick is always the reader's own choice.
  Future<void> _onTap(TranslationEdition edition) async {
    final provider = context.read<TranslationProvider>();
    if (provider.isDownloaded(edition.key)) {
      await provider.toggleEdition(edition.key);
      return;
    }
    // Already downloading (from an earlier tap) — its row already shows that.
    if (provider.statusOf(edition.key) == EditionDownloadStatus.downloading) {
      return;
    }
    await provider.downloadEdition(edition.key);
    if (!mounted) return;
    if (!provider.isDownloaded(edition.key)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.translationDownloadFailed(edition.name)),
        ),
      );
    }
  }

  List<TranslationEdition> _filtered(List<TranslationEdition> editions) {
    final needle = _query.trim().toLowerCase();
    if (needle.isEmpty) return editions;
    return [
      for (final edition in editions)
        if (edition.name.toLowerCase().contains(needle) ||
            edition.language.toLowerCase().contains(needle))
          edition,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TranslationProvider>();
    final selectedKeys = provider.selectedKeys;

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.translationChooseTitle)),
      body: SheetBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.md,
                AppSpacing.xl,
                AppSpacing.sm,
              ),
              child: TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: Theme.of(
                    context,
                  ).colorScheme.surfaceContainerHighest,
                  prefixIcon: const Icon(FlutterRemix.search_line),
                  hintText: context.l10n.commonSearchLanguageOrTranslator,
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(FlutterRemix.close_line),
                          onPressed: () => _search.clear(),
                        ),
                  border: const OutlineInputBorder(
                    borderRadius: AppRadius.medium,
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Expanded(child: _body(provider, selectedKeys)),
          ],
        ),
      ),
    );
  }

  Widget _body(TranslationProvider provider, List<String> selectedKeys) {
    final editions = provider.editions;

    if (provider.editionsLoading && editions == null) {
      return const LoadingView();
    }
    if (editions == null) {
      return _ErrorRetry(onRetry: () => provider.loadEditions(force: true));
    }

    final filtered = _filtered(editions);
    if (filtered.isEmpty) {
      return Center(
        child: Text(
          context.l10n.commonNoTranslationsMatch(_query.trim()),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }

    final downloaded = <TranslationEdition>[];
    final notDownloaded = <TranslationEdition>[];
    for (final edition in filtered) {
      (provider.isDownloaded(edition.key) ? downloaded : notDownloaded).add(
        edition,
      );
    }

    final rows = <Widget>[];
    if (downloaded.isNotEmpty) {
      rows.add(
        _SectionHeader(
          label: context.l10n.commonDownloaded,
          count: downloaded.length,
        ),
      );
      for (final edition in downloaded) {
        rows.add(
          _LanguageStatusTile(
            edition: edition,
            isSelected: selectedKeys.contains(edition.key),
            status: provider.statusOf(edition.key),
            progress: provider.downloadProgress(edition.key),
            hasError: provider.downloadError(edition.key) != null,
            onTap: () => _onTap(edition),
          ),
        );
      }
    }
    if (notDownloaded.isNotEmpty) {
      rows.add(
        _SectionHeader(
          label: context.l10n.translationAvailableToDownload,
          count: notDownloaded.length,
        ),
      );
      for (final edition in notDownloaded) {
        rows.add(
          _LanguageStatusTile(
            edition: edition,
            isSelected: selectedKeys.contains(edition.key),
            status: provider.statusOf(edition.key),
            progress: provider.downloadProgress(edition.key),
            hasError: provider.downloadError(edition.key) != null,
            onTap: () => _onTap(edition),
          ),
        );
      }
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
      children: rows,
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String label;
  final int count;

  const _SectionHeader({required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          Text(
            label,
            style: theme.textTheme.titleSmall?.copyWith(color: scheme.primary),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            '$count',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Divider(color: scheme.outlineVariant)),
        ],
      ),
    );
  }
}

/// A language row for the standalone Translation flow: the same badge and
/// title layout as the reader's [TranslationListTile], but trailing on the
/// language's real on-device download status rather than a plain selection
/// radio — downloaded, downloading (with progress), or not downloaded.
class _LanguageStatusTile extends StatelessWidget {
  final TranslationEdition edition;
  final bool isSelected;
  final EditionDownloadStatus status;
  final (int, int)? progress;
  final bool hasError;
  final VoidCallback onTap;

  const _LanguageStatusTile({
    required this.edition,
    required this.isSelected,
    required this.status,
    required this.progress,
    required this.hasError,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final badge = edition.languageIso.isEmpty
        ? '??'
        : edition.languageIso
              .substring(0, edition.languageIso.length.clamp(0, 3))
              .toUpperCase();

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Material(
        color: isSelected
            ? scheme.primary.withValues(alpha: 0.10)
            : Colors.transparent,
        borderRadius: AppRadius.medium,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: [
                EditionBadge(code: badge, selected: isSelected),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        edition.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        edition.subtitle ??
                            (edition.isRtl
                                ? context.l10n.commonRightToLeft(
                                    edition.language,
                                  )
                                : edition.language),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                _StatusIndicator(
                  status: status,
                  isSelected: isSelected,
                  progress: progress,
                  hasError: hasError,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusIndicator extends StatelessWidget {
  final EditionDownloadStatus status;
  final bool isSelected;
  final (int, int)? progress;
  final bool hasError;

  const _StatusIndicator({
    required this.status,
    required this.isSelected,
    required this.progress,
    required this.hasError,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    switch (status) {
      case EditionDownloadStatus.downloaded:
        // Downloaded is the row's section; the tick is the reader's choice.
        return Icon(
          isSelected
              ? FlutterRemix.checkbox_circle_fill
              : FlutterRemix.checkbox_blank_circle_line,
          size: AppIconSize.listInline,
          color: isSelected ? scheme.primary : scheme.outlineVariant,
        );
      case EditionDownloadStatus.downloading:
        final fraction = progress != null && progress!.$2 > 0
            ? progress!.$1 / progress!.$2
            : null;
        return SizedBox(
          width: AppIconSize.listInline,
          height: AppIconSize.listInline,
          child: CircularProgressIndicator(value: fraction, strokeWidth: 2.5),
        );
      case EditionDownloadStatus.notDownloaded:
        // A retry after a failed attempt is still the same ⬇️, just tinted
        // to say the last one didn't land — tapping it tries again.
        return Icon(
          FlutterRemix.download_2_line,
          size: AppIconSize.listInline,
          color: hasError ? scheme.error : scheme.onSurfaceVariant,
        );
    }
  }
}

class _ErrorRetry extends StatelessWidget {
  final VoidCallback onRetry;

  const _ErrorRetry({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              FlutterRemix.cloud_off_line,
              size: AppSizes.minTapTarget,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              context.l10n.commonCantLoadTranslations,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.tonal(
              onPressed: onRetry,
              child: Text(context.l10n.commonTryAgain),
            ),
          ],
        ),
      ),
    );
  }
}
