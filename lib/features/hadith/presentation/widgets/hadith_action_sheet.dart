import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';

/// Opens the touch-and-hold action sheet for a hadith — five tiles rising
/// from the bottom of the screen: Listen, Meaning, Translate, Note, Tag.
///
/// Mirrors `showAyahActionSheet` exactly — same bottom sheet, same
/// animation recipe, same "close first, then run the action" rule (see
/// [_selectAndClose]) — so long-pressing a hadith feels like the same
/// gesture long-pressing an ayah already does, just with a hadith's own set
/// of actions.
Future<void> showHadithActionSheet(
  BuildContext context, {
  required VoidCallback onListenTap,
  required VoidCallback onMeaningTap,
  required VoidCallback onTranslateTap,
  required VoidCallback onNoteTap,
  required VoidCallback onTagTap,
}) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (context) => _HadithActionSheet(
      onListenTap: onListenTap,
      onMeaningTap: onMeaningTap,
      onTranslateTap: onTranslateTap,
      onNoteTap: onNoteTap,
      onTagTap: onTagTap,
    ),
    sheetAnimationStyle: AnimationStyle(
      duration: AppMotion.duration(context, AppMotion.slow),
      reverseDuration: AppMotion.duration(context, AppMotion.standard),
      curve: AppMotion.enter,
      reverseCurve: AppMotion.exit,
    ),
  );
}

class _HadithActionSheet extends StatelessWidget {
  final VoidCallback onListenTap;
  final VoidCallback onMeaningTap;
  final VoidCallback onTranslateTap;
  final VoidCallback onNoteTap;
  final VoidCallback onTagTap;

  const _HadithActionSheet({
    required this.onListenTap,
    required this.onMeaningTap,
    required this.onTranslateTap,
    required this.onNoteTap,
    required this.onTagTap,
  });

  /// Closes the sheet, then runs [action] — never the other way around, so
  /// the sheet is already gone by the time a tile's own handler opens
  /// another sheet or dialog on top of it (Translate, Note, Tag), rather
  /// than the two racing to both be on screen for a frame.
  static void _selectAndClose(BuildContext context, VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return SafeArea(
      top: false,
      bottom: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          left: AppSpacing.xl,
          right: AppSpacing.xl,
          top: AppSpacing.sm,
          bottom: bottomInset + AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ActionRow(
              tiles: [
                _ActionTile(
                  label: context.l10n.hadithListen,
                  icon: FlutterRemix.volume_up_line,
                  tooltip: context.l10n.hadithListenTooltip,
                  onTap: () => _selectAndClose(context, onListenTap),
                ),
                _ActionTile(
                  label: context.l10n.hadithMeaning,
                  icon: FlutterRemix.headphone_line,
                  tooltip: context.l10n.hadithMeaningTooltip,
                  onTap: () => _selectAndClose(context, onMeaningTap),
                ),
                _ActionTile(
                  label: context.l10n.hadithTranslate,
                  icon: FlutterRemix.translate,
                  tooltip: context.l10n.hadithTranslateTooltip,
                  onTap: () => _selectAndClose(context, onTranslateTap),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            _ActionRow(
              tiles: [
                _ActionTile(
                  label: context.l10n.commonNote,
                  icon: FlutterRemix.file_edit_line,
                  tooltip: context.l10n.hadithNoteTooltip,
                  onTap: () => _selectAndClose(context, onNoteTap),
                ),
                _ActionTile(
                  label: context.l10n.commonTag,
                  icon: FlutterRemix.price_tag_3_line,
                  tooltip: context.l10n.hadithTagTooltip,
                  onTap: () => _selectAndClose(context, onTagTap),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One row of [_ActionTile]s, each given an equal share of the sheet's
/// width via [Expanded] — see `_ActionRow` in `ayah_action_sheet.dart` for
/// why a [Row] rather than a [Wrap].
class _ActionRow extends StatelessWidget {
  final List<_ActionTile> tiles;

  const _ActionRow({required this.tiles});

  @override
  Widget build(BuildContext context) {
    return Row(children: [for (final tile in tiles) Expanded(child: tile)]);
  }
}

/// One tile in the sheet's grid: a tinted square icon button above a short
/// label — the same shape `_ActionTile` in `ayah_action_sheet.dart` uses.
class _ActionTile extends StatelessWidget {
  static const double tileSize = 60;

  final String label;
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _ActionTile({
    required this.label,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: tileSize,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.of(context).tint,
              borderRadius: AppRadius.medium,
            ),
            child: ClipRRect(
              borderRadius: AppRadius.medium,
              child: IconButton(
                padding: EdgeInsets.zero,
                iconSize: AppIconSize.appBar,
                color: scheme.primary,
                tooltip: tooltip,
                icon: Icon(icon),
                onPressed: onTap,
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(color: scheme.onSurface),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
