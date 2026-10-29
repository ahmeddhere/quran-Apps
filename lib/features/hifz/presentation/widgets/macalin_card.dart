import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../data/hifz_controller.dart';
import '../../domain/hifz_lesson.dart';

/// The whole of a Macalin lesson's interface: a small pill of icons, nothing
/// else, so the Mushaf stays in view. There is no player bar and no sheet.
///
///  * the teacher recites → a headphones icon;
///  * the reader's turn → a mic button they tap when ready to repeat it;
///  * reciting → a red mic whose halo grows with their voice (a light, not
///    a button) and a ✓ button that ends the turn;
///  * after a try → a ✓ (well done) or a ↻ (listen again);
///  * while the model or the recitation downloads → a spinner;
///  * at the end → "4/5", then ↻ to repeat the weak ayahs and ✓ to finish.
///
/// A ✕ ends the lesson at any moment. The words live in the screen reader's
/// label and each button's tooltip; the ring on every ayah number and the
/// colour of every word, on the page itself, say how it went.
///
/// Each change fades and scales in from 95% over 0.2 s, leaving faster than
/// it arrives; under reduced motion it only fades.
class MacalinCard extends StatelessWidget {
  const MacalinCard({super.key});

  static const double iconSize = 48;
  static const double micSize = 52;

  @override
  Widget build(BuildContext context) {
    final hifz = context.watch<HifzController>();
    final content = _contentFor(context, hifz);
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
      child: content ?? const SizedBox.shrink(key: ValueKey('none')),
    );
  }

  Widget? _contentFor(BuildContext context, HifzController hifz) {
    if (!hifz.isActive) return null;
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    final ayah = hifz.current?.ayah.ayah;

    switch (hifz.phase) {
      case HifzPhase.idle:
        return null;
      case HifzPhase.done:
        return _SummaryCard(key: const ValueKey('done'), hifz: hifz);
      case HifzPhase.error:
        return _Card(
          key: const ValueKey('error'),
          icon: MacalinBadge(
            background: scheme.errorContainer,
            child: Icon(
              FlutterRemix.error_warning_line,
              color: scheme.onErrorContainer,
              size: 26,
            ),
          ),
          title: _errorText(l10n, hifz.error),
          onStop: hifz.stop,
        );
      case HifzPhase.preparing:
        final progress = hifz.modelProgress;
        return _Card(
          key: const ValueKey('preparing'),
          icon: MacalinBadge(
            background: scheme.primaryContainer,
            child: CircularProgressIndicator(
              value: progress,
              strokeWidth: 3,
              color: scheme.onPrimaryContainer,
            ),
          ),
          title: progress == null
              ? l10n.macalinGettingReady
              : l10n.macalinDownloading((progress * 100).round()),
          subtitle: progress == null ? null : l10n.macalinFirstTimeOnly,
          onStop: hifz.stop,
        );
      case HifzPhase.preparingAudio:
        return _Card(
          key: const ValueKey('audio'),
          icon: MacalinBadge(
            background: scheme.primaryContainer,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: scheme.onPrimaryContainer,
            ),
          ),
          title: l10n.macalinGettingRecitation,
          onStop: hifz.stop,
        );
      case HifzPhase.teacher:
        return _Card(
          key: const ValueKey('teacher'),
          icon: MacalinBadge(
            background: scheme.primaryContainer,
            child: Icon(
              FlutterRemix.headphone_line,
              color: scheme.onPrimaryContainer,
              size: 26,
            ),
          ),
          title: l10n.macalinListen,
          subtitle: ayah == null ? null : l10n.macalinListenSub(ayah),
          onStop: hifz.stop,
        );
      case HifzPhase.yourTurn:
        return _Card(
          key: const ValueKey('yourTurn'),
          icon: MacalinRoundButton(
            icon: FlutterRemix.mic_line,
            tooltip: l10n.macalinYourTurn,
            onPressed: () => unawaited(hifz.startTurn()),
          ),
          title: l10n.macalinYourTurn,
          subtitle: ayah == null ? null : l10n.macalinYourTurnSub(ayah),
          onStop: hifz.stop,
        );
      case HifzPhase.student:
        return _Card(
          key: const ValueKey('student'),
          icon: MacalinListeningMic(
            level: hifz.voiceLevel,
            label: l10n.macalinListening,
          ),
          title: l10n.macalinYourTurn,
          subtitle: ayah == null ? null : l10n.macalinYourTurnSub(ayah),
          // The mic is only a light that shows the phone hears you; this is
          // the one button that ends the turn.
          actions: [
            MacalinRoundButton(
              icon: FlutterRemix.check_line,
              tooltip: l10n.hifzDoneTurn,
              onPressed: () => unawaited(hifz.finishTurn()),
            ),
          ],
          onStop: hifz.stop,
        );
      case HifzPhase.checking:
        return _Card(
          key: const ValueKey('checking'),
          icon: MacalinBadge(
            background: scheme.errorContainer,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: scheme.onErrorContainer,
            ),
          ),
          title: l10n.hifzChecking,
          onStop: hifz.stop,
        );
      case HifzPhase.feedback:
        final passed = hifz.current?.passed ?? false;
        if (passed) {
          return _Card(
            key: const ValueKey('good'),
            icon: MacalinBadge(
              background: colors.successContainer,
              child: Icon(
                FlutterRemix.check_line,
                color: colors.onSuccessContainer,
                size: 26,
              ),
            ),
            title: l10n.hifzWellDone,
            onStop: hifz.stop,
          );
        }
        final again = hifz.repeatsAyah;
        return _Card(
          key: ValueKey(again ? 'again' : 'next'),
          icon: MacalinBadge(
            background: colors.warningContainer,
            child: Icon(
              again ? FlutterRemix.restart_line : FlutterRemix.arrow_left_line,
              color: colors.onWarningContainer,
              size: 26,
            ),
          ),
          title: again ? l10n.hifzListenAgain : l10n.hifzMovingOn,
          subtitle: again ? l10n.macalinListenThenSay : null,
          onStop: hifz.stop,
        );
    }
  }
}

