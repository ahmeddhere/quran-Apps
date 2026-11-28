import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_tokens.dart';
import '../theme/directional_icons.dart';
import 'accent_tile.dart';

/// One row of an [showAppMenu] sheet.
///
/// Every entry carries an icon: a menu of bare labels gives the eye nothing to
/// aim at, and the glyph is what makes an action recognisable at a glance on
/// the second and every later visit.
class AppMenuEntry {
  final IconData icon;

  /// A pre-coloured duotone glyph drawn in place of [icon]: an asset path
  /// without its theme suffix, e.g. `assets/ayah-actions/tafsir`, completed
  /// with `_light.svg` or `_dark.svg`. Used where a menu repeats the ayah
  /// action sheet's tiles, so the same action wears the same glyph in both.
  final String? svgGlyph;

  final String label;

  /// One short line under [label] saying what the action does. Optional, but
  /// it is what turns a list of verbs into a menu someone can read.
  final String? description;

  /// Current state when this entry is a switch; null when it is a one-shot
  /// action.
  ///
  /// A switch says what the setting is *now*, which a plain row cannot: the
  /// old menu's "Dark Mode" row looked identical whether dark mode was on or
  /// off.
  final bool? toggled;

  /// Run when the row is chosen. The sheet closes first, for every row.
  final VoidCallback onSelected;

  const AppMenuEntry({
    required this.icon,
    required this.label,
    required this.onSelected,
    this.description,
    this.toggled,
    this.svgGlyph,
  });
}

/// A titled group of entries. [title] is null for a menu too short to need
/// dividing up — a lone header over a lone row is noise.
class AppMenuSection {
  final String? title;
  final List<AppMenuEntry> entries;

  const AppMenuSection({required this.entries, this.title});
}

/// Opens the app's menu as a bottom sheet.
///
/// A sheet rather than a dropdown under the ⋮ button, for three reasons:
/// the ⋮ sits in the top-right corner, which is the hardest point on a phone
/// to reach with the thumb that is already holding it; a sheet has the width
/// to carry an icon, a label and a description per row instead of a bare
/// verb; and it has the room to group actions under headings.
///
/// [sectionsBuilder] is called with the *sheet's* context, which is rebuilt
/// each time the sheet reopens so a toggle row always reflects the current
/// state.
Future<void> showAppMenu(
  BuildContext context, {
  required List<AppMenuSection> Function(BuildContext context) sectionsBuilder,
}) {
  return showModalBottomSheet<void>(
    context: context,
    // Surface, shape, drag handle and elevation all come from
    // `ThemeData.bottomSheetTheme`, so every menu in the app is the same sheet.
    builder: (context) => _AppMenuSheet(sections: sectionsBuilder(context)),
    sheetAnimationStyle: AnimationStyle(
      duration: AppMotion.duration(context, AppMotion.slow),
      // Quicker on the way out: the choice is made, the sheet is only in the
      // way now.
      reverseDuration: AppMotion.duration(context, AppMotion.standard),
      curve: AppMotion.enter,
      reverseCurve: AppMotion.exit,
    ),
  );
}

class _AppMenuSheet extends StatelessWidget {
  final List<AppMenuSection> sections;

  const _AppMenuSheet({required this.sections});

  @override
  Widget build(BuildContext context) {
    // viewPadding, not padding: the gesture bar's inset must still be cleared
    // when a keyboard elsewhere has collapsed `padding` to zero.
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    // One running count across every section, so the entrance stagger keeps
    // flowing down the sheet instead of restarting at each heading.
    var itemIndex = 0;

    final children = <Widget>[];
    for (var s = 0; s < sections.length; s++) {
      final section = sections[s];

      // A section that carries no heading of its own would otherwise abut the
      // group above it and read as part of it — "Settings" looking like one
      // more Display row. A hairline says "different group" without spending a
      // whole heading on a single row.
      if (section.title == null && s != 0) {
        children.add(const _SectionDivider());
      }

      if (section.title != null) {
        children.add(
          _StaggeredItem(
            index: itemIndex++,
            child: _SectionHeader(title: section.title!),
          ),
        );
      }

      for (final entry in section.entries) {
        children.add(
          _StaggeredItem(
            index: itemIndex++,
            child: _MenuRow(entry: entry),
          ),
        );
      }
    }

    return SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset + AppSpacing.sm),
        // A sheet is capped at a fraction of the screen. The menu fits well
        // inside that today, but a long section or a large text scale must
        // scroll rather than overflow.
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );
  }
}

/// Fades each row in with a short upward drift, one after another down the
/// sheet.
///
/// The sheet itself slides up as a slab; without this the rows arrive as a
/// finished block, which reads as a screenshot rather than a menu opening.
/// The stagger is deliberately small — a reader who opens this menu many times
/// a day must never be made to wait on it — and collapses to nothing when the
/// platform asks for reduced motion.
class _StaggeredItem extends StatefulWidget {
  final int index;
  final Widget child;

