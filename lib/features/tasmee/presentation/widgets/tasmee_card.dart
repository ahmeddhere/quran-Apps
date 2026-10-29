import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../../hifz/data/hifz_controller.dart' show HifzError;
import '../../../hifz/presentation/widgets/macalin_card.dart';
import '../../../subac/domain/subac_recall.dart';
import '../../data/tasmee_controller.dart';

/// The whole of a Tasmee' session's interface, in the same small pill as
/// Macalin's, so the Mushaf stays in view — the ayahs themselves, hidden and
/// lifting word by word on the page, are the rest of it.
///
///  * the reader's turn to begin an ayah → a mic button that opens the mic;
///  * reciting → the red mic light, its halo following their voice, and ✓
///    — through the whole ayah: a word not right is marked on the page (and
///    the phone vibrates) while the mic stays open;
///  * the ayah done → ↻ to repeat it and → for the next (✓ after the last);
///  * at the end → "4/5" right first time, ↻ for the weak ayahs, ✓ to finish.
///
/// A ✕ ends the session at any moment. The words live in the screen reader's
/// label and each button's tooltip.
class TasmeeCard extends StatelessWidget {
  const TasmeeCard({super.key});

  @override
  Widget build(BuildContext context) {
    final tasmee = context.watch<TasmeeController>();
    final reduce = MediaQuery.disableAnimationsOf(context);
    return AnimatedSwitcher(
      duration: AppMotion.duration(context, AppMotion.standard),
      reverseDuration: AppMotion.duration(context, AppMotion.press),
      switchInCurve: AppMotion.enter,
      switchOutCurve: AppMotion.exit,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: reduce
            ? child
            : ScaleTransition(
                scale: Tween<double>(begin: 0.95, end: 1).animate(animation),
                child: child,
              ),
      ),
      child:
          _contentFor(context, tasmee) ??
          const SizedBox.shrink(key: ValueKey('none')),
    );
  }

  Widget? _contentFor(BuildContext context, TasmeeController tasmee) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    final recall = tasmee.current;
    final total = tasmee.recalls.length;
    final where = recall == null
        ? null
        : l10n.tasmeeProgress(tasmee.currentIndex + 1, total);

    Widget badge(Color background, Color ink, IconData icon) => MacalinBadge(
      background: background,
      child: Icon(icon, color: ink, size: 26),
    );
    Widget spinner(Color background, Color ink, {double? value}) =>
        MacalinBadge(
          background: background,
          child: CircularProgressIndicator(
            value: value,
            strokeWidth: 3,
            color: ink,
          ),
        );
    MacalinRoundButton sayIt(String tooltip) => MacalinRoundButton(
      icon: FlutterRemix.mic_line,
      tooltip: tooltip,
      onPressed: () => unawaited(tasmee.listen()),
    );

    switch (tasmee.phase) {
      case TasmeePhase.idle:
        return null;
      case TasmeePhase.preparing:
        final progress = tasmee.modelProgress;
        return _Pill(
          key: const ValueKey('preparing'),
          icon: spinner(
            scheme.primaryContainer,
            scheme.onPrimaryContainer,
            value: progress,
          ),
          title: progress == null
              ? l10n.macalinGettingReady
              : l10n.macalinDownloading((progress * 100).round()),
          subtitle: progress == null ? null : l10n.macalinFirstTimeOnly,
          onStop: tasmee.stop,
        );
      case TasmeePhase.ready:
        return _Pill(
          key: const ValueKey('ready'),
          icon: badge(
            scheme.primaryContainer,
            scheme.onPrimaryContainer,
            FlutterRemix.user_voice_line,
          ),
          title: l10n.tasmeeReciteFromMemory(recall!.ayah.ayah),
          subtitle: where,
          actions: [sayIt(l10n.tasmeeStart)],
          onStop: tasmee.stop,
        );
      case TasmeePhase.listening:
        return _Pill(
          key: const ValueKey('listening'),
          icon: MacalinListeningMic(
            level: tasmee.voiceLevel,
            label: l10n.macalinListening,
          ),
          title: l10n.macalinListening,
          subtitle: where,
          // The mic is only a light; this is the one button that ends the try.
          actions: [
            MacalinRoundButton(
              icon: FlutterRemix.check_line,
              tooltip: l10n.hifzDoneTurn,
              onPressed: () => unawaited(tasmee.finishTry()),
            ),
          ],
          onStop: tasmee.stop,
        );
      case TasmeePhase.checking:
        return _Pill(
          key: const ValueKey('checking'),
          icon: spinner(scheme.errorContainer, scheme.onErrorContainer),
          title: l10n.hifzChecking,
          onStop: tasmee.stop,
        );
      case TasmeePhase.ayahDone:
        final last = tasmee.currentIndex + 1 >= total;
        final grade = recall!.grade;
        final good = grade == SubacRecallGrade.good;
        return _Pill(
          key: const ValueKey('ayahDone'),
          icon: good
              ? badge(
                  colors.successContainer,
                  colors.onSuccessContainer,
                  FlutterRemix.check_line,
                )
              : badge(
                  colors.warningContainer,
                  colors.onWarningContainer,
                  FlutterRemix.lightbulb_line,
                ),
          title: switch (grade) {
            SubacRecallGrade.fixed => l10n.tasmeeFixedResult,
            SubacRecallGrade.hinted => l10n.tasmeeHintedResult,
            _ => l10n.hifzWellDone,
          },
          subtitle: where,
          actions: [
            MacalinRoundButton(
              icon: FlutterRemix.repeat_line,
              tooltip: l10n.tasmeeRepeatAyah,
              filled: good,
              onPressed: () => unawaited(tasmee.repeatAyah()),
            ),
            MacalinRoundButton(
              // Toward the next ayah in reading order: left in the Mushaf.
              icon: last
                  ? FlutterRemix.check_line
                  : FlutterRemix.arrow_left_line,
              tooltip: last ? l10n.tasmeeFinish : l10n.hifzMovingOn,
              filled: !good,
              onPressed: tasmee.next,
            ),
          ],
          onStop: tasmee.stop,
        );
      case TasmeePhase.done:
        return _Summary(key: const ValueKey('done'), tasmee: tasmee);
      case TasmeePhase.error:
        return _Pill(
          key: const ValueKey('error'),
          icon: badge(
            scheme.errorContainer,
            scheme.onErrorContainer,
            FlutterRemix.error_warning_line,
          ),
          title: switch (tasmee.error) {
            HifzError.micDenied => l10n.hifzMicDenied,
            HifzError.modelNotConfigured => l10n.hifzModelNotConfigured,
            HifzError.downloadFailed => l10n.hifzDownloadFailed,
            _ => l10n.hifzGenericError,
          },
          onStop: tasmee.stop,
        );
    }
  }
}

