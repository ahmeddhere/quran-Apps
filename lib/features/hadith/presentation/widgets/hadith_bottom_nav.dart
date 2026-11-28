import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/reader_chrome_tokens.dart';
import '../../../../core/widgets/nav_pill.dart';
import '../../../../l10n/l10n.dart';
import '../../../quran/presentation/widgets/index_tab_icons.dart';
import '../../../quran/presentation/widgets/reader_glass_capsule.dart';

/// Matches [ReaderBottomNav]'s own muted ink for an unselected destination,
/// so the two bars read as the same family even though they lead to different
/// places.
Color _mutedInk(BuildContext context) =>
    ReaderChromeColors.of(context).inactive;

/// Where the Hadith reader's own bottom bar can go.
///
/// Five, declared in reading order — the bar reads in the interface
/// language's direction (see [HadithBottomNav]), so [home] leads: on the
/// right in Arabic, on the left in Somali and English. Unlike [ReaderDestination] these are *not* app sections: this bar
/// belongs to the Hadith reading page alone and never replaces the app-wide
/// nav, which keeps carrying Quran/Fiqh/Tools/Sessions/Hadith everywhere
/// else.
enum HadithDestination {
  /// Back up to the Hadith feature's own home, the Nine Books — not out to
  /// the Mushaf, which is what the app-wide nav is for.
  home(FlutterRemix.home_line, preColouredAsset: 'home'),

  /// The current book's chapter index (فهرس الكتاب) — the section the reading
  /// page sits inside, and so the destination that stays lit while reading.
  /// Drawn with the app's own Hadith glyph — the same one the app-wide nav
  /// uses — from its four pre-coloured SVGs (see [_Destination]).
  books(FlutterRemix.book_2_line, preColouredAsset: 'hadith'),

  search(FlutterRemix.search_line, preColouredAsset: 'search'),

  /// The reader's saved hadiths — see `HadithBookmarksScreen`. Drawn with the
  /// Index sheet's own ribbon bookmark ([IndexTabGlyph]).
  bookmarks(FlutterRemix.bookmark_line, indexGlyph: IndexTabIcon.bookmarks),

  /// The reader's own menu sheet — table of contents, jump to a number,
  /// takhrij, share. A sheet rather than a screen, so it never lights up.
  more(FlutterRemix.apps_2_line, preColouredAsset: 'more');

  /// Fallback glyph, drawn when the destination has no asset of its own.
  final IconData icon;

  /// Base name under `assets/final-icons/svg/` of a glyph that ships as
  /// `<name>_<active|inactive>_<light|dark>.svg` and is drawn untinted.
  final String? preColouredAsset;

  /// A glyph shared with the Quran Index sheet's tabs.
  final IndexTabIcon? indexGlyph;

  const HadithDestination(this.icon, {this.preColouredAsset, this.indexGlyph});

  /// The word under the icon.
  String label(AppLocalizations l10n) => switch (this) {
    HadithDestination.home => l10n.hadithNavHome,
    HadithDestination.books => l10n.hadithNavBooks,
    HadithDestination.search => l10n.hadithNavSearch,
    HadithDestination.bookmarks => l10n.hadithNavSaved,
    HadithDestination.more => l10n.commonMore,
  };

  /// What a screen reader announces — fuller than [label].
  String semanticLabel(AppLocalizations l10n) => switch (this) {
    HadithDestination.home => l10n.hadithNavHomeSemantic,
    HadithDestination.books => l10n.hadithNavBooksSemantic,
    HadithDestination.search => l10n.hadithNavSearchSemantic,
    HadithDestination.bookmarks => l10n.hadithSavedTitle,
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
    const size = ReaderChromeSizes.bottomNavIcon;
    final preColoured = destination.preColouredAsset;
    final indexGlyph = destination.indexGlyph;
    final Widget glyph;
    if (preColoured != null) {
      final dark = Theme.of(context).brightness == Brightness.dark;
      glyph = SvgPicture.asset(
        'assets/final-icons/svg/${preColoured}_'
        '${isSelected ? 'active' : 'inactive'}_${dark ? 'dark' : 'light'}.svg',
        width: size,
        height: size,
      );
    } else if (indexGlyph != null) {
      glyph = IndexTabGlyph(
        icon: indexGlyph,
        selected: isSelected,
        ink: ink,
        // Only the solid ribbon has no cut-out lines, so this is never seen.
        cutout: Colors.transparent,
        size: size,
      );
    } else {
      glyph = Icon(destination.icon, size: size, color: ink);
    }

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
