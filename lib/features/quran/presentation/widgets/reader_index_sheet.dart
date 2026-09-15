import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/mushaf_colors.dart';
import '../../../../core/theme/reader_chrome_tokens.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../home/presentation/widgets/bookmarks_tab.dart';
import '../../domain/ayah.dart';
import '../../domain/maqra.dart';
import '../../domain/quran_metadata_repository.dart';
import '../../domain/surah.dart';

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
  VoidCallback? onMoreOptions,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _ReaderIndexSheet(
      currentPage: currentPage,
      onOpenPage: onOpenPage,
      onMoreOptions: onMoreOptions,
    ),
  );
}

class _ReaderIndexSheet extends StatefulWidget {
  final int currentPage;
  final ValueChanged<int> onOpenPage;
  final VoidCallback? onMoreOptions;

  const _ReaderIndexSheet({
    required this.currentPage,
    required this.onOpenPage,
    this.onMoreOptions,
  });

  @override
  State<_ReaderIndexSheet> createState() => _ReaderIndexSheetState();
}

class _ReaderIndexSheetState extends State<_ReaderIndexSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(
    length: 3,
    vsync: this,
  )..addListener(() => setState(() {}));
  final TextEditingController _search = TextEditingController();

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
                title: _IndexBottomTabBar._destinations[_tabController.index].label,
                onClose: () => Navigator.of(context).pop(),
                onMoreOptions: widget.onMoreOptions == null
                    ? null
                    : () {
                        Navigator.of(context).pop();
                        widget.onMoreOptions!();
                      },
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

