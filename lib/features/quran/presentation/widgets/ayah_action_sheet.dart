import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../../audio/data/audio_download_controller.dart';
import '../../../audio/data/playback_state_repository.dart';
import '../../../audio/domain/playback_state.dart';
import '../../../audio/presentation/widgets/play_pause_button.dart';
import 'ayah_highlight_layer.dart' show SelectedAyah;

/// Opens the touch-and-hold action sheet for [ayah] — three rows of tiles
/// (Tilawa, Tafsir, Tarjuma; the three memorisation tiles — Tasmee', Subac,
/// Hifz; Share, Tag, Note) rising from the bottom of the screen, replacing
/// the small floating pill that used to hover over the selected verse.
///
/// A bottom sheet keeps every long-press action reachable with the thumb
/// regardless of where on the page the verse sits — the old pill could land
/// right under the reader's finger near the top of the Mushaf. It also
/// matches every other menu in the app (see `showAppMenu`), all built on the
/// same [BottomSheetThemeData].
///
/// Every tile closes the sheet the moment it is tapped, the same rule
/// [showAppMenu]'s own rows follow — see [_selectAndClose] — so a reader is
/// never left staring at the sheet wondering whether the tap registered.
/// Each callback is handed to *this* function already bound to [ayah], and
/// is expected to run against a `BuildContext` that outlives the sheet (the
/// page's own [AyahHighlightLayerState]), not the sheet's own — the sheet is
/// gone by the time most of these actually do anything.
///
/// Resolves once the sheet itself is dismissed — a tile tap, a swipe down, a
/// tap on the scrim, or [AyahHighlightLayerState] popping it for a new
/// selection — which is the caller's cue to clear the selection wash.
Future<void> showAyahActionSheet(
  BuildContext context, {
  required SelectedAyah ayah,
  required VoidCallback onPlayTap,
  required VoidCallback onTafsirTap,
  required VoidCallback onTranslateTap,
  required VoidCallback onTasmeeTap,
  required VoidCallback onSubacTap,
  required VoidCallback onHifzTap,
  required VoidCallback onShareTap,
  required VoidCallback onTagTap,
  required VoidCallback? onNoteTap,
}) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (context) => _AyahActionSheet(
      ayah: ayah,
      onPlayTap: onPlayTap,
      onTafsirTap: onTafsirTap,
      onTranslateTap: onTranslateTap,
      onTasmeeTap: onTasmeeTap,
      onSubacTap: onSubacTap,
      onHifzTap: onHifzTap,
      onShareTap: onShareTap,
      onTagTap: onTagTap,
      onNoteTap: onNoteTap,
    ),
    sheetAnimationStyle: AnimationStyle(
      duration: AppMotion.duration(context, AppMotion.slow),
      reverseDuration: AppMotion.duration(context, AppMotion.standard),
      curve: AppMotion.enter,
      reverseCurve: AppMotion.exit,
    ),
  );
}

class _AyahActionSheet extends StatelessWidget {
  final SelectedAyah ayah;
  final VoidCallback onPlayTap;
  final VoidCallback onTafsirTap;
  final VoidCallback onTranslateTap;
  final VoidCallback onTasmeeTap;
  final VoidCallback onSubacTap;
  final VoidCallback onHifzTap;
  final VoidCallback onShareTap;
  final VoidCallback onTagTap;
  final VoidCallback? onNoteTap;

  const _AyahActionSheet({
    required this.ayah,
    required this.onPlayTap,
    required this.onTafsirTap,
    required this.onTranslateTap,
    required this.onTasmeeTap,
    required this.onSubacTap,
    required this.onHifzTap,
    required this.onShareTap,
    required this.onTagTap,
    required this.onNoteTap,
  });

  /// Closes the sheet, then runs [action] — never the other way around, so
  /// the sheet is already gone by the time a tile's own handler opens
  /// another sheet or dialog on top of it (Tarjuma, Tag, Note), rather than
  /// the two racing to both be on screen for a frame. A null [action] (Note,
  /// with no resolved word) still closes the sheet on its own —
  /// [_IconTileButton] disables the tile itself in that case, so this is
  /// never actually hit with one, but there is nothing for it to do either
  /// way.
  static void _selectAndClose(BuildContext context, VoidCallback? action) {
    Navigator.of(context).pop();
    action?.call();
  }

