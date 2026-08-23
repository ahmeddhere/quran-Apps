import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../data/translation_catalog.dart';
import 'translation_provider.dart';
import 'widgets/translation_list_tile.dart';

/// Opens translation settings as a bottom sheet: a single-select list of
/// translation editions, mirroring the reciter picker's own sheet.
///
/// Choosing an edition here only records the reader's preference — no
/// translation text is fetched or shown alongside the Mushaf yet.
Future<void> showTranslationPicker(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => const _TranslationPickerSheet(),
    sheetAnimationStyle: AnimationStyle(
      duration: AppMotion.duration(context, AppMotion.slow),
      reverseDuration: AppMotion.duration(context, AppMotion.standard),
      curve: AppMotion.enter,
      reverseCurve: AppMotion.exit,
    ),
  );
}

class _TranslationPickerSheet extends StatelessWidget {
  const _TranslationPickerSheet();

  Future<void> _selectEdition(BuildContext context, String key) async {
    await context.read<TranslationProvider>().select(key);
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedKey = context
        .watch<TranslationProvider>()
        .selectedTranslationKey;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return SafeArea(
      top: false,
      bottom: false,
      child: FractionallySizedBox(
        heightFactor: 0.85,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xl,
                AppSpacing.lg,
                AppSpacing.xl,
                AppSpacing.sm,
              ),
              child: Text(
                'Translation',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.only(bottom: bottomInset + AppSpacing.sm),
                itemCount: TranslationCatalog.editions.length,
                itemBuilder: (context, index) {
                  final edition = TranslationCatalog.editions[index];
                  return TranslationListTile(
                    edition: edition,
                    isSelected: edition.key == selectedKey,
                    onTap: () => _selectEdition(context, edition.key),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
