import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../data/everyayah_catalog.dart';
import '../../data/playback_controller.dart';
import '../../domain/reciter.dart';
import '../reciter_picker_sheet.dart';
import '../reciter_provider.dart';

/// The app-wide mini player: reciter name, a play/pause button, and a
/// chevron back into the reciter sheet. Mounted as every screen's
/// `bottomNavigationBar`, so it survives navigation between the index and the
/// reader the way a music app's mini player survives switching tabs.
///
/// Always on screen, even before a reciter has been chosen — it is the one
/// place that opens the reciter sheet, so there has to be something to tap
/// before a reciter exists, not just once one is already playing.
class MiniPlayerBar extends StatelessWidget {
  const MiniPlayerBar({super.key});

  static String? _reciterName(String? reciterKey) {
    if (reciterKey == null) return null;
    for (final Reciter reciter in EveryAyahCatalog.reciters) {
      if (reciter.key == reciterKey) return reciter.name;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final reciterKey = context.watch<ReciterProvider>().selectedReciterKey;
    if (reciterKey == null) return const _ChooseReciterBar();

    return Consumer<PlaybackController>(
      builder: (context, playback, _) {
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final reciterName = _reciterName(reciterKey) ?? reciterKey;

        return Material(
          color: scheme.surfaceContainerHighest,
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: AppSizes.bandRowHeight,
              child: Row(
                children: [
                  const SizedBox(width: AppSpacing.sm),
                  IconButton(
                    tooltip: playback.isPlaying ? 'Pause' : 'Play',
                    iconSize: 32,
                    icon: Icon(
                      playback.isPlaying
                          ? Icons.pause_circle_filled
                          : Icons.play_circle_filled,
                      color: scheme.primary,
                    ),
                    onPressed: () => playback.toggle(reciterKey),
                  ),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          reciterName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: scheme.onSurface,
                          ),
                        ),
                        Text(
                          playback.stalledOnMissingAudio
                              ? 'Not downloaded yet'
                              : 'Surah ${playback.currentSurah} · Ayah ${playback.currentAyah}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Change reciter',
                    icon: const Icon(Icons.keyboard_arrow_down),
                    onPressed: () => showReciterPicker(context),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The bar's empty state, shown before any reciter has been chosen — the
/// whole row opens the same sheet the chevron does once one has, since
/// there is nothing else on it yet worth a narrower tap target.
class _ChooseReciterBar extends StatelessWidget {
  const _ChooseReciterBar();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      color: scheme.surfaceContainerHighest,
      child: InkWell(
        onTap: () => showReciterPicker(context),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: AppSizes.bandRowHeight,
            child: Row(
              children: [
                const SizedBox(width: AppSpacing.lg),
                Icon(Icons.record_voice_over, color: scheme.onSurfaceVariant),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    'Choose a reciter',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                Icon(
                  Icons.keyboard_arrow_down,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