  @override
  Widget build(BuildContext context) {
    final playbackStatus = context.watch<PlaybackStateRepository>().value;
    final currentAyah = playbackStatus.currentAyah;
    final isPlaying =
        playbackStatus.state == PlaybackState.playing &&
        currentAyah?.surah == ayah.surahId &&
        currentAyah?.ayah == ayah.ayahNumber;
    final activeReciterId = playbackStatus.reciter?.id;
    final downloadProgress = context.watch<AudioDownloadController>().progress;
    final playProgress =
        downloadProgress != null &&
            downloadProgress.reciterId == activeReciterId
        ? downloadProgress
        : null;

    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final scheme = Theme.of(context).colorScheme;

    return SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.xl,
          right: AppSpacing.xl,
          top: AppSpacing.sm,
          bottom: bottomInset + AppSpacing.lg,
        ),
        // A sheet is capped at a fraction of the screen height; on a short
        // phone or a large text scale the three rows of tiles can exceed that
        // cap, so this must scroll rather than overflow.
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ActionRow(
                tiles: [
                  _ActionTile(
                    label: isPlaying
                        ? context.l10n.commonPause
                        : context.l10n.ayahActionTilawa,
                    // Idle, Tilawa wears the same duotone glyph as its
                    // neighbours; playing or downloading, it hands over to
                    // PlayPauseButton for the pause glyph and progress ring.
                    button: isPlaying || playProgress != null
                        ? PlayPauseButton(
                            isPlaying: isPlaying,
                            progress: playProgress,
                            size: _ActionTile.tileSize,
                            iconSize: AppIconSize.appBar,
                            iconColor: scheme.primary,
                            tooltip: isPlaying
                                ? context.l10n.commonPause
                                : context.l10n.ayahActionPlayTooltip,
                            onTap: () => _selectAndClose(context, onPlayTap),
                          )
                        : _SvgTileButton(
                            glyph: 'tilawa',
                            tooltip: context.l10n.ayahActionPlayTooltip,
                            onTap: () => _selectAndClose(context, onPlayTap),
                          ),
                  ),
                  _ActionTile(
                    label: context.l10n.ayahActionTafsir,
                    button: _SvgTileButton(
                      glyph: 'tafsir',
                      tooltip: context.l10n.ayahActionTafsirTooltip,
                      onTap: () => _selectAndClose(context, onTafsirTap),
                    ),
                  ),
                  _ActionTile(
                    label: context.l10n.ayahActionTarjuma,
                    button: _SvgTileButton(
                      glyph: 'tarjuma',
                      tooltip: context.l10n.commonTranslation,
                      onTap: () => _selectAndClose(context, onTranslateTap),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              _ActionRow(
                tiles: [
                  _ActionTile(
                    label: context.l10n.tasmeeName,
                    button: _SvgTileButton(
                      glyph: 'memorization',
                      tooltip: context.l10n.ayahActionTasmeeTooltip,
                      onTap: () => _selectAndClose(context, onTasmeeTap),
                    ),
                  ),
                  _ActionTile(
                    label: context.l10n.subacName,
                    button: _SvgTileButton(
                      glyph: 'subac',
                      tooltip: context.l10n.ayahActionSubacTooltip,
                      onTap: () => _selectAndClose(context, onSubacTap),
                    ),
                  ),
                  _ActionTile(
                    label: context.l10n.ayahActionHifz,
                    button: _SvgTileButton(
                      glyph: 'macalin',
                      tooltip: context.l10n.ayahActionHifzTooltip,
                      onTap: () => _selectAndClose(context, onHifzTap),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              _ActionRow(
                tiles: [
                  _ActionTile(
                    label: context.l10n.commonShare,
                    button: _SvgTileButton(
                      glyph: 'share',
                      tooltip: context.l10n.ayahActionShareTooltip,
                      onTap: () => _selectAndClose(context, onShareTap),
                    ),
                  ),
                  _ActionTile(
                    label: context.l10n.commonTag,
                    button: _SvgTileButton(
                      glyph: 'tag',
                      tooltip: context.l10n.ayahActionTagTooltip,
                      onTap: () => _selectAndClose(context, onTagTap),
                    ),
                  ),
                  _ActionTile(
                    label: context.l10n.commonNote,
                    button: _SvgTileButton(
                      glyph: 'note',
                      tooltip: context.l10n.ayahActionNoteTooltip,
                      onTap: onNoteTap == null
                          ? null
                          : () => _selectAndClose(context, onNoteTap),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One row of [_ActionTile]s, each given an equal share of the sheet's width
/// via [Expanded] — rather than a [Wrap], whose row-breaks depend on the
/// tiles' own width against whatever the screen happens to be, which cannot
/// promise a fixed number per row on a narrow phone. Equal-width columns is
/// also what makes the spacing between tiles read as even no matter how long
/// a label is.
class _ActionRow extends StatelessWidget {
  final List<_ActionTile> tiles;

  const _ActionRow({required this.tiles});

  @override
  Widget build(BuildContext context) {
    return Row(children: [for (final tile in tiles) Expanded(child: tile)]);
  }
}

/// One tile in the sheet's grid: a tinted square button above a short label,
/// matching how the rest of the app marks "this is the thing the row is
/// about" (see `AccentTile`) but sized for a thumb target rather than a list
/// row's leading glyph. Centered within whatever width [_ActionRow]'s
/// [Expanded] gives it, so the fixed-size button stays put while the column
/// around it grows or shrinks with the screen.
class _ActionTile extends StatelessWidget {
  static const double tileSize = 60;

  final String label;
  final Widget button;

  const _ActionTile({required this.label, required this.button});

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
            child: ClipRRect(borderRadius: AppRadius.medium, child: button),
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

/// A glyph button filling an [_ActionTile] square — every tile but a playing
/// Tilawa looks like this; only the glyph, tooltip and tap differ.
///
/// [glyph] names a navy + gold duotone SVG in `assets/ayah-actions/`, drawn
/// pre-coloured per theme (`<glyph>_<light|dark>.svg`) the way the bottom
/// nav's glyphs are: the gold accent and the knockouts (baked to
/// [AppColors.tint]) can't come from a single tint colour. Disabled (and
/// dimmed) when [onTap] is null, which only happens for Note in the
/// theoretical case of a selection without a resolved word.
class _SvgTileButton extends StatelessWidget {
  static const double glyphSize = 30;

  final String glyph;
  final String tooltip;
  final VoidCallback? onTap;

  const _SvgTileButton({
    required this.glyph,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox.square(
      dimension: _ActionTile.tileSize,
      child: IconButton(
        padding: EdgeInsets.zero,
        tooltip: tooltip,
        icon: Opacity(
          opacity: onTap == null ? 0.38 : 1,
          child: SvgPicture.asset(
            'assets/ayah-actions/${glyph}_${dark ? 'dark' : 'light'}.svg',
            width: glyphSize,
            height: glyphSize,
          ),
        ),
        onPressed: onTap,
      ),
    );
  }
}
