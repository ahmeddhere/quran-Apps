import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/reader_chrome_tokens.dart';
import '../../../../core/widgets/nav_pill.dart';
import '../../../../l10n/l10n.dart';
import '../../../quran/presentation/widgets/reader_glass_capsule.dart';

/// Matches [ReaderBottomNav]'s own muted ink for an unselected destination,
/// so the two bars read as the same family even though they lead to different
/// places.
Color _mutedInk(BuildContext context) =>
    ReaderChromeColors.of(context).inactive;

/// Where the Hadith reader's own bottom bar can go.
///
/// Four, declared in reading order — the bar reads in the interface
/// language's direction (see [HadithBottomNav]), so [home] leads: on the
/// right in Arabic, on the left in Somali and English. Unlike [ReaderDestination] these are *not* app sections: this bar
/// belongs to the Hadith reading page alone and never replaces the app-wide
/// nav, which keeps carrying Quran/Fiqh/Tools/Sessions/Hadith everywhere
/// else.
enum HadithDestination {
  /// Back up to the Hadith feature's own home, the Nine Books — not out to
  /// the Mushaf, which is what the app-wide nav is for.
  home(FlutterRemix.home_line),

  /// The current book's chapter index (فهرس الكتاب) — the section the reading
  /// page sits inside, and so the destination that stays lit while reading.
  books(FlutterRemix.book_2_line),

  search(FlutterRemix.search_line),

  /// The reader's own menu sheet — table of contents, jump to a number,
  /// takhrij, share. A sheet rather than a screen, so it never lights up.
  more(FlutterRemix.apps_2_line);

  final IconData icon;

  const HadithDestination(this.icon);

  /// The word under the icon.
  String label(AppLocalizations l10n) => switch (this) {
    HadithDestination.home => l10n.hadithNavHome,
    HadithDestination.books => l10n.hadithNavBooks,
    HadithDestination.search => l10n.hadithNavSearch,
    HadithDestination.more => l10n.commonMore,
  };

  /// What a screen reader announces — fuller than [label].
  String semanticLabel(AppLocalizations l10n) => switch (this) {
    HadithDestination.home => l10n.hadithNavHomeSemantic,
    HadithDestination.books => l10n.hadithNavBooksSemantic,
    HadithDestination.search => l10n.hadithNavSearchSemantic,
    HadithDestination.more => l10n.hadithNavMoreSemantic,
  };
}

/// The Hadith reading page's own floating bar — the same glass capsule the
/// Mushaf's chrome is built from (see [ReaderGlassCapsule]), carrying the
/// Hadith feature's own destinations instead of the app's.
///
/// Laid out in the interface language's direction
/// ([AppLocalizationsContext.interfaceDirection]) — right-to-left in Arabic,
/// left-to-right otherwise — exactly as [ReaderBottomNav] is, not the ambient
/// [Directionality]: every Hadith screen sets a fixed RTL body for its Arabic
/// text, and the bar must not inherit that.
class HadithBottomNav extends StatelessWidget {
  /// The destination that turns primary green, or null while none applies —
  /// the pushed screens and the menu sheet leave the reader where it was, so
  /// selection marks which section is being read, not where a tap last went.
  final HadithDestination? selected;
  final ValueChanged<HadithDestination> onSelected;

  const HadithBottomNav({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  /// The band at the foot of the screen the bar needs — what a caller must
  /// leave clear above it. Mirrors `ReaderBottomNav.heightOf`.
  static double heightOf(BuildContext context) =>
      ReaderChromeSizes.capsuleMargin +
      ReaderChromeSizes.bottomCapsuleHeight +
      ReaderChromeSizes.capsuleMargin +
      MediaQuery.viewPaddingOf(context).bottom;

  @override
  Widget build(BuildContext context) {
    final colors = ReaderChromeColors.of(context);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(
        left: ReaderChromeSizes.capsuleMargin,
        right: ReaderChromeSizes.capsuleMargin,
        bottom: bottomInset + ReaderChromeSizes.capsuleMargin,
      ),
      child: ReaderGlassCapsule(
        colors: colors,
        height: ReaderChromeSizes.bottomCapsuleHeight,
        child: Directionality(
          textDirection: context.interfaceDirection,
          child: NavPillRow(
            count: HadithDestination.values.length,
            selectedIndex: selected?.index,
            itemBuilder: (context, index) {
              final destination = HadithDestination.values[index];
              return _Destination(
                destination: destination,
                isSelected: destination == selected,
                onTap: () => onSelected(destination),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Destination extends StatelessWidget {
  final HadithDestination destination;
  final bool isSelected;
  final VoidCallback onTap;

  const _Destination({
    required this.destination,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // The selection accent, matching [ReaderBottomNav].
    final primary = ReaderChromeColors.of(context).active;
    final ink = isSelected ? primary : _mutedInk(context);
    final glyph = Icon(
      destination.icon,
      size: ReaderChromeSizes.bottomNavIcon,
      color: ink,
    );

    return NavPillCell(
      glyph: glyph,
      label: destination.label(context.l10n),
      semanticLabel: destination.semanticLabel(context.l10n),
      isSelected: isSelected,
      accent: primary,
      onTap: onTap,
    );
  }
}
