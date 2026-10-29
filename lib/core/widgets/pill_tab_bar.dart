import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// Tabs for an app bar set in the navy frame: a row of compact labels in the
/// frame's white ink, with a white pill behind the selected one. A tap sends
/// the pill springing to the new tab, a swipe of the [TabBarView] below
/// carries it with the finger, and wherever the pill passes over a label,
/// that part of the label turns navy — as if the pill inverted it.
///
/// Laid out in the ambient [Directionality]: the first tab sits at the start
/// edge, which is the right in a right-to-left screen.
class PillTabBar extends StatefulWidget implements PreferredSizeWidget {
  final List<String> labels;

  /// Null to use the enclosing [DefaultTabController].
  final TabController? controller;

  const PillTabBar({super.key, required this.labels, this.controller});

  static const double _tabHeight = 34;
  static const double _gap = AppSpacing.xs;
  static const double _labelPadding = AppSpacing.md;

  /// A short, slightly bouncy settle: lively without wobbling.
  static final SpringDescription _spring =
      SpringDescription.withDurationAndBounce(
        duration: const Duration(milliseconds: 600),
        bounce: 0.2,
      );

  @override
  Size get preferredSize => const Size.fromHeight(_tabHeight + AppSpacing.sm);

  @override
  State<PillTabBar> createState() => _PillTabBarState();
}

class _PillTabBarState extends State<PillTabBar>
    with SingleTickerProviderStateMixin {
  /// The pill's place, in tabs: 1.5 is halfway between the second and third.
  final _position = ValueNotifier<double>(0);

  late final AnimationController _spring = AnimationController.unbounded(
    vsync: this,
  )..addListener(() => _position.value = _spring.value);

  TabController? _tabs;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _attach();
  }

  @override
  void didUpdateWidget(PillTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) _attach();
  }

  void _attach() {
    final tabs = widget.controller ?? DefaultTabController.of(context);
    if (identical(tabs, _tabs)) return;
    _tabs?.animation?.removeListener(_onTabsMoved);
    _tabs?.removeListener(_onIndexChanged);
    _tabs = tabs;
    tabs.animation!.addListener(_onTabsMoved);
    tabs.addListener(_onIndexChanged);
    _spring.stop();
    _position.value = tabs.animation!.value;
  }

  /// Only for each tab's selected state; the pill itself never waits on a
  /// rebuild.
  void _onIndexChanged() => setState(() {});

  @override
  void dispose() {
    _tabs?.animation?.removeListener(_onTabsMoved);
    _tabs?.removeListener(_onIndexChanged);
    _spring.dispose();
    _position.dispose();
    super.dispose();
  }

  /// The pages moved. Mid-spring from a tap, the spring has the pill; a
  /// finger dragging the pages (no tap-driven change running) takes it back.
  void _onTabsMoved() {
    final tabs = _tabs!;
    if (_spring.isAnimating) {
      if (tabs.indexIsChanging) return;
      _spring.stop();
    }
    _position.value = tabs.animation!.value;
  }

  void _select(int index) {
    final tabs = _tabs!;
    if (index == tabs.index && !tabs.indexIsChanging) return;
    tabs.animateTo(index);
    if (MediaQuery.disableAnimationsOf(context)) {
      _spring.stop();
      _position.value = index.toDouble();
      return;
    }
    // A second tap mid-flight keeps the pill's speed rather than stopping it
    // dead and starting over.
    final velocity = _spring.isAnimating ? _spring.velocity : 0.0;
    _spring
      ..value = _position.value
      ..animateWith(
        SpringSimulation(
          PillTabBar._spring,
          _position.value,
          index.toDouble(),
          velocity,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final direction = Directionality.of(context);
    final style = DefaultTextStyle.of(context).style.merge(
      Theme.of(context).textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: colors.onFrame,
      ),
    );
    final scaler = MediaQuery.textScalerOf(context);
    final locale = Localizations.maybeLocaleOf(context);

    // Every tab's width, measured up front so the pill can be placed between
    // any two of them without waiting a frame for layout.
    final widths = [
      for (final label in widget.labels)
        (TextPainter(
              text: TextSpan(text: label, style: style),
              textDirection: direction,
              textScaler: scaler,
              locale: locale,
              maxLines: 1,
            )..layout()).width.ceilToDouble() +
            2 * PillTabBar._labelPadding,
    ];
    final total =
        widths.fold<double>(0, (sum, w) => sum + w) +
        PillTabBar._gap * (widths.length - 1);
    final starts = <double>[];
    var x = 0.0;
    for (final w in widths) {
      starts.add(direction == TextDirection.ltr ? x : total - x - w);
      x += w + PillTabBar._gap;
    }

    final row = Row(
      children: [
        for (var i = 0; i < widths.length; i++) ...[
          if (i > 0) const SizedBox(width: PillTabBar._gap),
          _Tab(
            label: widget.labels[i],
            width: widths[i],
            style: style,
            selected: i == _tabs!.index,
            onTap: () => _select(i),
          ),
        ],
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: total,
            height: PillTabBar._tabHeight,
            child: ValueListenableBuilder<double>(
              valueListenable: _position,
              child: row,
              builder: (context, position, row) {
                final pill = _pillAt(position, starts, widths);
                final from = pill.left / total;
                final to = pill.right / total;
                return CustomPaint(
                  painter: _PillPainter(pill, colors.onFrame),
                  // White ink everywhere but the pill's span, navy within it:
                  // the pill fills the bar's height, so only its two ends
                  // ever cross a label.
                  child: ShaderMask(
                    blendMode: BlendMode.srcIn,
                    shaderCallback: (bounds) => LinearGradient(
                      colors: [
                        colors.onFrame,
                        colors.onFrame,
                        colors.frame,
                        colors.frame,
                        colors.onFrame,
                        colors.onFrame,
                      ],
                      stops: [0, from, from, to, to, 1],
                    ).createShader(bounds),
                    child: row,
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// The pill at a fractional [position], eased between its neighbours —
  /// and carried a little past the end tabs when the spring overshoots.
  static Rect _pillAt(
    double position,
    List<double> starts,
    List<double> widths,
  ) {
    Rect at(int i) =>
        Rect.fromLTWH(starts[i], 0, widths[i], PillTabBar._tabHeight);
    if (widths.length == 1) return at(0);
    final i = position.floor().clamp(0, widths.length - 2);
    return Rect.lerp(at(i), at(i + 1), position - i)!;
  }
}

class _Tab extends StatelessWidget {
  final String label;
  final double width;
  final TextStyle style;
  final bool selected;
  final VoidCallback onTap;

  const _Tab({
    required this.label,
    required this.width,
    required this.style,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: width,
          height: PillTabBar._tabHeight,
          child: Center(
            child: Text(
              label,
              style: style,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
            ),
          ),
        ),
      ),
    );
  }
}

class _PillPainter extends CustomPainter {
  final Rect pill;
  final Color color;

  const _PillPainter(this.pill, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(pill, Radius.circular(pill.height / 2)),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_PillPainter old) =>
      old.pill != pill || old.color != color;
}
