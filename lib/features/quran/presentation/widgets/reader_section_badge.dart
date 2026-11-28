import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/reader_chrome_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/quran_section.dart';
import 'reader_glass_capsule.dart';

/// A small floating pill naming where the reader is in the Mushaf — the
/// app's own mark, then the Hizb quarter the page's Maqra' opens ("Hizb 3",
/// "¼ Hizb 3", "½ Hizb 3", "¾ Hizb 3") and, muted after it, the Juz'.
///
/// Hidden at rest, chrome or no chrome: it only surfaces when the reader
/// turns to a page a Maqra' opens on — the page whose margin carries the ۞
/// mark — for [_flashFor], and then fades away again, if [announceChanges]
/// allows. Turning to that page from either direction announces it; no other
/// page ever does.
///
/// Never a touch target: it ignores pointers throughout, so a swipe or an
/// edge tap that starts on it reaches the page underneath exactly as if it
/// were not there.
class ReaderSectionBadge extends StatefulWidget {
  final QuranSection section;

  /// The page the reader is on; a change of it is what may announce.
  final int pageNumber;

  /// Whether a Maqra' opens on [pageNumber].
  final bool opensMaqra;

  final bool announceChanges;

  const ReaderSectionBadge({
    super.key,
    required this.section,
    required this.pageNumber,
    required this.opensMaqra,
    this.announceChanges = true,
  });

  /// The pill's own height.
  static const double height = 44;

  static const Duration _flashFor = Duration(milliseconds: 1500);

  static const List<String> _quarterMarks = ['¼', '½', '¾'];

  /// The section's label, as the badge prints it: "Juz' 3" where the Maqra'
  /// opens a Juz', "Hizb 5" where it opens a Hizb, else the quarter of the
  /// Hizb it reaches ("¼ Hizb 5", "½ Hizb 5", "¾ Hizb 5").
  static String labelFor(AppLocalizations l10n, QuranSection section) {
    final hizb = section.hizbNumber;
    if (hizb == null) return l10n.commonJuzNumber(section.juzNumber);
    final quarter = section.hizbQuarter ?? 0;
    // Two Hizbs to a Juz': the first Hizb of Juz' n is 2n - 1.
    if (quarter == 0 && hizb == 2 * section.juzNumber - 1) {
      return l10n.commonJuzNumber(section.juzNumber);
    }
    if (quarter <= 0 || quarter > _quarterMarks.length) {
      return l10n.readerSectionHizb(hizb);
    }
    return l10n.readerSectionHizbQuarter(_quarterMarks[quarter - 1], hizb);
  }

  @override
  State<ReaderSectionBadge> createState() => _ReaderSectionBadgeState();
}

class _ReaderSectionBadgeState extends State<ReaderSectionBadge> {
  Timer? _flashTimer;
  bool _flashing = false;

  @override
  void didUpdateWidget(covariant ReaderSectionBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageNumber != widget.pageNumber &&
        widget.opensMaqra &&
        widget.announceChanges) {
      _flashTimer?.cancel();
      _flashing = true;
      _flashTimer = Timer(ReaderSectionBadge._flashFor, () {
        if (mounted) setState(() => _flashing = false);
      });
    }
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colors = ReaderChromeColors.of(context);
    final shown = _flashing;

    final label = ReaderSectionBadge.labelFor(l10n, widget.section);
    final juz = l10n.commonJuzNumber(widget.section.juzNumber);

    final labelStyle = theme.textTheme.labelLarge?.copyWith(
      fontSize: 17,
      height: 1.1,
      fontWeight: FontWeight.w600,
      color: theme.colorScheme.onSurface,
    );

    final pill = ReaderGlassCapsule(
      colors: colors,
      height: ReaderSectionBadge.height,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 12, end: 16),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          // The interface language's own direction, not the ambient one: in
          // Arabic the mark leads from the right, in Somali/English from the
          // left, wherever in the reader the badge is mounted.
          textDirection: context.interfaceDirection,
          children: [
            // The same launcher mark the bottom nav's Quran destination
            // wears, tinted the same way.
            Image.asset(
              'assets/icon/quran-mark.png',
              width: 24,
              height: 24,
              color: theme.colorScheme.onSurface,
              colorBlendMode: BlendMode.srcIn,
              excludeFromSemantics: true,
            ),
            const SizedBox(width: 8),
            Text(label, maxLines: 1, style: labelStyle),
          ],
        ),
      ),
    );

    final duration = AppMotion.duration(context, ReaderChromeMotion.slide);
    return IgnorePointer(
      child: Semantics(
        container: true,
        liveRegion: _flashing,
        label: shown ? l10n.readerSectionSemantics(label, juz) : null,
        child: ExcludeSemantics(
          child: AnimatedOpacity(
            opacity: shown ? 1 : 0,
            duration: duration,
            curve: ReaderChromeMotion.slideCurve,
            child: AnimatedScale(
              scale: shown ? 1 : 0.92,
              duration: duration,
              curve: ReaderChromeMotion.slideCurve,
              child: pill,
            ),
          ),
        ),
      ),
    );
  }
}
