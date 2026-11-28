import 'dart:async';

import 'package:flutter/material.dart';

import '../../../quran/presentation/widgets/reader_bottom_nav.dart';
import '../fiqh_screen.dart';
import '../fiqh_sessions_screen.dart';

/// The app's [ReaderBottomNav] as every Fiqh screen draws it.
///
/// Fiqh is the active section on all of them, so its Sessions slot opens the
/// *Fiqh* sessions ([FiqhSessionsScreen]) rather than leaving for the
/// Mushaf's — the section the reader is in decides the kind of session, and
/// resuming one stays inside Fiqh. Fiqh lives inside the Library, so the
/// Library slot is the one lit on Fiqh screens; it and every other slot
/// leave the section through [onSwitchDestination].
class FiqhBottomNav extends StatelessWidget {
  /// See [FiqhScreen.onSwitchDestination].
  final ValueChanged<ReaderDestination> onSwitchDestination;

  /// [ReaderDestination.tools] (the Library), or [ReaderDestination.sessions]
  /// on the Fiqh sessions screen itself.
  final ReaderDestination selected;

  const FiqhBottomNav({
    super.key,
    required this.onSwitchDestination,
    this.selected = ReaderDestination.tools,
  });

  void _onSelected(BuildContext context, ReaderDestination destination) {
    if (destination == selected && destination == ReaderDestination.sessions) {
      return;
    }
    switch (destination) {
      case ReaderDestination.sessions:
        unawaited(
          FiqhSessionsScreen.open(
            context,
            onSwitchDestination: onSwitchDestination,
          ),
        );
      case ReaderDestination.quran ||
          ReaderDestination.adawaat ||
          ReaderDestination.tools ||
          ReaderDestination.hadith:
        onSwitchDestination(destination);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ReaderBottomNav(
      visible: true,
      selected: selected,
      onSelected: (destination) => _onSelected(context, destination),
    );
  }
}