/// The pill: icons in a row, announced to a screen reader whenever it
/// changes.
class _Card extends StatelessWidget {
  final Widget icon;

  /// What a screen reader says: the state, and what to do.
  final String title;
  final String? subtitle;

  /// Further icon buttons after the state icon (the reader's turn: Done).
  final List<Widget> actions;

  /// Ends the lesson; shown as a close mark at the pill's end.
  final VoidCallback onStop;

  const _Card({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actions = const [],
    required this.onStop,
  });

  @override
  Widget build(BuildContext context) {
    final text = subtitle == null ? title : '$title. $subtitle';
    return Semantics(
      container: true,
      liveRegion: true,
      label: text,
      child: MacalinPillShell(
        children: [
          icon,
          for (final a in actions) ...[const SizedBox(width: AppSpacing.sm), a],
          const SizedBox(width: AppSpacing.xs),
          MacalinStopButton(onStop: onStop),
        ],
      ),
    );
  }
}

/// The rounded white bar every state sits in.
class MacalinPillShell extends StatelessWidget {
  final List<Widget> children;

  const MacalinPillShell({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: 0.3),
      borderRadius: BorderRadius.circular(40),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

/// A round 48 px icon button with a tooltip (its name for a screen reader).
class MacalinRoundButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool filled;

  const MacalinRoundButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.filled = true,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: MacalinCard.iconSize,
      child: filled
          ? IconButton.filled(
              onPressed: onPressed,
              tooltip: tooltip,
              style: IconButton.styleFrom(
                backgroundColor: scheme.primary,
                foregroundColor: scheme.onPrimary,
              ),
              icon: Icon(icon),
            )
          : IconButton.outlined(
              onPressed: onPressed,
              tooltip: tooltip,
              style: IconButton.styleFrom(
                side: BorderSide(color: scheme.outline),
              ),
              icon: Icon(icon),
            ),
    );
  }
}

