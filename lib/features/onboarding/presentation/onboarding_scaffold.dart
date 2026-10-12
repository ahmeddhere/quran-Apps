import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/sheet_body.dart';

/// The shared layout of the first-launch steps, in the app's own system: a
/// navy frame carrying the step's glyph, title and one line of explanation,
/// over the cream [SheetBody] holding the choices, with the action pinned to
/// the bottom of the sheet where a thumb reaches it.
///
/// The sheet's contents ease in once per step (a step is seen once, ever, so
/// the motion is affordable) and collapse to nothing under reduced motion.
class OnboardingScaffold extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;

  /// The choices or explanation, scrollable above [footer].
  final Widget body;

  /// The step's buttons.
  final Widget footer;

  const OnboardingScaffold({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.body,
    required this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xxl,
                AppSpacing.xxxl,
                AppSpacing.xxl,
                AppSpacing.xxl,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 32, color: colors.onFrame),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Swaps in place when the language preview changes.
                        AnimatedSwitcher(
                          duration: AppMotion.duration(context, AppMotion.fast),
                          child: Text(
                            title,
                            key: ValueKey(title),
                            style: text.titleLarge?.copyWith(
                              color: colors.onFrame,
                            ),
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            subtitle!,
                            style: text.bodyMedium?.copyWith(
                              color: colors.onFrameMuted,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SheetBody(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: AppMotion.duration(context, AppMotion.slow),
                  curve: AppMotion.enter,
                  builder: (context, t, child) => Opacity(
                    opacity: t,
                    child: Transform.translate(
                      offset: Offset(0, (1 - t) * 8),
                      child: child,
                    ),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(AppSpacing.xxl),
                          child: body,
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          AppSpacing.xxl,
                          AppSpacing.sm,
                          AppSpacing.xxl,
                          AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
                        ),
                        child: footer,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Scales its child to 0.97 while pressed — the app's tap acknowledgement for
/// a tappable card that is not a Material button. Instant under reduced motion.
class PressScale extends StatefulWidget {
  final Widget child;
  const PressScale({super.key, required this.child});

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => setState(() => _down = true),
      onPointerUp: (_) => setState(() => _down = false),
      onPointerCancel: (_) => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down ? 0.97 : 1,
        duration: AppMotion.duration(context, AppMotion.press),
        curve: AppMotion.enter,
        child: widget.child,
      ),
    );
  }
}
