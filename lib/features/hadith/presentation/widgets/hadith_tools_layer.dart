import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/progress_gauge.dart';
import '../../domain/hadith.dart';
import '../../domain/hadith_scholarly.dart';
import '../hadith_provider.dart';
import '../hadith_reader_colors.dart';
import 'hadith_tool_contents.dart';

/// The study tools pinned above the Hadith reader's bottom bar, in reading
/// order — the first sits on the right of the RTL row. Only those the hadith
/// on screen has data for are shown — see [HadithToolsLayer.visibleTools].
enum HadithTool {
  takhrij('تخريج', 'تخريج – الأحاديث المتعلقة'),
  hukm('حكم', 'حكم الحديث'),
  rawah('رواة', 'سلسلة الرواة'),
  sharh('شرح', 'شرح الحديث'),
  notes('ملاحظات', 'ملاحظات');

  /// The word on the button.
  final String label;

  /// The heading of the sheet the button opens.
  final String title;

  const HadithTool(this.label, this.title);
}

/// The Hadith reader's study-tools layer, filling the page: a fixed row of
/// [HadithTool] buttons resting [bottomInset] above the foot of the screen
/// (the reader's own floating bottom nav occupies that band), and the one
/// sheet a button opens, sliding up from behind the row over a dimmed page.
///
/// The row and the bottom nav are never covered: the backdrop and the
/// sheet stay within the area above the row, so tapping another tool while a
/// sheet is open swaps the sheet rather than stacking a second one. Tapping
/// the backdrop, the open tool's own button or the sheet's ✕, swiping the
/// sheet down, or Back closes it.
///
/// Every sheet reads [target] — the hadith on screen — and only what its
/// database records and the reader's own notes hold. A tool with nothing to
/// show for this hadith has no button at all ([visibleTools]).
class HadithToolsLayer extends StatefulWidget {
  /// Height reserved below the row — `HadithBottomNav.heightOf`.
  final double bottomInset;

  final HadithToolTarget target;

  /// The tools [target] has data for, decided by the reader from the
  /// database (see `HadithPage`). A sheet open on a tool that drops out of
  /// this set — the reader moved to a hadith without that data — closes.
  final Set<HadithTool> visibleTools;

  /// Opens another hadith by its row — a narration tapped in تخريج. The
  /// sheet closes first, so the reader lands on the hadith itself.
  final ValueChanged<Hadith> onOpenHadith;
  final ValueChanged<String> onNarratorTap;

  /// Opens a narrator's profile by id — a link tapped in رواة.
  final ValueChanged<int> onNarratorSelected;

  /// What each tool holds for [target], once loaded — the bar's counts and
  /// dimmed tools. Null while loading: every tool shows plainly.
  final HadithToolSummary? summary;

  const HadithToolsLayer({
    super.key,
    required this.bottomInset,
    required this.target,
    required this.visibleTools,
    required this.onOpenHadith,
    required this.onNarratorTap,
    required this.onNarratorSelected,
    this.summary,
  });

  /// The row's own height — what the page must leave clear, on top of the
  /// bottom nav's band, so its last line can scroll out from under the row.
  static const double barHeight = 56;

  @override
  State<HadithToolsLayer> createState() => _HadithToolsLayerState();
}

