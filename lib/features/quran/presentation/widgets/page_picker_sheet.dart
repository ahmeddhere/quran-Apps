import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/mushaf.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/reader_chrome_tokens.dart';
import '../../domain/maqra.dart';
import '../../domain/quran_metadata_repository.dart';
import 'go_to_page_dialog.dart';

/// A quick page scrubber: where the reader is (Surah, ayah, Hizb quarter),
/// a strip of nearby pages to jump between with a tap, and a full-Mushaf
/// progress bar to drag across a longer distance.
///
/// This is the fast, glanceable way to move a few pages in either direction.
/// It does not replace [GoToPageDialog] — landing on an exact verse or a
/// named Surah still wants a field to type into, not a strip five pages
/// wide — so the sheet's own footer opens that dialog, and either one
/// popping with a page closes this sheet with it too.
///
/// Pops with the page the reader landed on, or null if dismissed — the same
/// contract [GoToPageDialog] and [BookmarksScreen] already use, so every
/// call site turns the reader to the result in place.
class PagePickerSheet extends StatefulWidget {
  final int currentPage;

  const PagePickerSheet({super.key, required this.currentPage});

  static Future<int?> show(BuildContext context, {required int currentPage}) {
    return showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PagePickerSheet(currentPage: currentPage),
      sheetAnimationStyle: AnimationStyle(
        duration: AppMotion.duration(context, AppMotion.slow),
        reverseDuration: AppMotion.duration(context, AppMotion.standard),
        curve: AppMotion.enter,
        reverseCurve: AppMotion.exit,
      ),
    );
  }

  @override
  State<PagePickerSheet> createState() => _PagePickerSheetState();
}

class _PagePickerSheetState extends State<PagePickerSheet> {
  /// How many pages the strip shows on each side of the centre one.
  static const int _neighbours = 2;

  /// The page the strip and header are currently reading off — not yet
  /// confirmed until the reader taps a number. Dragging the progress bar
  /// only ever moves this; it never pops the sheet on its own.
  late int _previewPage = widget.currentPage;

  void _confirm(int page) => Navigator.of(context).pop(page);

  void _scrubTo(double fraction) {
    final page = (fraction * Mushaf.pageCount).round().clamp(
      Mushaf.firstPage,
      Mushaf.lastPage,
    );
    if (page == _previewPage) return;
    setState(() => _previewPage = page);
  }

  Future<void> _openPreciseDialog() async {
    final page = await GoToPageDialog.show(context, currentPage: _previewPage);
    if (page != null && mounted) _confirm(page);
  }

