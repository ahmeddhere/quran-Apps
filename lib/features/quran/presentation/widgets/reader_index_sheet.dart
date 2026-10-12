import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/mushaf_colors.dart';
import '../../../../core/theme/reader_chrome_tokens.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../l10n/l10n.dart';
import '../../../home/presentation/widgets/bookmarks_tab.dart';
import '../../domain/ayah.dart';
import '../../domain/maqra.dart';
import '../../domain/quran_metadata_repository.dart';
import '../../domain/surah.dart';
import '../quran_labels.dart';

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
    // The default swipe-to-dismiss drag recognizer spans the whole sheet,
    // including the floating tab bar sitting right above the bottom edge —
    // a tap there that carries even a slight vertical wobble (normal for a
    // real touch, more so on a bar this close to the edge) can lose the
    // gesture arena to that recognizer instead of registering as a tap,
    // which is what a "tap doesn't register, try again" feel usually is.
    // The header's own [X] is the sheet's one way to dismiss now.
    enableDrag: false,
    builder: (context) =>
        _ReaderIndexSheet(currentPage: currentPage, onOpenPage: onOpenPage),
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
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: MushafColors.of(context).pageBackground,
          borderRadius: AppRadius.sheet,
        ),
        child: ClipRRect(
          borderRadius: AppRadius.sheet,
          child: Column(
            children: [
              _Header(
                title: _IndexBottomTabBar._label(
                  context.l10n,
                  _tabController.index,
                ),
                onClose: () => Navigator.of(context).pop(),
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
        ),
      ),
    );
  }
}

/// The sheet's own tab switcher — a floating bar lifted clear of the
/// sheet's own bottom edge (and the gesture inset below it), the same way
/// [ReaderBottomNav] floats clear of the screen's, rather than a
/// conventional bottom-nav sitting flush against it.
///
/// Every glyph is one of the app's own `assets/icon/` SVGs rather than a mix
/// of icon-font glyphs, and every glyph is drawn in the same flat black
/// [ReaderBarButton] already uses for the top bar — so the four destinations
/// read as one consistent set, and selection is carried by the pill behind
/// the active one rather than by recolouring the glyph itself.
class _IndexBottomTabBar extends StatelessWidget {
  final TabController controller;
  final ReaderChromeColors colors;

  const _IndexBottomTabBar({required this.controller, required this.colors});

  static const _destinations = [
    'assets/icon/menu.svg',
    'assets/icon/page.svg',
    'assets/icon/bookmark-fill.svg',
  ];

