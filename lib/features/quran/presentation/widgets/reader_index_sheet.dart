import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../../../core/constants/mushaf.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/mushaf_colors.dart';
import '../../../../core/theme/reader_chrome_tokens.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/nav_pill.dart';
import '../../../../l10n/l10n.dart';
import '../../../home/presentation/widgets/bookmarks_tab.dart';
import '../../domain/ayah.dart';
import '../../domain/maqra.dart';
import '../../domain/quran_metadata_repository.dart';
import '../../domain/surah.dart';
import '../quran_labels.dart';
import 'index_tab_icons.dart';
import 'reader_glass_capsule.dart';

/// Opens the reader's Index — Surah, Parts and Bookmarks in one tabbed sheet
/// — reached from the top bar's hamburger button.
///
/// This replaced the standalone [ReaderBottomNav] destinations for those
/// (see that widget): one sheet the reader can flip between tabs in, rather
/// than separate places to leave and return from.
Future<void> showReaderIndexSheet(
  BuildContext context, {
  required int currentPage,
  required ValueChanged<int> onOpenPage,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // The Material 3 default caps a modal bottom sheet at 640 logical
    // pixels — meant for a phone held sideways or a tablet, but on a wide
    // window (the Windows build above all) it leaves the Index sheet
    // floating in the middle with bare space either side. This sheet is
    // meant to span whatever width it opens in.
    constraints: const BoxConstraints(),
    // Shape, colour, drag handle and swipe-to-dismiss all come from
    // `ThemeData.bottomSheetTheme`, so this is the same sheet as every other
    // menu in the app.
    builder: (context) =>
        _ReaderIndexSheet(currentPage: currentPage, onOpenPage: onOpenPage),
    sheetAnimationStyle: AnimationStyle(
      duration: AppMotion.duration(context, AppMotion.slow),
      reverseDuration: AppMotion.duration(context, AppMotion.standard),
      curve: AppMotion.enter,
      reverseCurve: AppMotion.exit,
    ),
  );
}

class _ReaderIndexSheet extends StatefulWidget {
  final int currentPage;
  final ValueChanged<int> onOpenPage;

  const _ReaderIndexSheet({
    required this.currentPage,
    required this.onOpenPage,
  });

  @override
  State<_ReaderIndexSheet> createState() => _ReaderIndexSheetState();
}

class _ReaderIndexSheetState extends State<_ReaderIndexSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(
    length: 3,
    vsync: this,
  )..addListener(_onTabControllerChanged);
  final TextEditingController _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Starts reading the verse text now, while the sheet slides up, so the
    // Parts tab finds it ready instead of loading it on its first frame.
    context.read<QuranMetadataRepository>().getAyah(1, 1).ignore();
  }

  /// [TabController] notifies on every frame of the swipe/animateTo
  /// animation, not just when the settled tab actually changes — a bare
  /// `setState` on every tick rebuilds the header, the search field and the
  /// whole [TabBarView] tree once per frame of a transition that is trying to
  /// look smooth, which is exactly what made it not. Tracking the index here
  /// and only calling `setState` when it has actually moved cuts that back to
  /// the one rebuild each tab switch needs.
  int _lastTabIndex = 0;

  void _onTabControllerChanged() {
    if (_tabController.index == _lastTabIndex) return;
    setState(() => _lastTabIndex = _tabController.index);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _search.dispose();
    super.dispose();
  }

  /// Closes the sheet, then hands the reader the page — the same
  /// close-then-navigate order every tab's rows use, so the reader is never
  /// left looking at the sheet over a page it has already left.
  void _openPage(int page) {
    Navigator.of(context).pop();
    widget.onOpenPage(page);
  }

  @override
  Widget build(BuildContext context) {
    final colors = ReaderChromeColors.of(context);
    final metadata = context.read<QuranMetadataRepository>();
    final surah = metadata.getSurahForPage(widget.currentPage);

    return FractionallySizedBox(
      heightFactor: 0.95,
      child: Column(
        children: [
          _Header(
            title: _IndexBottomTabBar._label(
              context.l10n,
              _tabController.index,
            ),
          ),
          if (_tabController.index == 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: _SearchField(controller: _search),
            ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _SurahTab(
                  search: _search,
                  currentSurahNumber: surah.number,
                  onOpenSurah: (s) => _openPage(s.startPage),
                  onOpenPage: _openPage,
                ),
                _PartsTab(
                  currentPage: widget.currentPage,
                  onOpenPage: _openPage,
                ),
                BookmarksTab(onOpenPage: _openPage),
              ],
            ),
          ),
          _IndexBottomTabBar(controller: _tabController, colors: colors),
        ],
      ),
    );
  }
}

