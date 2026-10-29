import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../l10n/l10n.dart';
import '../../data/tafsir_playback_controller.dart';
import '../../domain/tafsir_reciter.dart';
import 'reciter_list_items.dart';

/// The Sheikh picker for Tafsiir audio: Tafsiir Shuyuukh only, read from
/// [TafsirPlaybackController.reciters] — never the Qur'an reciter list that
/// `ReciterPickerSheet` shows. With a single Sheikh it lists that one; more
/// appear here as they are seeded, with no change to this sheet.
class TafsirReciterPickerSheet extends StatefulWidget {
  const TafsirReciterPickerSheet({super.key});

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

  @override
  State<TafsirReciterPickerSheet> createState() =>
      _TafsirReciterPickerSheetState();
}

class _TafsirReciterPickerSheetState extends State<TafsirReciterPickerSheet> {
  late final TafsirPlaybackController _tafsir;
  late final Future<List<TafsirReciter>> _reciters;

  @override
  void initState() {
    super.initState();
    _tafsir = context.read<TafsirPlaybackController?>()!;
    _reciters = _tafsir.reciters();
  }

  Future<void> _select(TafsirReciter reciter) async {
    Navigator.of(context).pop();
    await _tafsir.selectReciter(reciter);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    // The Qur'an reciter picker's layout, without its search: there are only
    // ever a handful of Shuyuukh, so the sheet is as tall as they need.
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
          FutureBuilder<List<TafsirReciter>>(
            future: _reciters,
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(AppSpacing.xl),
                  child: LoadingView(),
                );
              }
              final reciters = snapshot.data!;
              TafsirReciter? active;
              for (final reciter in reciters) {
                if (reciter.id == _tafsir.reciterId) active = reciter;
              }
              final others = [
                for (final reciter in reciters)
                  if (reciter != active) reciter,
              ];
              return Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: EdgeInsets.only(bottom: bottomInset + AppSpacing.sm),
                  children: [
                    if (active != null)
                      CurrentReciterCard(
                        name: active.name,
                        onTap: () => Navigator.of(context).pop(),
                      ),
                    if (others.isNotEmpty) ...[
                      SectionHeader(context.l10n.audioAllReciters),
                      for (final reciter in others)
                        ReciterRow(
                          name: reciter.name,
                          onTap: () => _select(reciter),
                        ),
                    ],
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
