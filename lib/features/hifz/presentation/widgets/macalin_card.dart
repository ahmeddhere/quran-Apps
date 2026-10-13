import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../data/hifz_controller.dart';

/// The single thing a Macalin lesson shows besides the player bar: one card,
/// one sentence, one thing to do.
///
///  * the teacher recites → a headphones icon and "Listen";
///  * the reader's turn → a big red mic (tap it to finish) and "Your turn",
///    its halo growing with their voice so they can see the phone hears them;
///  * after a try → a ✓ "Well done!", or a ↻ "Listen again";
///  * while the speech model downloads the first time → its progress.
///
/// Built for children and older readers: the icon is the only picture, the
/// words are plain and big, the mic is 72 px, and a screen reader hears each
/// change announced. Each change fades and scales in from 95% over 0.2 s,
/// leaving faster than it arrives; under reduced motion it only fades.
class MacalinCard extends StatelessWidget {
  const MacalinCard({super.key});

  static const double _icon = 56;
  static const double _mic = 72;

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
    if (!hifz.isActive || hifz.isPaused) return null;
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    final ayah = hifz.current?.ayah.ayah;

    switch (hifz.phase) {
      case HifzPhase.idle:
      case HifzPhase.done:
      case HifzPhase.error:
        return null;
      case HifzPhase.preparing:
        final progress = hifz.modelProgress;
        return _Card(
          key: const ValueKey('preparing'),
          icon: _Badge(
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
        );
      case HifzPhase.preparingAudio:
        return _Card(
          key: const ValueKey('audio'),
          icon: _Badge(
            background: scheme.primaryContainer,
            child: CircularProgressIndicator(strokeWidth: 3, color: scheme.onPrimaryContainer),
          ),
          title: l10n.macalinGettingRecitation,
        );
      case HifzPhase.teacher:
        return _Card(
          key: const ValueKey('teacher'),
          icon: _Badge(
            background: scheme.primaryContainer,
            child: Icon(FlutterRemix.headphone_line, color: scheme.onPrimaryContainer, size: 30),
          ),
          title: l10n.macalinListen,
          subtitle: ayah == null ? null : l10n.macalinListenSub(ayah),
        );
      case HifzPhase.student:
        return _Card(
          key: const ValueKey('student'),
          icon: _MicButton(
            level: hifz.voiceLevel,
            tooltip: l10n.hifzDoneTurn,
            onTap: () => unawaited(hifz.finishTurn()),
          ),
          title: l10n.macalinYourTurn,
          subtitle: ayah == null ? null : l10n.macalinYourTurnSub(ayah),
        );
      case HifzPhase.checking:
        return _Card(
          key: const ValueKey('checking'),
          icon: _Badge(
            background: scheme.errorContainer,
            child: CircularProgressIndicator(strokeWidth: 3, color: scheme.onErrorContainer),
          ),
          title: l10n.hifzChecking,
        );
      case HifzPhase.feedback:
        final passed = hifz.current?.passed ?? false;
        if (passed) {
          return _Card(
            key: const ValueKey('good'),
            icon: _Badge(
              background: colors.successContainer,
              child: Icon(FlutterRemix.check_line, color: colors.onSuccessContainer, size: 32),
            ),
            title: l10n.hifzWellDone,
          );
        }
        final again = hifz.repeatsAyah;
        return _Card(
          key: ValueKey(again ? 'again' : 'next'),
          icon: _Badge(
            background: colors.warningContainer,
            child: Icon(
              again ? FlutterRemix.restart_line : FlutterRemix.arrow_left_line,
              color: colors.onWarningContainer,
              size: 30,
            ),
          ),
          title: again ? l10n.hifzListenAgain : l10n.hifzMovingOn,
          subtitle: again ? l10n.macalinListenThenSay : null,
        );
    }
  }
}

/// The card: a big icon and one or two lines of text, announced to a screen
/// reader whenever it changes.
class _Card extends StatelessWidget {
  final Widget icon;
  final String title;
  final String? subtitle;

  const _Card({super.key, required this.icon, required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = subtitle == null ? title : '$title. $subtitle';
    // The reader may be a long way from the screen or reading at a large text
    // size: let the words wrap rather than clip.
    final width = MediaQuery.sizeOf(context).width - 2 * AppSpacing.lg;

    return Semantics(
      container: true,
      liveRegion: true,
      label: text,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width, minHeight: 84),
        child: Material(
          color: theme.colorScheme.surface,
          elevation: 6,
          shadowColor: Colors.black.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                icon,
                const SizedBox(width: AppSpacing.md),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExcludeSemantics(
                        child: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (subtitle != null)
                        ExcludeSemantics(
                          child: Text(
                            subtitle!,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A round, tinted place for one icon (or a spinner).
class _Badge extends StatelessWidget {
  final Color background;
  final Widget child;

  const _Badge({required this.background, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: MacalinCard._icon,
      height: MacalinCard._icon,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: SizedBox.square(dimension: 30, child: Center(child: child)),
    );
  }
}

/// The mic: 72 px, red, with a halo that follows the reader's voice. Pressing
/// it shrinks it slightly so it feels like it heard the tap.
class _MicButton extends StatefulWidget {
  final ValueListenable<double> level;
  final String tooltip;
  final VoidCallback onTap;

  const _MicButton({required this.level, required this.tooltip, required this.onTap});

  @override
  State<_MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<_MicButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final still = MediaQuery.disableAnimationsOf(context);
    const mic = MacalinCard._mic;

    return SizedBox.square(
      dimension: mic * 1.5,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // The halo: grows as the voice gets louder, falls back gently. A
          // still ring under reduced motion — listening, without movement.
          ValueListenableBuilder<double>(
            valueListenable: widget.level,
            builder: (context, value, _) {
              final grow = still ? 0.25 : 0.1 + 0.4 * value;
              return IgnorePointer(
                child: Container(
                  width: mic * (1 + grow),
                  height: mic * (1 + grow),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: scheme.error.withValues(alpha: still ? 0.2 : 0.14 + 0.22 * value),
                  ),
                ),
              );
            },
          ),
          AnimatedScale(
            scale: _pressed ? 0.95 : 1,
            duration: AppMotion.duration(context, AppMotion.press),
            curve: AppMotion.enter,
            child: Semantics(
              button: true,
              label: widget.tooltip,
              child: Tooltip(
                message: widget.tooltip,
                child: Material(
                  color: scheme.error,
                  shape: const CircleBorder(),
                  elevation: 4,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: widget.onTap,
                    onHighlightChanged: (down) => setState(() => _pressed = down),
                    child: SizedBox.square(
                      dimension: mic,
                      child: Icon(FlutterRemix.mic_fill, color: scheme.onError, size: 34),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
