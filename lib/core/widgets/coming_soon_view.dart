import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'empty_state.dart';

/// A placeholder body for a destination that already has a slot in
/// navigation but no feature behind it yet — the same centred glyph, title
/// and short line every empty list in the app already uses (see
/// [EmptyState]), so an unfinished feature reads as a deliberate "not yet"
/// rather than a blank or broken screen.
class ComingSoonView extends StatelessWidget {
  final IconData icon;
  final String title;

  const ComingSoonView({super.key, required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: icon,
      title: title,
      subtitle: context.l10n.commonComingSoon,
    );
  }
}