  @override
  Widget build(BuildContext context) {
    final repository = context.read<QuranMetadataRepository>();
    final colors = ReaderChromeColors.of(context);
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    final surah = repository.getSurahForPage(_previewPage);
    final ayah = repository.getPage(_previewPage).startAyahNumber;
    final maqra = repository.maqraForPage(_previewPage);

    return SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.xl,
          right: AppSpacing.xl,
          bottom: bottomInset + AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Header(
              surahLabel: surah.transliteration,
              ayah: ayah,
              maqra: maqra,
            ),
            const SizedBox(height: AppSpacing.xl),
            _PageStrip(
              centre: _previewPage,
              neighbours: _neighbours,
              colors: colors,
              onSelect: _confirm,
            ),
            const SizedBox(height: AppSpacing.lg),
            _ProgressScrubber(
              key: const ValueKey('page-picker-scrubber'),
              page: _previewPage,
              colors: colors,
              onScrub: _scrubTo,
            ),
            const SizedBox(height: AppSpacing.lg),
            TextButton.icon(
              onPressed: _openPreciseDialog,
              icon: const Icon(FlutterRemix.search_line, size: 18),
              label: const Text('Go to a page, Surah or verse'),
              style: TextButton.styleFrom(
                foregroundColor: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Surah / ayah / Hizb quarter, exactly the three facts a Mushaf's own
/// margin gives a reader looking for their place.
class _Header extends StatelessWidget {
  final String surahLabel;
  final int ayah;
  final Maqra? maqra;

  const _Header({required this.surahLabel, required this.ayah, this.maqra});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Row(
      children: [
        Expanded(
          child: Text(
            surahLabel,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            border: Border.all(color: scheme.outlineVariant),
            borderRadius: AppRadius.large,
          ),
          child: Text(
            'aya $ayah',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
        ),
        Expanded(
          child: Text(
            // maqraForPage is only null for a database with no Maqra' rows —
            // there is nothing meaningful to show a reader in that case.
            maqra == null ? '' : _hizbLabel(maqra!),
            textAlign: TextAlign.end,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  /// "Q/4 Hizb H" — a Hizb is four consecutive Maqra' (see
  /// `ReadingSegments`' own derivation), so a Maqra's place within it, 1..4,
  /// is the quarter, and its Mushaf-wide number divided into groups of four
  /// gives the Hizb itself.
  String _hizbLabel(Maqra maqra) {
    final hizb = ((maqra.number - 1) ~/ 4) + 1;
    final quarter = ((maqra.number - 1) % 4) + 1;
    return '$quarter/4 Hizb $hizb';
  }
}

/// The strip of nearby pages — [neighbours] on each side of [centre] —
/// every one a tap that jumps straight there.
class _PageStrip extends StatelessWidget {
  final int centre;
  final int neighbours;
  final ReaderChromeColors colors;
  final ValueChanged<int> onSelect;

  const _PageStrip({
    required this.centre,
    required this.neighbours,
    required this.colors,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (var offset = -neighbours; offset <= neighbours; offset++)
          if (Mushaf.containsPage(centre + offset))
            _PageNumber(
              page: centre + offset,
              isCentre: offset == 0,
              colors: colors,
              style: theme.textTheme.titleMedium!,
              onTap: () => onSelect(centre + offset),
            )
          else
            // An empty slot rather than nothing at all, so the strip keeps
            // its width and the real numbers do not creep sideways near
            // either end of the Mushaf.
            const SizedBox(width: 32),
      ],
    );
  }
}

class _PageNumber extends StatelessWidget {
  final int page;
  final bool isCentre;
  final ReaderChromeColors colors;
  final TextStyle style;
  final VoidCallback onTap;

  const _PageNumber({
    required this.page,
    required this.isCentre,
    required this.colors,
    required this.style,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Go to page $page',
      child: InkResponse(
        onTap: onTap,
        radius: AppSizes.minTapTarget / 2,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.sm,
          ),
          child: AnimatedDefaultTextStyle(
            duration: AppMotion.duration(context, AppMotion.press),
            style: isCentre
                ? style.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.active,
                  )
                : style.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            child: Text('$page'),
          ),
        ),
      ),
    );
  }
}

/// A full-Mushaf progress bar the reader can drag to scrub further than the
/// five-page strip reaches — release lands on a page, the strip and header
/// above catch up to it, and a tap on the strip's own centre is what
/// actually confirms the jump.
class _ProgressScrubber extends StatelessWidget {
  final int page;
  final ReaderChromeColors colors;
  final ValueChanged<double> onScrub;

  const _ProgressScrubber({
    super.key,
    required this.page,
    required this.colors,
    required this.onScrub,
  });

  static const double _height = 6;

  void _scrubAt(BuildContext context, Offset local, double width) {
    // Directional: in RTL the bar still fills from the trailing edge, so a
    // drag near that edge must still read as "near the end of the Mushaf".
    final fromStart = Directionality.of(context) == TextDirection.rtl
        ? width - local.dx
        : local.dx;
    onScrub((fromStart / width).clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    final progress = page / Mushaf.pageCount;

    return Semantics(
      slider: true,
      label: 'Page $page of ${Mushaf.pageCount}',
      child: LayoutBuilder(
        builder: (context, constraints) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: (details) =>
                _scrubAt(context, details.localPosition, constraints.maxWidth),
            onTapDown: (details) =>
                _scrubAt(context, details.localPosition, constraints.maxWidth),
            child: SizedBox(
              height: AppSizes.minTapTarget,
              child: Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(_height / 2),
                  child: SizedBox(
                    height: _height,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(color: colors.hairline),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FractionallySizedBox(
                            widthFactor: progress.clamp(0.0, 1.0),
                            child: ColoredBox(color: colors.active),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
