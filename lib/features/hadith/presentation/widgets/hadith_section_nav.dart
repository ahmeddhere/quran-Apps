import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../l10n/l10n.dart';
import '../../../quran/presentation/widgets/reader_bottom_nav.dart';
import '../hadith_page.dart';
import '../hadith_provider.dart';
import '../hadith_screen.dart';
import '../hadith_sessions_screen.dart';

/// The app's [ReaderBottomNav] as the Hadith section's list screens draw it
/// (collections, Fahras, Baab and hadith lists) — the Hadith counterpart of
/// `FiqhBottomNav`.
///
/// Hadith is the active section on all of them, so its Sessions slot opens
/// the *Hadith* sessions ([HadithSessionsScreen]) rather than leaving for the
/// Mushaf's, and resuming one opens the Hadith reader on its hadith. Its
/// Hadith slot returns to the collections; every other slot leaves the
/// section through [onSwitchDestination].
class HadithSectionNav extends StatelessWidget {
  /// See [HadithScreen.onSwitchDestination].
  final ValueChanged<ReaderDestination> onSwitchDestination;

  /// [ReaderDestination.hadith], or [ReaderDestination.sessions] on the
  /// sessions screen this opens.
  final ReaderDestination selected;

  const HadithSectionNav({
    super.key,
    required this.onSwitchDestination,
    this.selected = ReaderDestination.hadith,
  });

  static bool _isHadithRoot(Route<dynamic> route) =>
      route.settings.name == HadithScreen.routeName || route.isFirst;

  void _onSelected(BuildContext context, ReaderDestination destination) {
    switch (destination) {
      case ReaderDestination.hadith:
        Navigator.of(context).popUntil(_isHadithRoot);
      case ReaderDestination.sessions:
        if (selected == ReaderDestination.sessions) return;
        unawaited(_openSessions(context));
      case ReaderDestination.quran ||
          ReaderDestination.tools ||
          ReaderDestination.adawaat:
        onSwitchDestination(destination);
    }
  }

  Future<void> _openSessions(BuildContext context) async {
    final navigator = Navigator.of(context);
    final provider = context.read<HadithProvider>();
    final session = await HadithSessionsScreen.show(
      context,
      bottomNav: HadithSectionNav(
        selected: ReaderDestination.sessions,
        onSwitchDestination: onSwitchDestination,
      ),
    );
    final position = session?.hadith;
    if (position == null || !navigator.mounted) return;

    final book = provider.books
        .where((b) => b.id == position.bookId)
        .firstOrNull;
    final hadith = book == null
        ? null
        : await provider.getHadith(position.hadithId);
    if (!navigator.mounted) return;
    if (book == null || hadith == null || hadith.bookId != book.id) {
      ScaffoldMessenger.maybeOf(navigator.context)?.showSnackBar(
        SnackBar(content: Text(navigator.context.l10n.hadithNoLongerAvailable)),
      );
      return;
    }

    navigator.popUntil(_isHadithRoot);
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => HadithPage(
            book: book,
            initialHadithId: hadith.id,
            onSwitchDestination: onSwitchDestination,
          ),
        ),
      ),
    );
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
