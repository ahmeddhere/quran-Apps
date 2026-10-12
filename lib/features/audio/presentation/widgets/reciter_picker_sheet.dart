import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../l10n/l10n.dart';
import '../../data/audio_download_controller.dart';
import '../../data/audio_manager_controller.dart';
import '../../data/playback_state_repository.dart';
import '../../data/reciter_selection_controller.dart';
import '../../domain/playback_state.dart';
import '../../domain/reciter.dart';

/// The "Select a Qari" picker, opened as a bottom sheet: every reciter,
/// grouped by whether their audio is already downloaded to this device, with
/// the currently active one checked off. Opens via `showModalBottomSheet` so
/// it inherits the app's `ThemeData.bottomSheetTheme` — dark, rounded top
/// corners — like every other sheet.
///
/// Picking a reciter always calls [ReciterSelectionController.selectReciter]
/// to switch [PlaybackStateRepository] onto them. When this sheet was opened
/// with a [pageNumber] — the mini player's own entry point — and the newly
/// active reciter isn't already sounding, it also starts playback of that
/// page via [AudioDownloadController.playCurrentPage], downloading first if
/// this device doesn't have it yet. Opened without a [pageNumber] (the
/// reader's own reciter bar), selecting only switches the reciter and starts
/// nothing, exactly as [ReciterSelectionController.selectReciter] does on its
/// own.
class ReciterPickerSheet extends StatefulWidget {
  const ReciterPickerSheet({super.key, this.pageNumber});

  final int? pageNumber;

  static Future<void> show(BuildContext context, {int? pageNumber}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ReciterPickerSheet(pageNumber: pageNumber),
      sheetAnimationStyle: AnimationStyle(
        duration: AppMotion.duration(context, AppMotion.slow),
        reverseDuration: AppMotion.duration(context, AppMotion.standard),
        curve: AppMotion.enter,
        reverseCurve: AppMotion.exit,
      ),
    );
  }

  @override
  State<ReciterPickerSheet> createState() => _ReciterPickerSheetState();
}

class _ReciterPickerSheetState extends State<ReciterPickerSheet> {
  late final AudioManagerController _manager;
  late final Future<Set<int>> _downloadedIds;

  @override
  void initState() {
    super.initState();
    _manager = context.read<AudioManagerController>();
    _downloadedIds = _manager.reciterIdsWithDownloads();
  }

  Future<void> _selectReciter(Reciter reciter) async {
    final selection = context.read<ReciterSelectionController>();
    final playbackState = context.read<PlaybackStateRepository>();
    final downloadController = context.read<AudioDownloadController>();
    final pageNumber = widget.pageNumber;
    final alreadyPlaying = playbackState.value.state == PlaybackState.playing;

    Navigator.of(context).pop();

    await selection.selectReciter(reciter);
    if (pageNumber == null || alreadyPlaying) return;
    await downloadController.playCurrentPage(pageNumber);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeReciter = context
        .read<ReciterSelectionController>()
        .activeReciter;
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
                AppSpacing.md,
                AppSpacing.xl,
                AppSpacing.sm,
              ),
              child: Text(
                context.l10n.audioSelectReciterTitle,
                style: theme.textTheme.titleLarge,
              ),
            ),
            Expanded(
              child: FutureBuilder<Set<int>>(
                future: _downloadedIds,
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const LoadingView();
                  }
                  final downloadedIds = snapshot.data!;
                  final allReciters = _manager.allReciters;
                  final downloaded = [
                    for (final reciter in allReciters)
                      if (downloadedIds.contains(reciter.id)) reciter,
                  ];
                  final others = [
                    for (final reciter in allReciters)
                      if (!downloadedIds.contains(reciter.id)) reciter,
                  ];

                  return ListView(
                    padding: EdgeInsets.only(
                      bottom: bottomInset + AppSpacing.sm,
                    ),
                    children: [
                      if (downloaded.isNotEmpty) ...[
                        SectionHeader(context.l10n.commonDownloaded),
                        for (final reciter in downloaded)
                          _ReciterRow(
                            reciter: reciter,
                            isSelected: reciter == activeReciter,
                            isDownloaded: true,
                            onTap: () => _selectReciter(reciter),
                          ),
                      ],
                      if (others.isNotEmpty) ...[
                        SectionHeader(
                          downloaded.isEmpty
                              ? context.l10n.audioAllReciters
                              : context.l10n.audioNotDownloaded,
                        ),
                        for (final reciter in others)
                          _ReciterRow(
                            reciter: reciter,
                            isSelected: reciter == activeReciter,
                            isDownloaded: false,
                            onTap: () => _selectReciter(reciter),
                          ),
                      ],
                    ],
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

class _ReciterRow extends StatelessWidget {
  const _ReciterRow({
    required this.reciter,
    required this.isSelected,
    required this.isDownloaded,
    required this.onTap,
  });

  final Reciter reciter;
  final bool isSelected;
  final bool isDownloaded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      onTap: onTap,
      selected: isSelected,
      leading: Icon(
        isDownloaded ? FlutterRemix.download_2_fill : FlutterRemix.cloud_line,
        color: isDownloaded ? scheme.primary : scheme.onSurfaceVariant,
      ),
      title: Text(reciter.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: isSelected
          ? Icon(FlutterRemix.check_line, color: scheme.primary)
          : null,
    );
  }
}