/// The sheet's own tab switcher — the same floating glass capsule as the
/// reader's bottom nav ([ReaderBottomNav]) and the Hadith one: bare icons, and
/// the selected tab a soft pill holding its icon and name side by side.
class _IndexBottomTabBar extends StatelessWidget {
  final TabController controller;
  final ReaderChromeColors colors;

  const _IndexBottomTabBar({required this.controller, required this.colors});

  static const _destinations = IndexTabIcon.values;

  /// The tab's name — Index, Parts, Bookmarks — for [_destinations]' [index].
  static String _label(AppLocalizations l10n, int index) => switch (index) {
    0 => l10n.indexTabIndex,
    1 => l10n.indexTabParts,
    _ => l10n.indexTabBookmarks,
  };

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    // The same side margin as the search field and every row above it, so
    // the bar lines up with the sheet's content instead of running wider.
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        bottomInset + AppSpacing.sm,
      ),
      child: ReaderGlassCapsule(
        colors: colors,
        height: ReaderChromeSizes.bottomCapsuleHeight,
        child: Directionality(
          textDirection: context.interfaceDirection,
          child: NavPillRow(
            count: _destinations.length,
            selectedIndex: controller.index,
            itemBuilder: (context, index) {
              final isSelected = controller.index == index;
              final label = _label(context.l10n, index);
              return NavPillCell(
                // Outline when idle; solid with a gold detail when
                // selected — see [IndexTabGlyph].
                glyph: IndexTabGlyph(
                  icon: _destinations[index],
                  selected: isSelected,
                  ink: colors.inactive,
                  cutout: colors.surface,
                  size: ReaderChromeSizes.bottomNavIcon,
                ),
                label: label,
                semanticLabel: label,
                isSelected: isSelected,
                accent: colors.active,
                onTap: () => controller.animateTo(index),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The tab's name as the sheet's title. No close button: like every other
/// sheet, the drag handle above it and a swipe down dismiss it.
class _Header extends StatelessWidget {
  final String title;

  const _Header({required this.title});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = ReaderChromeColors.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          title,
          style: theme.textTheme.titleLarge?.copyWith(
            color: colors.active,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;

  const _SearchField({required this.controller});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return TextField(
      controller: controller,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: context.l10n.indexSearchSurahNames,
        prefixIcon: const Icon(FlutterRemix.search_line),
        filled: true,
        fillColor: scheme.surface,
        border: OutlineInputBorder(
          borderRadius: AppRadius.medium,
          borderSide: BorderSide.none,
        ),
        isDense: true,
      ),
    );
  }
}

/// A "Juz N" band above the first Surah of a new Juz' — the same grouping
/// [_PartsTab] lists explicitly, seen here from the Surah side instead.
class _PartHeader extends StatelessWidget {
  final int number;

  /// Opens the Juz' at its first page.
  final VoidCallback onTap;

  const _PartHeader({super.key, required this.number, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = ReaderChromeColors.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        0,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.small,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Row(
            children: [
              Container(width: 3, height: 12, color: colors.active),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  context.l10n.commonJuzPlain(number),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.active,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? FlutterRemix.arrow_left_s_line
                    : FlutterRemix.arrow_right_s_line,
                size: 16,
                color: colors.active,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One row of the index, filled solid with [ReaderChromeColors.active] when
/// it is where the Mushaf is currently open — the same gold the reader's own
/// chrome marks a selection with, carried into the sheet it opens from.
///
/// Shared by every list this sheet shows (Surah, Parts): one row shape means
/// flipping tabs never changes what a row looks like, only what it names.
class _IndexRow extends StatelessWidget {
  final int leadingNumber;
  final String title;
  final String subtitle;
  final String trailing;
  final bool isActive;
  final VoidCallback onTap;

  const _IndexRow({
    super.key,
    required this.leadingNumber,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = ReaderChromeColors.of(context);
    final ink = isActive ? scheme.surface : scheme.onSurface;
    final muted = isActive
        ? scheme.surface.withValues(alpha: 0.75)
        : scheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 3,
      ),
      child: Material(
        color: isActive ? colors.active : MushafColors.of(context).juzBand,
        borderRadius: AppRadius.medium,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.medium,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor: isActive
                      ? scheme.surface.withValues(alpha: 0.2)
                      : scheme.surface,
                  child: Text(
                    '$leadingNumber',
                    style: theme.textTheme.labelMedium?.copyWith(color: ink),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
                CircleAvatar(
                  radius: 13,
                  backgroundColor: isActive
                      ? scheme.surface.withValues(alpha: 0.2)
                      : scheme.surface,
                  child: Text(
                    trailing,
                    style: theme.textTheme.labelSmall?.copyWith(color: ink),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SurahTab extends StatefulWidget {
  final TextEditingController search;
  final int currentSurahNumber;
  final ValueChanged<Surah> onOpenSurah;
  final ValueChanged<int> onOpenPage;

  const _SurahTab({
    required this.search,
    required this.currentSurahNumber,
    required this.onOpenSurah,
    required this.onOpenPage,
  });

  @override
  State<_SurahTab> createState() => _SurahTabState();
}

class _SurahTabState extends State<_SurahTab> {
  // [ScrollablePositionedList] (not a plain [ListView]) because its
  // `initialScrollIndex` can land on a row before that row has ever been
  // laid out — a plain [ListView]'s [GlobalKey]-based `ensureVisible` this
  // replaced only worked for rows already built within the initial viewport
  // + cache extent, so a current Surah anywhere past the first screenful
  // (most of them) silently failed to focus at all.
  final ItemScrollController _scrollController = ItemScrollController();

  @override
  void initState() {
    super.initState();
    widget.search.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    widget.search.removeListener(_onSearchChanged);
    super.dispose();
  }

  void _onSearchChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final metadata = context.read<QuranMetadataRepository>();
    final query = widget.search.text.trim().toLowerCase();
    final allSurahs = metadata.getSurahs();
    final surahs = query.isEmpty
        ? allSurahs
        : allSurahs
              .where(
                (s) =>
                    s.transliteration.toLowerCase().contains(query) ||
                    s.meaning.toLowerCase().contains(query) ||
                    s.arabicName.contains(query),
              )
              .toList(growable: false);

    final juzStartPage = {
      for (final juz in metadata.getJuzList()) juz.number: juz.startPage,
    };
    final items = <Widget>[];
    int? lastPart;
    var currentIndex = 0;
    for (final surah in surahs) {
      final part = metadata.getPage(surah.startPage).juzNumber;
      if (query.isEmpty && part != lastPart) {
        items.add(
          _PartHeader(
            key: ValueKey('part_$part'),
            number: part,
            onTap: () =>
                widget.onOpenPage(juzStartPage[part] ?? surah.startPage),
          ),
        );
        lastPart = part;
      }
      if (surah.number == widget.currentSurahNumber) {
        currentIndex = items.length;
      }
      items.add(
        _IndexRow(
          key: ValueKey('surah_${surah.number}'),
          leadingNumber: surah.number,
          title: surah.localizedName(context.l10n),
          subtitle: context.l10n.indexSurahSubtitle(
            surah.ayahCount,
            surah.revelationType.label(context.l10n),
          ),
          trailing: '${surah.startPage}',
          isActive: surah.number == widget.currentSurahNumber,
          onTap: () => widget.onOpenSurah(surah),
        ),
      );
    }

    if (items.isEmpty) {
      return EmptyState(
        icon: FlutterRemix.search_line,
        title: context.l10n.indexNoSurahMatches,
      );
    }

    return ScrollablePositionedList.builder(
      itemScrollController: _scrollController,
      // Only honoured on this list's first build (later rebuilds, e.g. from
      // typing in search, don't re-jump) — the same "run once" behaviour the
      // old `_didAutoScroll` flag tracked by hand.
      initialScrollIndex: currentIndex,
      initialAlignment: 0.5,
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      itemCount: items.length,
      itemBuilder: (context, index) => items[index],
    );
  }
}

/// Where one Maqra' falls in the Hizb structure — four consecutive Maqra' to
/// a Hizb (240 Maqra' = 60 Hizb × 4). The first of the four opens the Hizb
/// itself, so it carries the Hizb's own number rather than a fraction; the
/// three after it are the ¼, ½ and ¾ quarter marks a Mushaf margin prints.
typedef _HizbMark = ({int hizbNumber, String badge, bool opensHizb});

_HizbMark _hizbMarkFor(int mushafWideMaqraNumber) {
  const maqraPerHizb = 4;
  final hizbNumber = ((mushafWideMaqraNumber - 1) ~/ maqraPerHizb) + 1;
  final quarter = (mushafWideMaqraNumber - 1) % maqraPerHizb;
  if (quarter == 0) {
    return (hizbNumber: hizbNumber, badge: '$hizbNumber', opensHizb: true);
  }
  const fractions = ['¼', '½', '¾'];
  return (
    hizbNumber: hizbNumber,
    badge: fractions[quarter - 1],
    opensHizb: false,
  );
}

/// Every Juz', each its own card holding the quarter-Hizb markers a Mushaf
/// margin prints for its eight Maqra' — the ayah each one opens with, a page
/// number, and its place in the Hizb it belongs to. The "Juz N" title
/// ([_PartHeader], the same one the Surah tab groups by) sits at the top of
/// the card rather than as a bare divider between runs, so each Juz' reads
/// as its own unit the way the Surah tab's rows already do.
///
/// [ListView.builder] over the 30 Juz' — not the 240 Maqra' — with a per-row
/// [FutureBuilder] for each card's own eight: only the Juz' cards actually on
/// screen ever ask [QuranMetadataRepository.getAyah] for their eight ayahs,
/// so scrolling past the other hundreds stays smooth.
class _PartsTab extends StatefulWidget {
  final int currentPage;
  final ValueChanged<int> onOpenPage;

  const _PartsTab({required this.currentPage, required this.onOpenPage});

  @override
  State<_PartsTab> createState() => _PartsTabState();
}

class _PartsTabState extends State<_PartsTab> {
  // [ScrollablePositionedList] for the same reason the Surah tab uses it: a
  // plain [ListView] only has built rows near the top, so a GlobalKey-based
  // `ensureVisible` silently did nothing for any Juz' past the first screenful.
  final ItemScrollController _scrollController = ItemScrollController();
  final Map<int, Future<Ayah>> _ayahCache = {};

  Future<Ayah> _ayahFor(QuranMetadataRepository metadata, Maqra maqra) {
    return _ayahCache.putIfAbsent(
      maqra.number,
      () => metadata.getAyah(maqra.startSurahId, maqra.startAyahNumber),
    );
  }

  @override
  Widget build(BuildContext context) {
    final metadata = context.read<QuranMetadataRepository>();
    final juzList = metadata.getJuzList();
    final maqraList = metadata.getMaqraList();
    final surahNames = {
      for (final surah in metadata.getSurahs())
        surah.number: surah.localizedName(context.l10n),
    };

    Maqra? current;
    for (final maqra in maqraList) {
      if (maqra.startPage > widget.currentPage) break;
      current = maqra;
    }
    final currentMaqraNumber =
        current?.number ?? (maqraList.isEmpty ? null : maqraList.first.number);

    // The Juz' the reader is in, taken from the reading page itself so it
    // stays right wherever the page falls within a Juz'.
    final currentJuzNumber = metadata
        .getPage(widget.currentPage.clamp(1, Mushaf.pageCount))
        .juzNumber;
    final currentJuzIndex = juzList
        .indexWhere((juz) => juz.number == currentJuzNumber)
        .clamp(0, juzList.length - 1);

    return ScrollablePositionedList.builder(
      itemScrollController: _scrollController,
      // Honoured on the first build only: the sheet opens already on the
      // Juz' being read, with no visible scroll.
      initialScrollIndex: currentJuzIndex,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      itemCount: juzList.length,
      itemBuilder: (context, index) {
        final juz = juzList[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Outside the card, the same divider the Surah tab groups by —
              // a Juz' is a heading over a card, not part of the card itself.
              _PartHeader(
                number: juz.number,
                onTap: () => widget.onOpenPage(juz.startPage),
              ),
              _JuzMarkerCard(
                maqraList: metadata.getMaqraForJuz(juz.number),
                surahNames: surahNames,
                currentMaqraNumber: currentMaqraNumber,
                ayahFor: (maqra) => _ayahFor(metadata, maqra),
                onOpenPage: widget.onOpenPage,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// One Juz's eight Maqra', listed as quarter-Hizb marker rows inside one
/// plain white card — the "Juz N" title itself sits above the card, not in
/// it (see [_PartsTabState.build]).
class _JuzMarkerCard extends StatelessWidget {
  final List<Maqra> maqraList;
  final Map<int, String> surahNames;
  final int? currentMaqraNumber;
  final Future<Ayah> Function(Maqra maqra) ayahFor;
  final ValueChanged<int> onOpenPage;

  const _JuzMarkerCard({
    required this.maqraList,
    required this.surahNames,
    required this.currentMaqraNumber,
    required this.ayahFor,
    required this.onOpenPage,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: scheme.surface,
      borderRadius: AppRadius.medium,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final maqra in maqraList)
            _MaqraMarkerRow(
              key: ValueKey('maqra_${maqra.number}'),
              maqra: maqra,
              mark: _hizbMarkFor(maqra.number),
              surahName: surahNames[maqra.startSurahId] ?? '',
              ayahFuture: ayahFor(maqra),
              isActive: maqra.number == currentMaqraNumber,
              onTap: () => onOpenPage(maqra.startPage),
            ),
        ],
      ),
    );
  }
}

/// One quarter-Hizb marker: the ayah it opens with, in the Mushaf's own
/// script, with the Hizb-quarter badge a margin prints beside it and the
/// page it falls on.
class _MaqraMarkerRow extends StatelessWidget {
  final Maqra maqra;
  final _HizbMark mark;
  final String surahName;
  final Future<Ayah> ayahFuture;
  final bool isActive;
  final VoidCallback onTap;

  const _MaqraMarkerRow({
    super.key,
    required this.maqra,
    required this.mark,
    required this.surahName,
    required this.ayahFuture,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = ReaderChromeColors.of(context);
    final ink = isActive ? scheme.surface : scheme.onSurface;
    final muted = isActive
        ? scheme.surface.withValues(alpha: 0.75)
        : scheme.onSurfaceVariant;
    final badgeFill = isActive
        ? scheme.surface.withValues(alpha: 0.2)
        : MushafColors.of(context).juzBand;
    // The Hizb-opening marker (a whole Hizb number — and so every Juz'
    // start too) is filled navy, the app's action fill, with white ink — not
    // the band tone every ¼/½/¾ badge and the page-number badge share — so
    // it reads as a different *kind* of number at a glance. `actionFill` is
    // the brand navy by day and the lighter active navy at night, where the
    // brand navy would vanish. On the active row, whose own fill is already
    // the strong tone, it falls back to the shared badge so it stays
    // visible.
    final appColors = AppColors.of(context);
    final hizbBadgeFill = mark.opensHizb && !isActive
        ? appColors.actionFill
        : badgeFill;
    final hizbBadgeInk = mark.opensHizb && !isActive
        ? appColors.onActionFill
        : ink;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs - 1),
      child: Material(
        color: isActive ? colors.active : Colors.transparent,
        borderRadius: AppRadius.medium,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.medium,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: hizbBadgeFill,
                  child: Text(
                    mark.badge,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: hizbBadgeInk,
                      fontWeight: mark.opensHizb
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FutureBuilder<Ayah>(
                        future: ayahFuture,
                        builder: (context, snapshot) {
                          // Two blank lines until the verse arrives, so the
                          // card is already its final height and the list
                          // does not jump as the texts fill in.
                          final text = snapshot.data?.text ?? ' \n ';
                          return Text(
                            text,
                            textDirection: TextDirection.rtl,
                            textAlign: TextAlign.right,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: ink,
                              height: 1.5,
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 2),
                      Text(
                        context.l10n.indexHizbLine(
                          mark.hizbNumber,
                          surahName,
                          maqra.startAyahNumber,
                        ),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                CircleAvatar(
                  radius: 13,
                  backgroundColor: badgeFill,
                  child: Text(
                    '${maqra.startPage}',
                    style: theme.textTheme.labelSmall?.copyWith(color: ink),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