  const _StaggeredItem({required this.index, required this.child});

  @override
  State<_StaggeredItem> createState() => _StaggeredItemState();
}

class _StaggeredItemState extends State<_StaggeredItem> {
  /// [AppMotion.stagger] between rows, capped so a long menu's last row is
  /// not left trailing far behind the sheet.
  static Duration _delayFor(int index) => AppMotion.staggerDelay(index);

  bool _shown = false;

  @override
  void initState() {
    super.initState();
    // Read once, off the first frame: MediaQuery is not available in
    // initState, and by post-frame the sheet's route is in the tree.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        setState(() => _shown = true);
        return;
      }
      Future<void>.delayed(_delayFor(widget.index), () {
        if (mounted) setState(() => _shown = true);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final motion = AppMotion.duration(context, AppMotion.standard);
    return AnimatedSlide(
      offset: _shown ? Offset.zero : const Offset(0, 0.14),
      duration: motion,
      curve: AppMotion.enter,
      child: AnimatedOpacity(
        opacity: _shown ? 1 : 0,
        duration: motion,
        curve: AppMotion.enter,
        child: widget.child,
      ),
    );
  }
}

/// A hairline between two groups where the lower one has no heading to set it
/// apart.
class _SectionDivider extends StatelessWidget {
  const _SectionDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: AppSpacing.md,
      thickness: 1,
      indent: AppSpacing.xl,
      endIndent: AppSpacing.xl,
      color: Theme.of(
        context,
      ).colorScheme.outlineVariant.withValues(alpha: 0.5),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      header: true,
      child: Padding(
        // Directional, not left/right: in an RTL locale the header has to start
        // on the same edge as the labels it heads.
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.xl,
          AppSpacing.lg,
          AppSpacing.xl,
          AppSpacing.sm,
        ),
        child: Text(
          title,
          // The same quiet label as every [SectionHeader] in the app, so a
          // menu's groups read like any list's.
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final AppMenuEntry entry;

  const _MenuRow({required this.entry});

  /// Comfortably past the 48dp minimum. The old menu's rows were 40dp, which
  /// is under it; a menu is exactly where a mis-tap costs the most, because
  /// every neighbour is also an action.
  static const double _minHeight = 56;

  void _select(BuildContext context) {
    // The same tick the reader uses when a verse is picked: a menu choice is a
    // commit, and the phone should say so under the thumb.
    HapticFeedback.selectionClick();
    Navigator.of(context).pop();
    entry.onSelected();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final description = entry.description;
    final isOn = entry.toggled == true;

    // One node for the whole row, so a screen reader announces "Dark Mode,
    // switch, on" rather than reading the label and the switch separately.
    return MergeSemantics(
      child: Semantics(
        toggled: entry.toggled,
        child: InkWell(
          onTap: () => _select(context),
          // A wash of the accent under the press, matching the accent tile in
          // front of the row rather than the stock grey splash.
          highlightColor: scheme.primary.withValues(alpha: 0.06),
          splashColor: scheme.primary.withValues(alpha: 0.10),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _minHeight),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.xl,
                vertical: AppSpacing.md,
              ),
              child: Row(
                children: [
                  AccentTile(
                    child: entry.svgGlyph == null
                        ? Icon(
                            entry.icon,
                            size: AppIconSize.listInline,
                            color: scheme.primary,
                          )
                        : SvgPicture.asset(
                            '${entry.svgGlyph}_'
                            '${theme.brightness == Brightness.dark ? 'dark' : 'light'}.svg',
                            width: AppIconSize.listInline,
                            height: AppIconSize.listInline,
                          ),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          entry.label,
                          style: theme.textTheme.titleMedium?.copyWith(
                            // An "on" switch row is tinted to match, so the
                            // active state reads from the label too and not
                            // the switch alone.
                            color: isOn ? scheme.primary : scheme.onSurface,
                            fontWeight: isOn ? FontWeight.w600 : null,
                          ),
                        ),
                        if (description != null) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            description,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  _Trailing(entry: entry, onSelected: () => _select(context)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A switch for a setting, a chevron for an action.
///
/// The chevron is [DirectionalIcons.forwardChevron], mirrored in an RTL
/// layout so it always points the way reading continues. It is kept faint:
/// it is a hint that the row leads somewhere, not something to look at.
class _Trailing extends StatelessWidget {
  final AppMenuEntry entry;
  final VoidCallback onSelected;

  const _Trailing({required this.entry, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final toggled = entry.toggled;

    if (toggled != null) {
      return ExcludeSemantics(
        // The row already carries the toggle semantics; the switch here is the
        // visible state, and tapping it takes the same path as the row.
        child: Switch(value: toggled, onChanged: (_) => onSelected()),
      );
    }

    return Icon(
      DirectionalIcons.forwardChevron,
      size: AppIconSize.small,
      color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
    );
  }
}
