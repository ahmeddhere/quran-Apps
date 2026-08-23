import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../data/download_manager.dart';
import '../data/everyayah_catalog.dart';
import '../domain/reciter.dart';
import 'reciter_provider.dart';
import 'widgets/reciter_list_tile.dart';

/// Opens the reciter picker as a bottom sheet.
///
/// A purpose-built sheet rather than [showAppMenu]: that sheet's rows model
/// actions and toggles, not a single-select, alphabetically-sectioned list of
/// ~79 reciters. It still opens via `showModalBottomSheet` so it inherits the
/// same `ThemeData.bottomSheetTheme` — dark, rounded top corners — as every
/// other sheet in the app.
Future<void> showReciterPicker(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => const _ReciterPickerSheet(),
    sheetAnimationStyle: AnimationStyle(
      duration: AppMotion.duration(context, AppMotion.slow),
      reverseDuration: AppMotion.duration(context, AppMotion.standard),
      curve: AppMotion.enter,
      reverseCurve: AppMotion.exit,
    ),
  );
}

/// One entry in the picker's flat, sectioned list.
sealed class _Row {
  const _Row();
}

class _Heading extends _Row {
  final String letter;
  const _Heading(this.letter);
}

class _Entry extends _Row {
  final Reciter reciter;
  const _Entry(this.reciter);
}

class _ReciterPickerSheet extends StatefulWidget {
  const _ReciterPickerSheet();

  @override
  State<_ReciterPickerSheet> createState() => _ReciterPickerSheetState();
}

class _ReciterPickerSheetState extends State<_ReciterPickerSheet> {
  /// Built once rather than in every build: the catalog is fixed for the life
  /// of this sheet, and a download's own progress notifications repaint it
  /// while it's open — resorting and regrouping ~79 entries on each of those
  /// would be wasted work.
  late final List<_Row> _rows = _buildRows();

  List<_Row> _buildRows() {
    final sorted = [...EveryAyahCatalog.reciters]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    final rows = <_Row>[];
    String? currentLetter;
    for (final reciter in sorted) {
      final letter = reciter.name.isEmpty
          ? '#'
          : reciter.name[0].toUpperCase();
      if (letter != currentLetter) {
        currentLetter = letter;
        rows.add(_Heading(letter));
      }
      rows.add(_Entry(reciter));
    }
    return rows;
  }

  /// Selecting a reciter never plays anything — it sets them as the active
  /// reciter and, unless every ayah is already on this device, starts
  /// downloading the rest immediately. No confirmation step: picking a
  /// reciter *is* the request to have their recitation on hand.
  Future<void> _selectReciter(BuildContext context, Reciter reciter) async {
    final downloadManager = context.read<DownloadManager>();
    final reciterProvider = context.read<ReciterProvider>();
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();

    await reciterProvider.select(reciter.key);

    final alreadyDownloaded = await downloadManager.isFullyDownloaded(
      reciter.key,
    );
    if (alreadyDownloaded) {
      messenger.showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              Icon(Icons.check_circle, size: 20),
              SizedBox(width: AppSpacing.sm),
              Text('Downloaded'),
            ],
          ),
        ),
      );
      return;
    }

    unawaited(downloadManager.start(reciter.key));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedKey = context.watch<ReciterProvider>().selectedReciterKey;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return SafeArea(
      top: false,
      bottom: false,
      // Tall enough to show several rows of a 79-reciter list without a
      // fixed-height guess; capped so the sheet never covers the status bar.
      child: FractionallySizedBox(
        heightFactor: 0.85,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xl,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text('Select a Reciter', style: theme.textTheme.titleLarge),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.only(bottom: bottomInset + AppSpacing.sm),
                itemCount: _rows.length,
                itemBuilder: (context, index) {
                  final row = _rows[index];
                  return switch (row) {
                    _Heading(:final letter) => _SectionHeading(
                      letter: letter,
                    ),
                    _Entry(:final reciter) => ReciterListTile(
                      reciter: reciter,
                      isSelected: reciter.key == selectedKey,
                      onTap: () => _selectReciter(context, reciter),
                    ),
                  };
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The letter band a run of reciters is grouped under, e.g. "A" over every
/// name starting with it — the same idea as an alphabetized contact list.
class _SectionHeading extends StatelessWidget {
  final String letter;

  const _SectionHeading({required this.letter});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      color: scheme.surfaceContainerHighest,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.sm,
      ),
      child: Text(
        letter,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}
