import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';

/// One choice in a [PrayerDropdown]: a name, an optional second line, and
/// an optional badge (e.g. "Suggested for your area").
class PrayerDropdownOption<T> {
  final T value;
  final String title;
  final String? subtitle;
  final String? badge;

  const PrayerDropdownOption({
    required this.value,
    required this.title,
    this.subtitle,
    this.badge,
  });
}

/// A select field — icon, chosen value, chevron — whose menu drops from
/// the field itself.
///
/// Motion, kept small on purpose since a picker is opened often:
/// - the menu scales from 0.96 and fades in over ~180 ms with a strong
///   ease-out, anchored to the field's edge (top when it opens below, bottom
///   when there is no room and it opens above), and leaves faster;
/// - the chevron turns with it; the field gives a 0.98 press.
/// All of it collapses to instant under reduce-motion.
class PrayerDropdown<T> extends StatefulWidget {
  /// Read by screen readers; the visible label sits above the field.
  final String label;

  /// Drawn before the value, like the app's settings rows.
  final IconData? icon;
  final T value;
  final List<PrayerDropdownOption<T>> options;
  final ValueChanged<T> onChanged;

  const PrayerDropdown({
    super.key,
    required this.label,
    this.icon,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  State<PrayerDropdown<T>> createState() => _PrayerDropdownState<T>();
}

class _PrayerDropdownState<T> extends State<PrayerDropdown<T>>
    with SingleTickerProviderStateMixin {
  static const double _menuMaxHeight = 340;
  static const double _gap = 6;
  static const Curve _easeOut = Cubic(0.23, 1, 0.32, 1);

  final _portal = OverlayPortalController();
  final _link = LayerLink();
  final _fieldKey = GlobalKey();
  late final AnimationController _menu;

  bool _pressed = false;
  bool _opensUp = false;
  double _menuHeight = _menuMaxHeight;
  double _menuWidth = 300;

  PrayerDropdownOption<T> get _selected => widget.options.firstWhere(
    (o) => o.value == widget.value,
    orElse: () => widget.options.first,
  );

  @override
  void initState() {
    super.initState();
    _menu = AnimationController(vsync: this);
  }

  @override
  void dispose() {
    _menu.dispose();
    super.dispose();
  }

  void _toggle() => _portal.isShowing ? _close() : _open();

  void _open() {
    final box = _fieldKey.currentContext!.findRenderObject()! as RenderBox;
    final media = MediaQuery.of(context);
    final top = box.localToGlobal(Offset.zero).dy;
    final below =
        media.size.height - media.viewPadding.bottom - top - box.size.height;
    final above = top - media.viewPadding.top - kToolbarHeight;
    _opensUp = below < 260 && above > below;
    _menuWidth = box.size.width;
    _menuHeight = math.max(
      120,
      math.min(
        _menuMaxHeight,
        (_opensUp ? above : below) - _gap - AppSpacing.lg,
      ),
    );
    _menu.duration = AppMotion.duration(
      context,
      const Duration(milliseconds: 180),
    );
    _menu.reverseDuration = AppMotion.duration(
      context,
      const Duration(milliseconds: 120),
    );
    _portal.show();
    _menu.forward(from: 0);
    setState(() {});
  }

  Future<void> _close() async {
    if (!_portal.isShowing) return;
    final closing = _menu.reverse();
    setState(() {});
    await closing;
    if (mounted && _menu.isDismissed && _portal.isShowing) {
      _portal.hide();
      setState(() {});
    }
  }

  void _select(T value) {
    widget.onChanged(value);
    _close();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final open = _portal.isShowing && _menu.status != AnimationStatus.reverse;
    final selected = _selected;

    final field = Semantics(
      button: true,
      expanded: open,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: _toggle,
        child: AnimatedScale(
          scale: _pressed ? 0.98 : 1,
          duration: AppMotion.duration(context, AppMotion.press),
          curve: Curves.easeOut,
          child: AnimatedContainer(
            key: _fieldKey,
            duration: AppMotion.duration(context, AppMotion.fast),
            curve: _easeOut,
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.lg,
              AppSpacing.lg + 2,
              AppSpacing.md,
              AppSpacing.lg + 2,
            ),
            decoration: BoxDecoration(
              color: theme.cardTheme.color ?? scheme.surface,
              borderRadius: AppRadius.large,
              border: Border.all(
                color: open ? colors.accent : scheme.outlineVariant,
                width: open ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                if (widget.icon != null) ...[
                  Icon(
                    widget.icon,
                    size: AppIconSize.listInline,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppSpacing.md),
                ],
                Expanded(
                  child: Text(
                    selected.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                AnimatedRotation(
                  turns: open ? 0.5 : 0,
                  duration: AppMotion.duration(
                    context,
                    const Duration(milliseconds: 200),
                  ),
                  curve: _easeOut,
                  child: Icon(
                    FlutterRemix.arrow_down_s_line,
                    color: open ? colors.accent : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return TapRegion(
      groupId: this,
      onTapOutside: (_) => _close(),
      child: CompositedTransformTarget(
        link: _link,
        child: OverlayPortal(
          controller: _portal,
          overlayChildBuilder: _buildMenu,
          child: field,
        ),
      ),
    );
  }

  Widget _buildMenu(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final start = rtl ? Alignment.topRight : Alignment.topLeft;
    final startBottom = rtl ? Alignment.bottomRight : Alignment.bottomLeft;

    return CompositedTransformFollower(
      link: _link,
      targetAnchor: _opensUp ? start : startBottom,
      followerAnchor: _opensUp ? startBottom : start,
      offset: Offset(0, _opensUp ? -_gap : _gap),
      child: Align(
        alignment: _opensUp ? startBottom : start,
        child: TapRegion(
          groupId: this,
          child: AnimatedBuilder(
            animation: _menu,
            builder: (context, child) {
              final t = _easeOut.transform(_menu.value);
              return Opacity(
                opacity: t,
                child: Transform.scale(
                  scale: 0.96 + 0.04 * t,
                  alignment: _opensUp
                      ? Alignment.bottomCenter
                      : Alignment.topCenter,
                  child: child,
                ),
              );
            },
            child: SizedBox(
              width: _menuWidth,
              child: Material(
                color: theme.cardTheme.color ?? scheme.surface,
                elevation: 8,
                shadowColor: scheme.shadow.withValues(alpha: 0.25),
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.large,
                  side: BorderSide(color: scheme.outlineVariant),
                ),
                clipBehavior: Clip.antiAlias,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: _menuHeight),
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    children: [
                      for (final option in widget.options)
                        _MenuItem<T>(
                          option: option,
                          selected: option.value == widget.value,
                          onTap: () => _select(option.value),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuItem<T> extends StatelessWidget {
  final PrayerDropdownOption<T> option;
  final bool selected;
  final VoidCallback onTap;

  const _MenuItem({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);

    return Semantics(
      selected: selected,
      button: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        child: Material(
          color: selected ? colors.tint : Colors.transparent,
          borderRadius: AppRadius.medium,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm + 2,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          option.title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: scheme.onSurface,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                        if (option.subtitle != null)
                          Text(
                            option.subtitle!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        if (option.badge != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              option.badge!,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: AppSpacing.sm),
                    Icon(
                      FlutterRemix.check_line,
                      size: AppIconSize.listInline,
                      color: colors.accent,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