  /// The tab's name — Index, Parts, Bookmarks — for [_destinations]' [index].
  static String _label(AppLocalizations l10n, int index) => switch (index) {
    0 => l10n.indexTabIndex,
    1 => l10n.indexTabParts,
    _ => l10n.indexTabBookmarks,
  };

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        bottomInset + AppSpacing.sm,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: MushafColors.of(context).juzBand,
          borderRadius: AppRadius.large,
          border: Border.all(color: colors.hairline),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            children: [
              for (var i = 0; i < _destinations.length; i++)
                Expanded(
                  child: _IndexTabButton(
                    label: _label(context.l10n, i),
                    asset: _destinations[i],
                    isSelected: controller.index == i,
                    onTap: () => controller.animateTo(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IndexTabButton extends StatelessWidget {
  final String label;
  final String asset;
  final bool isSelected;
  final VoidCallback onTap;

  const _IndexTabButton({
    required this.label,
    required this.asset,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Ink and muted ink only — weight and shade carry the selected state, not
    // a filled circle behind the glyph, so the bar reads as one flat, minimal
    // set of controls rather than a row of little colour swatches. The
    // scheme's own inks rather than fixed black and grey, which left the
    // selected tab black-on-black in dark mode.
    final ink = isSelected ? scheme.onSurface : scheme.onSurfaceVariant;

    return InkResponse(
      onTap: onTap,
      containedInkWell: true,
      highlightShape: BoxShape.rectangle,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm - 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset(
              asset,
              width: 20,
              height: 20,
              colorFilter: ColorFilter.mode(ink, BlendMode.srcIn),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: ink,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String title;
  final VoidCallback onClose;

  const _Header({required this.title, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = ReaderChromeColors.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleLarge?.copyWith(
                color: colors.active,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          _CircleButton(
            icon: FlutterRemix.close_line,
            tooltip: context.l10n.commonClose,
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _CircleButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return IconButton(
      icon: Icon(icon, color: scheme.onSurface, size: AppIconSize.small),
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(
        backgroundColor: scheme.onSurface.withValues(alpha: 0.06),
        shape: const CircleBorder(),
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

  const _PartHeader({super.key, required this.number});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = ReaderChromeColors.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          Container(width: 3, height: 12, color: colors.active),
          const SizedBox(width: AppSpacing.xs),
          Text(
            context.l10n.commonJuzPlain(number),
            style: theme.textTheme.labelLarge?.copyWith(
              color: colors.active,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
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

  const _SurahTab({
    required this.search,
    required this.currentSurahNumber,
    required this.onOpenSurah,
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

    final items = <Widget>[];
    int? lastPart;
    var currentIndex = 0;
    for (final surah in surahs) {
      final part = metadata.getPage(surah.startPage).juzNumber;
      if (query.isEmpty && part != lastPart) {
        items.add(_PartHeader(key: ValueKey('part_$part'), number: part));
        lastPart = part;
      }
      if (surah.number == widget.currentSurahNumber) {
        currentIndex = items.length;
      }
      items.add(
        _IndexRow(
          key: ValueKey('surah_${surah.number}'),
          leadingNumber: surah.number,
          title: surah.transliteration,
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
  final Map<int, GlobalKey> _rowKeys = {};
  final Map<int, Future<Ayah>> _ayahCache = {};
  bool _didAutoScroll = false;

  GlobalKey _keyFor(int maqraNumber) =>
      _rowKeys.putIfAbsent(maqraNumber, () => GlobalKey());

  Future<Ayah> _ayahFor(QuranMetadataRepository metadata, Maqra maqra) {
    return _ayahCache.putIfAbsent(
      maqra.number,
      () => metadata.getAyah(maqra.startSurahId, maqra.startAyahNumber),
    );
  }

  void _autoScrollToCurrent(int currentMaqraNumber) {
    if (_didAutoScroll) return;
    final rowContext = _rowKeys[currentMaqraNumber]?.currentContext;
    if (rowContext == null) return;
    _didAutoScroll = true;
    Scrollable.ensureVisible(
      rowContext,
      alignment: 0.1,
      duration: AppMotion.duration(context, AppMotion.standard),
      curve: AppMotion.enter,
    );
  }

  @override
  Widget build(BuildContext context) {
    final metadata = context.read<QuranMetadataRepository>();
    final juzList = metadata.getJuzList();
    final maqraList = metadata.getMaqraList();
    final surahNames = {
      for (final surah in metadata.getSurahs())
        surah.number: surah.transliteration,
    };

    Maqra? current;
    for (final maqra in maqraList) {
      if (maqra.startPage > widget.currentPage) break;
      current = maqra;
    }
    final currentMaqraNumber =
        current?.number ?? (maqraList.isEmpty ? null : maqraList.first.number);

    if (currentMaqraNumber != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _autoScrollToCurrent(currentMaqraNumber),
      );
    }

    return ListView.builder(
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
              _PartHeader(number: juz.number),
              _JuzMarkerCard(
                maqraList: metadata.getMaqraForJuz(juz.number),
                surahNames: surahNames,
                currentMaqraNumber: currentMaqraNumber,
                ayahFor: (maqra) => _ayahFor(metadata, maqra),
                keyFor: _keyFor,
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
  final GlobalKey Function(int maqraNumber) keyFor;
  final ValueChanged<int> onOpenPage;

  const _JuzMarkerCard({
    required this.maqraList,
    required this.surahNames,
    required this.currentMaqraNumber,
    required this.ayahFor,
    required this.keyFor,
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
            KeyedSubtree(
              key: keyFor(maqra.number),
              child: _MaqraMarkerRow(
                maqra: maqra,
                mark: _hizbMarkFor(maqra.number),
                surahName: surahNames[maqra.startSurahId] ?? '',
                ayahFuture: ayahFor(maqra),
                isActive: maqra.number == currentMaqraNumber,
                onTap: () => onOpenPage(maqra.startPage),
              ),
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
                          final text = snapshot.data?.text ?? '';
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