/// Ends the lesson. 48 px, quiet, never competing with the mic.
class MacalinStopButton extends StatelessWidget {
  final VoidCallback onStop;

  const MacalinStopButton({super.key, required this.onStop});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: context.l10n.hifzStopLesson,
      onPressed: onStop,
      iconSize: 22,
      constraints: const BoxConstraints.tightFor(width: 44, height: 44),
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      icon: const Icon(FlutterRemix.close_line),
    );
  }
}

/// A round, tinted place for one icon (or a spinner).
class MacalinBadge extends StatelessWidget {
  final Color background;
  final Widget child;

  const MacalinBadge({
    super.key,
    required this.background,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: MacalinCard.iconSize,
      height: MacalinCard.iconSize,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: SizedBox.square(dimension: 26, child: Center(child: child)),
    );
  }
}

/// The mic as a light, not a button: 52 px, red, its halo growing with the
/// reader's voice so they can see the phone hears them. Tapping it does
/// nothing — a red mic reads as "start recording", and ending the turn by
/// tapping it caught readers out (the lesson already started listening).
/// Under reduced motion the halo is a still ring.
class MacalinListeningMic extends StatelessWidget {
  final ValueListenable<double> level;
  final String label;

  const MacalinListeningMic({
    super.key,
    required this.level,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final still = MediaQuery.disableAnimationsOf(context);
    const mic = MacalinCard.micSize;

    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: mic * 1.25,
          child: Stack(
            alignment: Alignment.center,
            children: [
              ValueListenableBuilder<double>(
                valueListenable: level,
                builder: (context, value, _) {
                  final grow = still ? 0.2 : 0.06 + 0.24 * value;
                  return Container(
                    width: mic * (1 + grow),
                    height: mic * (1 + grow),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: scheme.error.withValues(
                        alpha: still ? 0.2 : 0.14 + 0.22 * value,
                      ),
                    ),
                  );
                },
              ),
              Container(
                width: mic,
                height: mic,
                decoration: BoxDecoration(
                  color: scheme.error,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  FlutterRemix.mic_fill,
                  color: scheme.onError,
                  size: 26,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _errorText(AppLocalizations l10n, HifzError? error) => switch (error) {
  HifzError.micDenied => l10n.hifzMicDenied,
  HifzError.modelNotConfigured => l10n.hifzModelNotConfigured,
  HifzError.downloadFailed => l10n.hifzDownloadFailed,
  HifzError.audioFailed => l10n.hifzAudioFailed,
  _ => l10n.hifzGenericError,
};

/// The end of a lesson, in the same pill: "4/5" memorised, ↻ for another pass
/// over the weak ayahs (only when there are any) and ✓ to finish, which clears
/// the page's marks. The colour key is the screen-reader label; the ring on
/// each ayah's number, left on the page, says which was which.
class _SummaryCard extends StatelessWidget {
  final HifzController hifz;

  const _SummaryCard({super.key, required this.hifz});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final grades = hifz.grades;
    final ayahs = hifz.ayahs;
    final memorised = ayahs
        .where((a) => grades[(a.ayah.surah, a.ayah.ayah)] != HifzAyahGrade.weak)
        .length;
    final hasWeak = hifz.weakAyahs.isNotEmpty;
    final summary = l10n.hifzLessonSummary(memorised, ayahs.length);

    return Semantics(
      container: true,
      liveRegion: true,
      label: summary,
      child: MacalinPillShell(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: ExcludeSemantics(
              child: Text(
                '$memorised/${ayahs.length}',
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
              onPressed: () => unawaited(hifz.startWeak()),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
          MacalinRoundButton(
            icon: FlutterRemix.check_line,
            tooltip: l10n.hifzDone,
            filled: !hasWeak,
            onPressed: () => unawaited(hifz.stop()),
          ),
        ],
      ),
    );
  }
}
