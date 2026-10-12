import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../../l10n/l10n.dart';
import '../../data/tafsir_playback_controller.dart';
import '../../domain/tafsir_reciter.dart';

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
    final scheme = theme.colorScheme;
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
              AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.tafsirDownloadsTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  context.l10n.audioSelectReciterTitle,
                  style: theme.textTheme.titleLarge,
                ),
              ],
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
              return ListView.builder(
                shrinkWrap: true,
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  bottomInset + AppSpacing.lg,
                ),
                itemCount: reciters.length,
                itemBuilder: (context, index) => _StaggeredIn(
                  index: index,
                  child: _SheikhCard(
                    reciter: reciters[index],
                    isSelected: reciters[index].id == _tafsir.reciterId,
                    onTap: () => _select(reciters[index]),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Fades and lifts a row in, each a beat after the one above it. Short
/// stagger, ease-out, and skipped entirely under reduced motion.
class _StaggeredIn extends StatelessWidget {
  const _StaggeredIn({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final delay = AppMotion.staggerDelay(index);
    final total = AppMotion.duration(context, AppMotion.standard + delay);
    if (total == Duration.zero) return child;
    final start = delay.inMilliseconds / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(start, 1, curve: AppMotion.enter),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// One Sheikh as a card: a voice badge, his name, and a check on the active
/// one. Presses in to 0.97 like every other tappable surface.
class _SheikhCard extends StatefulWidget {
  const _SheikhCard({
    required this.reciter,
    required this.isSelected,
    required this.onTap,
  });

  final TafsirReciter reciter;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  State<_SheikhCard> createState() => _SheikhCardState();
}

class _SheikhCardState extends State<_SheikhCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected = widget.isSelected;
    final radius = BorderRadius.circular(AppRadius.lg);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1,
        duration: AppMotion.duration(context, AppMotion.press),
        curve: AppMotion.enter,
        child: AnimatedContainer(
          duration: AppMotion.duration(context, AppMotion.fast),
          curve: AppMotion.enter,
          decoration: BoxDecoration(
            borderRadius: radius,
            color: selected
                ? scheme.primary.withValues(alpha: 0.12)
                : scheme.surfaceContainerHighest.withValues(alpha: 0.5),
            border: Border.all(
              color: selected
                  ? scheme.primary.withValues(alpha: 0.6)
                  : scheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: radius,
              onTap: widget.onTap,
              onTapDown: (_) => _setPressed(true),
              onTapUp: (_) => _setPressed(false),
              onTapCancel: () => _setPressed(false),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected
                            ? scheme.primary
                            : scheme.primary.withValues(alpha: 0.14),
                      ),
                      child: Icon(
                        FlutterRemix.mic_fill,
                        size: 20,
                        color: selected ? scheme.onPrimary : scheme.primary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        widget.reciter.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                    AnimatedOpacity(
                      duration: AppMotion.duration(context, AppMotion.fast),
                      opacity: selected ? 1 : 0,
                      child: Icon(
                        FlutterRemix.checkbox_circle_fill,
                        color: scheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
