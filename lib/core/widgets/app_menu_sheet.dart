import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import 'accent_tile.dart';

/// One row of an [showAppMenu] sheet.
///
/// Every entry carries an icon: a menu of bare labels gives the eye nothing to
/// aim at, and the glyph is what makes an action recognisable at a glance on
/// the second and every later visit.
class AppMenuEntry {
  final IconData icon;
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
            children: [
              for (final section in sections) ...[
                if (section.title != null)
                  _SectionHeader(title: section.title!),
                for (final entry in section.entries) _MenuRow(entry: entry),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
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
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          letterSpacing: 0.6,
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
    Navigator.of(context).pop();
    entry.onSelected();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final description = entry.description;

    // One node for the whole row, so a screen reader announces "Dark Mode,
    // switch, on" rather than reading the label and the switch separately.
    return MergeSemantics(
      child: Semantics(
        toggled: entry.toggled,
        child: InkWell(
          onTap: () => _select(context),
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
                    child: Icon(entry.icon, size: 20, color: scheme.primary),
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
                            color: scheme.onSurface,
                          ),
                        ),
                        if (description != null) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            description,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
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
/// The chevron is [Icons.chevron_right] resolved *directionally*, so it points
/// the way the sheet will move — leftward in an RTL layout.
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
      Icons.chevron_right,
      size: 20,
      color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
    );
  }
}