/// The sheet's own tab switcher, pinned to its foot rather than under the
/// header — an icon-and-label destination bar in the same shape as
/// [ReaderBottomNav], the bar this sheet replaced, so the reader lands on a
/// familiar control instead of a Material [TabBar]'s unrelated theme colour.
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
    (label: 'Index', asset: 'assets/icon/menu.svg'),
    (label: 'Parts', asset: 'assets/icon/layout-dashboard.svg'),
    (label: 'Bookmarks', asset: 'assets/icon/bookmark-fill.svg'),
  ];

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: MushafColors.of(context).juzBand,
        border: Border(top: BorderSide(color: colors.hairline)),
      ),
      child: SafeArea(
        top: false,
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
                    label: _destinations[i].label,
                    asset: _destinations[i].asset,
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

    // A fixed-size circle around the glyph alone, present (transparent) or
    // not: every destination reserves the exact same height whether or not
    // it is the selected one, so the row of four never shifts as the reader
    // taps between them — the hamburger sits at the same height as every
    // other icon here, selected or not.
    return InkResponse(
      onTap: onTap,
      containedInkWell: true,
      highlightShape: BoxShape.rectangle,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: isSelected
                  ? Colors.black
                  : Colors.transparent,
              child: SvgPicture.asset(
                asset,
                width: 18,
                height: 18,
                colorFilter: ColorFilter.mode(
                  isSelected ? Colors.white : Colors.black,
                  BlendMode.srcIn,
                ),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: Colors.black,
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
  final VoidCallback? onMoreOptions;

  const _Header({
    required this.title,
    required this.onClose,
    this.onMoreOptions,
  });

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
          if (onMoreOptions != null)
            _CircleButton(
              icon: FlutterRemix.more_line,
              tooltip: 'More options',
              onPressed: onMoreOptions!,
            ),
          const SizedBox(width: AppSpacing.sm),
          _CircleButton(
            icon: FlutterRemix.close_line,
            tooltip: 'Close',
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
      icon: Icon(icon, color: scheme.onSurface, size: 18),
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
        hintText: 'Search in Sorah(s) names',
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

/// A "Part N" band above the first Surah of a new Juz' — the same grouping
/// [JuzTab] lists explicitly, seen here from the Surah side instead.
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
            'Part $number',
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
                    style: TextStyle(color: ink, fontSize: 10),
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
  final Map<int, GlobalKey> _rowKeys = {};

  /// Runs once: after that the reader may have scrolled on purpose, and a
  /// later rebuild (e.g. from typing in search) must not snap them back.
  bool _didAutoScroll = false;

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

  GlobalKey _keyFor(int surahNumber) =>
      _rowKeys.putIfAbsent(surahNumber, () => GlobalKey());

  void _autoScrollToCurrent() {
    if (_didAutoScroll || widget.search.text.trim().isNotEmpty) return;
    final rowContext = _rowKeys[widget.currentSurahNumber]?.currentContext;
    if (rowContext == null) return;
    _didAutoScroll = true;
    Scrollable.ensureVisible(
      rowContext,
      alignment: 0.3,
      duration: AppMotion.duration(context, AppMotion.standard),
      curve: AppMotion.enter,
    );
  }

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
    for (final surah in surahs) {
      final part = metadata.getPage(surah.startPage).juzNumber;
      if (query.isEmpty && part != lastPart) {
        items.add(_PartHeader(key: ValueKey('part_$part'), number: part));
        lastPart = part;
      }
      items.add(
        KeyedSubtree(
          key: _keyFor(surah.number),
          child: _IndexRow(
            leadingNumber: surah.number,
            title: surah.transliteration,
            subtitle: 'verse ${surah.ayahCount} - ${surah.revelationType.label}',
            trailing: '${surah.startPage}',
            isActive: surah.number == widget.currentSurahNumber,
            onTap: () => widget.onOpenSurah(surah),
          ),
        ),
      );
    }

    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _autoScrollToCurrent(),
    );

    if (items.isEmpty) {
      return const EmptyState(
        icon: FlutterRemix.search_line,
        title: 'No Surah matches',
      );
    }

    return ListView(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      children: items,
    );
  }
}

/// Where one Maqra' falls in the Hizb structure — four consecutive Maqra' to
/// a Hizb (240 Maqra' = 60 Hizb × 4), the same derivation
/// [ReadingSegments._deriveHizb] uses. The first of the four opens the Hizb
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

/// Every Maqra' in the Mushaf, in order, as the quarter-Hizb markers a Mushaf
/// margin prints — each one the ayah it opens with, a page number, and its
/// place in the Hizb it belongs to. A "Juz' N" band ([_PartHeader], the same
/// one the Surah tab groups by) opens every run of eight, since a Juz' is
/// exactly eight Maqra'.
///
/// [ListView.builder] and a per-row [FutureBuilder] rather than loading all
/// 240 ayahs up front: only the handful of rows on screen ever ask
/// [QuranMetadataRepository.getAyah] for their text, so scrolling past the
/// other hundreds stays as smooth as scrolling the Surah tab's plain list.
class _PartsTab extends StatefulWidget {
  final int currentPage;
  final ValueChanged<int> onOpenPage;

  const _PartsTab({required this.currentPage, required this.onOpenPage});

  @override
  State<_PartsTab> createState() => _PartsTabState();
}

class _PartsTabState extends State<_PartsTab> {
  static const _maqraPerJuz = 8;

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
    final maqraList = metadata.getMaqraList();
    final surahNames = {
      for (final surah in metadata.getSurahs()) surah.number: surah.transliteration,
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
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      itemCount: maqraList.length,
      itemBuilder: (context, index) {
        final maqra = maqraList[index];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (index % _maqraPerJuz == 0)
              _PartHeader(number: maqra.juzNumber),
            KeyedSubtree(
              key: _keyFor(maqra.number),
              child: _MaqraMarkerRow(
                maqra: maqra,
                mark: _hizbMarkFor(maqra.number),
                surahName: surahNames[maqra.startSurahId] ?? '',
                ayahFuture: _ayahFor(metadata, maqra),
                isActive: maqra.number == currentMaqraNumber,
                onTap: () => widget.onOpenPage(maqra.startPage),
              ),
            ),
          ],
        );
      },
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

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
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
                  backgroundColor: badgeFill,
                  child: Text(
                    mark.badge,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: ink,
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
                        'Hizb ${mark.hizbNumber} · $surahName: '
                        '${maqra.startAyahNumber}',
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
                    style: TextStyle(color: ink, fontSize: 10),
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


