import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../../l10n/l10n.dart';
import '../../data/tafsir_playback_controller.dart';
import '../../domain/reciter_names.dart';
import '../../domain/tafsir_reciter.dart';
import 'reciter_list_items.dart';

/// The Sheikh picker for Tafsiir audio: Tafsiir Shuyuukh only, read from
/// [TafsirPlaybackController.reciters] — never the Qur'an reciter list that
/// `ReciterPickerSheet` shows.
///
/// A tap ticks a Sheikh, or unticks him; the number on a ticked one is his
/// turn on each ayah. One ticked is the ordinary single-Sheikh session; at
/// least one always stays ticked. The choice is applied as the sheet closes,
/// so ticking several restarts the ayah once rather than at every tap. How
/// many times each one explains the ayah is the player's Repeat setting.
class TafsirReciterPickerSheet extends StatefulWidget {
  const TafsirReciterPickerSheet({super.key, this.confirm = false});

  /// Opened before a download ([pickBeforeDownload]): the choice is applied
  /// only by its Download & play button, never by closing the sheet.
  final bool confirm;

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const TafsirReciterPickerSheet(),
      sheetAnimationStyle: AnimationStyle(
        duration: AppMotion.duration(context, AppMotion.slow),
        reverseDuration: AppMotion.duration(context, AppMotion.standard),
        curve: AppMotion.enter,
        reverseCurve: AppMotion.exit,
      ),
    );
  }

  /// What a Tafsiir tap opens when its audio is not on the phone: the reader
  /// picks the Sheikh(s) first, so only the chosen voice is downloaded.
  /// Returns the confirmed lineup — already applied — or null when the sheet
  /// was closed without confirming, in which case nothing should download.
  static Future<List<TafsirLineupEntry>?> pickBeforeDownload(
    BuildContext context,
  ) async {
    final tafsir = context.read<TafsirPlaybackController?>();
    final chosen = await showModalBottomSheet<List<TafsirLineupEntry>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const TafsirReciterPickerSheet(confirm: true),
      sheetAnimationStyle: AnimationStyle(
        duration: AppMotion.duration(context, AppMotion.slow),
        reverseDuration: AppMotion.duration(context, AppMotion.standard),
        curve: AppMotion.enter,
        reverseCurve: AppMotion.exit,
      ),
    );
    if (chosen == null || tafsir == null) return null;
    // Called from the button's tap, not the sheet's dispose, so the notify
    // never lands mid-teardown (see _TafsirReciterPickerSheetState.dispose).
    // A session still on another ayah ends first: setLineup would otherwise
    // restart — and download — that ayah in the new voice, when the tap that
    // opened this sheet is about to start a different one.
    if (tafsir.isActive) await tafsir.stop();
    await tafsir.setLineup(chosen);
    return chosen;
  }

  @override
  State<TafsirReciterPickerSheet> createState() =>
      _TafsirReciterPickerSheetState();
}

class _TafsirReciterPickerSheetState extends State<TafsirReciterPickerSheet> {
  late final TafsirPlaybackController _tafsir;
  late final Future<List<TafsirReciter>> _reciters;

  /// The lineup being ticked, in tick order.
  late List<TafsirLineupEntry> _chosen;

  @override
  void initState() {
    super.initState();
    _tafsir = context.read<TafsirPlaybackController?>()!;
    _reciters = _tafsir.reciters();
    _chosen = [..._tafsir.lineup];
  }

  @override
  void dispose() {
    // Before a download only the Download & play button applies a choice.
    if (!widget.confirm && !listEquals(_chosen, _tafsir.lineup)) {
      // Not here and now: dispose runs while the frame is tearing the sheet
      // down, and setLineup notifies at once — every widget watching the
      // player rebuilds mid-frame. Flutter then believes a frame is already
      // coming and stops asking for new ones, so the whole screen froze
      // (taps still acted, unseen) until some animation woke it.
      final tafsir = _tafsir;
      final chosen = _chosen;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        unawaited(tafsir.setLineup(chosen));
      });
      SchedulerBinding.instance.scheduleFrame();
    }
    super.dispose();
  }

  int _indexOf(TafsirReciter reciter) =>
      _chosen.indexWhere((entry) => entry.reciter.id == reciter.id);

  void _toggle(TafsirReciter reciter) {
    final at = _indexOf(reciter);
    // The last one ticked stays: there is always a Sheikh to play.
    if (at >= 0 && _chosen.length == 1) return;
    setState(() {
      if (at >= 0) {
        _chosen = [..._chosen]..removeAt(at);
      } else {
        _chosen = [..._chosen, TafsirLineupEntry(reciter)];
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return SafeArea(
      top: false,
      bottom: false,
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
          if (widget.confirm)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xl,
                0,
                AppSpacing.xl,
                AppSpacing.sm,
              ),
              child: Text(
                context.l10n.audioPickBeforeDownload,
                style: theme.textTheme.bodyMedium,
              ),
            ),
          FutureBuilder<List<TafsirReciter>>(
            future: _reciters,
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(AppSpacing.xl),
                  child: LoadingView(),
                );
              }
              return Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: EdgeInsets.only(
                    bottom: widget.confirm
                        ? AppSpacing.sm
                        : bottomInset + AppSpacing.sm,
                  ),
                  children: [
                    for (final reciter in snapshot.data!)
                      _SheikhRow(
                        name: reciterDisplayName(reciter.name, context.l10n),
                        order: _indexOf(reciter) < 0
                            ? null
                            : _indexOf(reciter) + 1,
                        onTap: () => _toggle(reciter),
                      ),
                  ],
                ),
              );
            },
          ),
          if (widget.confirm)
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xl,
                0,
                AppSpacing.xl,
                bottomInset + AppSpacing.md,
              ),
              child: FilledButton.icon(
                onPressed: () => Navigator.of(context).pop(_chosen),
                icon: const Icon(FlutterRemix.download_2_line),
                label: Text(context.l10n.audioDownloadAndPlay),
              ),
            ),
        ],
      ),
    );
  }
}

/// A Sheikh in the picker: a numbered badge (his turn on each ayah) when
/// ticked, an empty circle when not.
class _SheikhRow extends StatelessWidget {
  const _SheikhRow({
    required this.name,
    required this.order,
    required this.onTap,
  });

  final String name;

  /// 1-based turn in the lineup, or null when he is not ticked.
  final int? order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final chosen = order != null;
    return Semantics(
      selected: chosen,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                ReciterMonogram(
                  name,
                  background: chosen ? colors.actionFill : colors.tint,
                  foreground: chosen
                      ? colors.onActionFill
                      : theme.colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                if (chosen)
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: colors.accent,
                    child: Text(
                      '$order',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.onActionFill,
                      ),
                    ),
                  )
                else
                  Icon(
                    FlutterRemix.checkbox_blank_circle_line,
                    color: theme.colorScheme.outline,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
