import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../domain/translation_edition.dart';
import 'translation_provider.dart';
import 'widgets/translation_list_tile.dart';

/// Opens the translation picker as a bottom sheet: the editions QuranEnc
/// offers, grouped by language, with the one being read pinned to the top.
///
/// The list is fetched from the API (and cached — see `TranslationRepository`);
/// this sheet reads it from [TranslationProvider] and triggers a load if it has
/// not happened yet.
Future<void> showTranslationPicker(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _TranslationPickerSheet(),
    sheetAnimationStyle: AnimationStyle(
      duration: AppMotion.duration(context, AppMotion.slow),
      reverseDuration: AppMotion.duration(context, AppMotion.standard),
      curve: AppMotion.enter,
      reverseCurve: AppMotion.exit,
    ),
  );
}

class _TranslationPickerSheet extends StatefulWidget {
  const _TranslationPickerSheet();

  @override
  State<_TranslationPickerSheet> createState() =>
      _TranslationPickerSheetState();
}

class _TranslationPickerSheetState extends State<_TranslationPickerSheet> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<TranslationProvider>().loadEditions();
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

  Future<void> _select(String key) async {
    await context.read<TranslationProvider>().selectEdition(key);
    if (mounted) Navigator.of(context).pop();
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final provider = context.watch<TranslationProvider>();
    final selectedKey = provider.selectedEditionKey;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      bottom: false,
      child: FractionallySizedBox(
        heightFactor: 0.9,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xl,
                AppSpacing.sm,
                AppSpacing.xl,
                AppSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Translation',
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Read the meaning of the verses alongside the Arabic.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xl,
                0,
                AppSpacing.xl,
                AppSpacing.sm,
              ),
              child: TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: scheme.surfaceContainerHighest,
                  prefixIcon: const Icon(FlutterRemix.search_line),
                  hintText: 'Search language or translator',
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
            Expanded(
              child: _body(provider, selectedKey, bottomInset + AppSpacing.xxl),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(
    TranslationProvider provider,
    String? selectedKey,
    double bottomPadding,
  ) {
    final editions = provider.editions;

    if (provider.editionsLoading && editions == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (editions == null) {
      return _ErrorRetry(onRetry: () => provider.loadEditions(force: true));
    }

    final filtered = _filtered(editions);
    if (filtered.isEmpty) {
      return Center(
        child: Text(
          'No translations match "${_query.trim()}".',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }

    final selected = _query.trim().isEmpty
        ? editions.where((e) => e.key == selectedKey).firstOrNull
        : null;

    final rows = <Widget>[];
    if (selected != null) {
      rows.add(const _SectionLabel('Reading now'));
      rows.add(
        TranslationListTile(
          edition: selected,
          isSelected: true,
          onTap: () => Navigator.of(context).pop(),
        ),
      );
      rows.add(const _SectionLabel('All translations'));
    }

    final byLanguage = <String, List<TranslationEdition>>{};
    for (final edition in filtered) {
      (byLanguage[edition.language] ??= []).add(edition);
    }
    for (final entry in byLanguage.entries) {
      rows.add(_LanguageHeader(label: entry.key, count: entry.value.length));
      for (final edition in entry.value) {
        rows.add(
          TranslationListTile(
            edition: edition,
            isSelected: edition.key == selectedKey,
            onTap: () => _select(edition.key),
          ),
        );
      }
    }

    return ListView(
      padding: EdgeInsets.only(bottom: bottomPadding),
      children: rows,
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.xs,
      ),
      child: Text(
        text.toUpperCase(),
        style: theme.textTheme.labelLarge?.copyWith(
          fontSize: 11,
          letterSpacing: 1.4,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _LanguageHeader extends StatelessWidget {
  final String label;
  final int count;

  const _LanguageHeader({required this.label, required this.count});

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
              "Can't load the list of translations.\n"
              'Check your connection and try again.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.tonal(
              onPressed: onRetry,
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