class _HadithToolsLayerState extends State<HadithToolsLayer>
    with SingleTickerProviderStateMixin {
  /// In on the drawer curve — fast start, long settle; out faster, since
  /// closing is the reader done with it.
  static const Duration _slideIn = Duration(milliseconds: 280);
  static const Duration _slideOut = Duration(milliseconds: 200);
  static const Curve _drawer = Cubic(0.32, 0.72, 0, 1);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _slideIn,
    reverseDuration: _slideOut,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: _drawer,
    reverseCurve: Curves.easeInCubic,
  );

  final GlobalKey _sheetKey = GlobalKey();

  /// The tool whose button is lit — null once a close has begun.
  HadithTool? _active;

  /// The tool whose sheet is drawn — kept through the closing slide so the
  /// sheet doesn't empty out as it leaves.
  HadithTool? _shown;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller
      ..duration = AppMotion.duration(context, _slideIn)
      ..reverseDuration = AppMotion.duration(context, _slideOut);
  }

  @override
  void didUpdateWidget(HadithToolsLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final active = _active;
    if (active != null && !widget.visibleTools.contains(active)) {
      unawaited(_close());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle(HadithTool tool) {
    if (_active == tool) {
      unawaited(_close());
      return;
    }
    setState(() {
      _active = tool;
      _shown = tool;
    });
    _controller.forward();
  }

  Future<void> _close() async {
    if (_active == null) return;
    setState(() => _active = null);
    await _controller.reverse();
    if (mounted && _active == null) setState(() => _shown = null);
  }

  void _openHadith(Hadith hadith) {
    unawaited(_close());
    widget.onOpenHadith(hadith);
  }

  double get _sheetHeight =>
      (_sheetKey.currentContext?.size?.height ?? 1).clamp(1, double.infinity);

  void _onDragUpdate(DragUpdateDetails details) {
    if (_active == null) return;
    _controller.value -= details.primaryDelta! / _sheetHeight;
  }

  void _onDragEnd(DragEndDetails details) {
    if (_active == null) return;
    final velocity = details.primaryVelocity ?? 0;
    if (velocity > 300 || _controller.value < 0.6) {
      unawaited(_close());
    } else {
      _controller.forward();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = HadithReaderColors.of(context);
    final shown = _shown;

    return PopScope(
      canPop: _active == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close());
      },
      child: Column(
        children: [
          Expanded(
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (shown != null) ...[
                    // The dimmed page behind the sheet.
                    FadeTransition(
                      opacity: _curve,
                      child: GestureDetector(
                        key: const Key('hadith-tool-backdrop'),
                        behavior: HitTestBehavior.opaque,
                        onTap: _close,
                        child: const ColoredBox(color: Colors.black54),
                      ),
                    ),
                    LayoutBuilder(
                      builder: (context, constraints) => Align(
                        alignment: Alignment.bottomCenter,
                        child: SlideTransition(
                          position: Tween(
                            begin: const Offset(0, 1),
                            end: Offset.zero,
                          ).animate(_curve),
                          child: GestureDetector(
                            onVerticalDragUpdate: _onDragUpdate,
                            onVerticalDragEnd: _onDragEnd,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxHeight: constraints.maxHeight * 0.75,
                              ),
                              child: _ToolSheet(
                                key: _sheetKey,
                                tool: shown,
                                target: widget.target,
                                onClose: _close,
                                onOpenHadith: _openHadith,
                                onNarratorTap: widget.onNarratorTap,
                                onNarratorSelected: widget.onNarratorSelected,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Material(
            color: colors.surface,
            child: _ToolsBar(
              tools: [
                for (final tool in HadithTool.values)
                  if (widget.visibleTools.contains(tool)) tool,
              ],
              active: _active,
              summary: widget.summary,
              onSelected: _toggle,
            ),
          ),
          SizedBox(height: widget.bottomInset),
        ],
      ),
    );
  }
}

/// The fixed row itself: one equal-width button per tool — its name, and
/// how much it holds for the hadith on screen ([summary]): a
/// count where one means something (تخريج's narrations, رواة's narrators),
/// and a dimmed button where it holds nothing. The open tool sits in the
/// navy capsule, the reader's one accent.
class _ToolsBar extends StatelessWidget {
  final List<HadithTool> tools;
  final HadithTool? active;
  final HadithToolSummary? summary;
  final ValueChanged<HadithTool> onSelected;

  const _ToolsBar({
    required this.tools,
    required this.active,
    required this.summary,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final colors = HadithReaderColors.of(context);
    return Container(
      height: HadithToolsLayer.barHeight,
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.chipFill)),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xs,
      ),
      // RTL, so the first tool sits on the right.
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Row(
          children: [
            for (final tool in tools)
              Expanded(
                child: _ToolButton(
                  tool: tool,
                  isActive: tool == active,
                  count: _countFor(tool),
                  isEmpty: _isEmpty(tool),
                  onTap: () => onSelected(tool),
                ),
              ),
          ],
        ),
      ),
    );
  }

  int? _countFor(HadithTool tool) {
    final s = summary;
    if (s == null) return null;
    return switch (tool) {
      HadithTool.takhrij => s.related,
      HadithTool.rawah => s.chain,
      _ => null,
    };
  }

  /// Unknown until [summary] arrives — and never for ملاحظات, where the
  /// reader writes their own.
  bool _isEmpty(HadithTool tool) {
    final s = summary;
    if (s == null) return false;
    return switch (tool) {
      HadithTool.takhrij => s.related == 0,
      HadithTool.hukm => !s.hasGrade,
      HadithTool.rawah => !s.hasRawah,
      HadithTool.sharh => !s.hasSharh,
      HadithTool.notes => false,
    };
  }
}

class _ToolButton extends StatefulWidget {
  final HadithTool tool;
  final bool isActive;
  final int? count;
  final bool isEmpty;
  final VoidCallback onTap;

  const _ToolButton({
    required this.tool,
    required this.isActive,
    required this.count,
    required this.isEmpty,
    required this.onTap,
  });

  @override
  State<_ToolButton> createState() => _ToolButtonState();
}

class _ToolButtonState extends State<_ToolButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final active = widget.isActive;
    final ink = active ? colors.onButtonFill : colors.onSurface;
    final count = widget.count;
    final fast = AppMotion.duration(context, AppMotion.press);

    return Semantics(
      button: true,
      selected: active,
      label: [
        widget.tool.title,
        if (count != null && count > 0) '$count',
      ].join(' '),
      excludeSemantics: true,
      child: GestureDetector(
        key: Key('hadith-tool-${widget.tool.name}'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapCancel: () => _setPressed(false),
        onTapUp: (_) => _setPressed(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          // Press feedback: the interface heard the tap.
          scale: _pressed ? 0.96 : 1,
          duration: fast,
          curve: Curves.easeOut,
          child: AnimatedOpacity(
            opacity: widget.isEmpty && !active ? 0.45 : 1,
            duration: AppMotion.duration(context, AppMotion.fast),
            child: AnimatedContainer(
              duration: AppMotion.duration(context, AppMotion.fast),
              curve: Curves.easeOut,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: active ? colors.buttonFill : Colors.transparent,
                borderRadius: AppRadius.large,
              ),
              alignment: Alignment.center,
              // The name, and beside it the count; scaled down rather than
              // clipped on a narrow phone.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.tool.label,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (count != null && count > 0) ...[
                      const SizedBox(width: 4),
                      Text(
                        '$count',
                        key: Key('hadith-tool-count-${widget.tool.name}'),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: active
                              ? colors.onButtonFill
                              : colors.onSurfaceMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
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

/// One tool's sheet: drag handle, title, ✕, and its body.
class _ToolSheet extends StatelessWidget {
  final HadithTool tool;
  final HadithToolTarget target;
  final VoidCallback onClose;
  final ValueChanged<Hadith> onOpenHadith;
  final ValueChanged<String> onNarratorTap;
  final ValueChanged<int> onNarratorSelected;

  const _ToolSheet({
    super.key,
    required this.tool,
    required this.target,
    required this.onClose,
    required this.onOpenHadith,
    required this.onNarratorTap,
    required this.onNarratorSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);

    return Material(
      key: Key('hadith-tool-sheet-${tool.name}'),
      color: colors.surface,
      borderRadius: AppRadius.sheet,
      clipBehavior: Clip.antiAlias,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: AppSpacing.sm),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.onSurfaceMuted.withValues(alpha: 0.4),
                  borderRadius: AppRadius.pill,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xl,
                AppSpacing.sm,
                AppSpacing.sm,
                0,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      tool.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('hadith-tool-close'),
                    icon: Icon(
                      FlutterRemix.close_line,
                      color: colors.onSurfaceMuted,
                    ),
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).closeButtonTooltip,
                    onPressed: onClose,
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.sm,
                  AppSpacing.xl,
                  AppSpacing.xl,
                ),
                // Keyed by tool *and* hadith: another hadith always gets a
                // fresh body, never the last one's loaded data.
                child: KeyedSubtree(
                  key: ValueKey('${tool.name}-${target.hadith.id}'),
                  child: switch (tool) {
                    HadithTool.takhrij => _TakhrijBody(
                      target: target,
                      onOpenHadith: onOpenHadith,
                    ),
                    HadithTool.hukm => HadithHukm(target: target),
                    HadithTool.rawah => HadithChain(
                      target: target,
                      onNarratorSelected: onNarratorSelected,
                      onNarratorTap: onNarratorTap,
                    ),
                    HadithTool.sharh => HadithSharh(target: target),
                    HadithTool.notes => HadithNotes(target: target),
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The two halves of the تخريج sheet.
enum _TakhrijTab {
  mutabaat('المتابعات'),
  shawahid('الشواهد');

  final String label;

  const _TakhrijTab(this.label);
}

/// تخريج: the المتابعات / الشواهد toggle over the narrations sunnah.com
/// groups with this hadith — loaded once, split by Companion (see
/// [HadithRelatedNarrations]).
class _TakhrijBody extends StatefulWidget {
  final HadithToolTarget target;
  final ValueChanged<Hadith> onOpenHadith;

  const _TakhrijBody({required this.target, required this.onOpenHadith});

  @override
  State<_TakhrijBody> createState() => _TakhrijBodyState();
}

class _TakhrijBodyState extends State<_TakhrijBody> {
  _TakhrijTab _tab = _TakhrijTab.mutabaat;

  late final Future<List<RelatedNarration>> _related = context
      .read<HadithProvider>()
      .relatedHadiths(widget.target.hadith);

  /// The compiler's own "وفي الباب عن …", if he gave one.
  late final Future<String?> _fiAlBab = context
      .read<HadithProvider>()
      .markupFor(widget.target.hadith)
      .then((markup) => fiAlBabSentence(markup?.slice(markup.tail)));

  static RelatedNarrationKind _kindOf(_TakhrijTab tab) => switch (tab) {
    _TakhrijTab.mutabaat => RelatedNarrationKind.mutabaah,
    _TakhrijTab.shawahid => RelatedNarrationKind.shahid,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);

    return FutureBuilder<List<RelatedNarration>>(
      future: _related,
      builder: (context, snapshot) {
        final loaded = snapshot.connectionState == ConnectionState.done;
        final related = snapshot.data ?? const <RelatedNarration>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // A segmented control: the two halves side by side in one
            // track, each with how many narrations it holds.
            Container(
              padding: const EdgeInsets.all(AppSpacing.xs),
              decoration: BoxDecoration(
                color: colors.chipFill,
                borderRadius: AppRadius.large,
              ),
              child: Row(
                children: [
                  for (final tab in _TakhrijTab.values)
                    Expanded(
                      child: _Segment(
                        key: Key('takhrij-${tab.name}'),
                        label: tab.label,
                        count: loaded
                            ? related
                                  .where((r) => r.kind == _kindOf(tab))
                                  .length
                            : null,
                        selected: tab == _tab,
                        onTap: () => setState(() => _tab = tab),
                      ),
                    ),
                ],
              ),
            ),
            AnimatedSwitcher(
              duration: AppMotion.duration(context, AppMotion.fast),
              child: KeyedSubtree(
                key: Key('takhrij-section-${_tab.name}'),
                child: !loaded
                    ? Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xxxl,
                        ),
                        child: Center(
                          child: ProgressGauge(
                            value: null,
                            size: 40,
                            strokeWidth: 4,
                            color: colors.accent,
                          ),
                        ),
                      )
                    : FutureBuilder<String?>(
                        future: _fiAlBab,
                        builder: (context, fiAlBab) => HadithRelatedNarrations(
                          related: related,
                          kind: _kindOf(_tab),
                          onOpenHadith: widget.onOpenHadith,
                          compilerShawahid: fiAlBab.data,
                          compilerBook: widget.target.book.nameAr,
                        ),
                      ),
              ),
            ),
            if (loaded && related.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              Text(
                'المصدر: sunnah.com',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceMuted,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// One half of the تخريج segmented control.
class _Segment extends StatelessWidget {
  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  const _Segment({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final ink = selected ? colors.onButtonFill : colors.onChipFill;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.duration(context, AppMotion.fast),
          curve: Curves.easeOut,
          height: AppSizes.minTapTarget,
          decoration: BoxDecoration(
            color: selected ? colors.buttonFill : Colors.transparent,
            borderRadius: AppRadius.medium,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Scaled down rather than overflowing on a narrow phone.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (count case final n?) ...[
                const SizedBox(width: AppSpacing.sm),
                Container(
                  constraints: const BoxConstraints(minWidth: 24),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? colors.onButtonFill.withValues(alpha: 0.18)
                        : colors.surface,
                    borderRadius: AppRadius.pill,
                  ),
                  child: Text(
                    '$n',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