/// One state of the pill, announced to a screen reader whenever it changes.
class _Pill extends StatelessWidget {
  final Widget icon;
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Future<void> Function() onStop;

  const _Pill({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actions = const [],
    required this.onStop,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      label: subtitle == null ? title : '$title. $subtitle',
      child: MacalinPillShell(
        children: [
          icon,
          for (final a in actions) ...[const SizedBox(width: AppSpacing.sm), a],
          const SizedBox(width: AppSpacing.xs),
          MacalinStopButton(onStop: () => unawaited(onStop())),
        ],
      ),
    );
  }
}

/// The end of a session: "4/5" right first time, ↻ over the weak ayahs (only
/// when there are any) and ✓ to finish, which clears the page's marks. The
/// ring on each ayah's number says which was which.
class _Summary extends StatelessWidget {
  final TasmeeController tasmee;

  const _Summary({super.key, required this.tasmee});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final tally = tasmee.tally;
    final total = tasmee.recalls.length;
    final hasWeak = tasmee.weakAyahs.isNotEmpty;
    return Semantics(
      container: true,
      liveRegion: true,
      label: l10n.subacStatsSummary(tally.good, tally.fixed, tally.hinted),
      child: MacalinPillShell(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: ExcludeSemantics(
              child: Text(
                '${tally.good}/$total',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          if (hasWeak) ...[
            MacalinRoundButton(
              icon: FlutterRemix.restart_line,
              tooltip: l10n.hifzRepeatWeak,
              onPressed: () => unawaited(tasmee.startWeak()),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
          MacalinRoundButton(
            icon: FlutterRemix.check_line,
            tooltip: l10n.hifzDone,
            filled: !hasWeak,
            onPressed: () => unawaited(tasmee.stop()),
          ),
        ],
      ),
    );
  }
}
