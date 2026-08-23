import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mushaf_render/mushaf_render.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/mushaf_colors.dart';
import '../../../audio/data/playback_controller.dart';
import '../../../audio/presentation/reciter_picker_sheet.dart';
import '../../../audio/presentation/reciter_provider.dart';
import '../../data/mushaf_page_store.dart';

/// One ayah selected by touching and holding it: the surah/ayah pair
/// [AyahHighlightLayerState] resolves a press into, kept as a plain value so
/// selecting it a second time — the same word pressed again — is a
/// cheap equality check rather than a re-query.
@immutable
class SelectedAyah {
  final int surahId;
  final int ayahNumber;

  const SelectedAyah({required this.surahId, required this.ayahNumber});

  @override
  bool operator ==(Object other) =>
      other is SelectedAyah &&
      other.surahId == surahId &&
      other.ayahNumber == ayahNumber;

  @override
  int get hashCode => Object.hash(surahId, ayahNumber);
}

/// Highlights one ayah on a Mushaf page, selected by touching and holding it.
///
/// Sits directly around [child] — the page's own [QuranPageImage] — inside
/// [MushafPageSurface], which reports where a long press landed as a 0..1
/// fraction of the page through [handleLongPressAt]. That split is
/// deliberate: the surface owns the gesture (and everything it already has
/// to arbitrate that gesture against — panning, pinching, turning the leaf),
/// while this widget owns the one thing it does not need to know anything
/// about, the word coordinates that turn a point into an ayah.
///
/// Those coordinates come from the very layout the page was rasterized from —
/// `mushaf_render` reports a pixel box per word as a by-product of placing the
/// glyphs — so a highlight is measured against this page at this render width
/// rather than against a separately-measured copy of it, and cannot drift out
/// of step with what is actually on screen.
///
/// Selection is local, reachable state — not lifted into the reader screen —
/// so turning the page discards it along with this widget itself, and a
/// fresh page never has to be told to clear a selection that was never its
/// own.
class AyahHighlightLayer extends StatefulWidget {
  final int pageNumber;
  final Widget child;

  const AyahHighlightLayer({
    super.key,
    required this.pageNumber,
    required this.child,
  });

  @override
  State<AyahHighlightLayer> createState() => AyahHighlightLayerState();
}

class AyahHighlightLayerState extends State<AyahHighlightLayer> {
  /// Grown around every word's tight glyph box before hit-testing, as a
  /// fraction of the page's own width. Arabic diacritics routinely sit
  /// outside the glyph they mark, and a fingertip is wider than the word it is
  /// aimed at either way, so a press just outside the ink should still land.
  ///
  /// Stated as a fraction rather than in pixels because the page is rendered
  /// at whatever width this device asks for: a fixed pixel pad would be a
  /// generous target on a small render and a stingy one on a large.
  static const double _hitPaddingFraction = 0.0137;

  /// This page's geometry, resolved the first time a press has to be answered
  /// rather than when the page is built.
  ///
  /// Laying a page out costs a few milliseconds, and every page the reader
  /// swipes past would otherwise pay it on the swipe itself. By the time a
  /// long press arrives the page has been drawn, which means its layout is
  /// already in [MushafPageStore]'s cache and this is a map lookup.
  PageLayout? _layout;

  SelectedAyah? _selected;

  /// Captured once so [dispose] can dismiss a still-showing snackbar without
  /// reaching for an already-deactivated [context].
  ScaffoldMessengerState? _messenger;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.of(context);
  }

  @override
  void dispose() {
    _messenger?.hideCurrentSnackBar();
    super.dispose();
  }

  /// Resolves [pageFraction] — 0..1 across the page in each direction, the
  /// unit both [MushafPageSurface.onLongPressAt] and `onTapAt` report in —
  /// into the ayah it landed on, or null when it landed on blank page.
  SelectedAyah? _resolve(Offset pageFraction) {
    final layout = _layout ??= context.read<MushafPageStore>().layoutOf(
      widget.pageNumber,
    );
    if (layout == null) return null;

    final hit = _wordAt(layout, pageFraction);
    return hit == null
        ? null
        : SelectedAyah(surahId: hit.suraNumber, ayahNumber: hit.ayahNumber);
  }

  /// Resolves a long press into the ayah it landed on, or clears the current
  /// selection when it landed on blank page. Highlight-only — unchanged from
  /// before tap-to-play existed.
  void handleLongPressAt(Offset pageFraction) {
    final next = _resolve(pageFraction);
    if (next == _selected) return;
    HapticFeedback.selectionClick();
    setState(() => _selected = next);
  }

  /// A genuine tap, as opposed to a long press: updates the highlight the
  /// same way, then offers a way to play the tapped ayah.
  void handleTapAt(Offset pageFraction) {
    final next = _resolve(pageFraction);
    if (next != _selected) {
      HapticFeedback.selectionClick();
      setState(() => _selected = next);
    }
    if (next == null) {
      _messenger?.hideCurrentSnackBar();
    } else {
      _showPlayPrompt(next);
    }
  }

  void _showPlayPrompt(SelectedAyah ayah) {
    final reciterKey = context.read<ReciterProvider>().selectedReciterKey;
    final messenger = _messenger;
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();

    if (reciterKey == null) {
      messenger.showSnackBar(
        SnackBar(
          content: const Text('Choose a reciter to play this ayah'),
          action: SnackBarAction(
            label: 'Choose',
            onPressed: () => showReciterPicker(context),
          ),
        ),
      );
      return;
    }

    messenger.showSnackBar(
      SnackBar(
        content: Text('Surah ${ayah.surahId}, Ayah ${ayah.ayahNumber}'),
        action: SnackBarAction(
          label: 'Play',
          onPressed: () => _play(reciterKey, ayah),
        ),
      ),
    );
  }

  Future<void> _play(String reciterKey, SelectedAyah ayah) async {
    final playback = context.read<PlaybackController>();
    await playback.playAyah(reciterKey, ayah.surahId, ayah.ayahNumber);
    if (!mounted) return;
    if (playback.stalledOnMissingAudio) {
      _messenger?.showSnackBar(
        const SnackBar(content: Text("This ayah hasn't downloaded yet.")),
      );
    }
  }

  WordBbox? _wordAt(PageLayout layout, Offset pageFraction) {
    final x = pageFraction.dx * layout.width;
    final y = pageFraction.dy * layout.height;
    final padding = layout.width * _hitPaddingFraction;
    for (final box in layout.wordBboxes) {
      if (x >= box.minX - padding &&
          x <= box.maxX + padding &&
          y >= box.minY - padding &&
          y <= box.maxY + padding) {
        return box;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final layout = _layout;
    final selected = _selected;
    final highlighted = layout == null || selected == null
        ? const <WordBbox>[]
        : [
            for (final box in layout.wordBboxes)
              if (box.suraNumber == selected.surahId &&
                  box.ayahNumber == selected.ayahNumber)
                box,
          ];

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (highlighted.isNotEmpty)
          IgnorePointer(
            child: CustomPaint(
              painter: _HighlightPainter(
                bounds: highlighted,
                pageWidth: layout!.width,
                pageHeight: layout.height,
                color: MushafColors.of(context).ayahHighlight,
              ),
            ),
          ),
      ],
    );
  }
}

/// Paints one rounded box per word of the selected ayah, rather than one box
/// merged across all of them: an ayah that wraps a line is not a rectangle —
/// see [AyahHighlightLayer]'s own doc — and words from another ayah routinely
/// share those same lines.
class _HighlightPainter extends CustomPainter {
  final List<WordBbox> bounds;

  /// The page's own pixel size, which [bounds] are measured in.
  final double pageWidth;
  final double pageHeight;

  final Color color;

  const _HighlightPainter({
    required this.bounds,
    required this.pageWidth,
    required this.pageHeight,
    required this.color,
  });

  /// Softens each word's tight glyph box into a mark that reads as ink laid
  /// under the line rather than a rectangle drawn around it.
  static const double _padding = 6;
  static const double _cornerRadius = 6;

  @override
  void paint(Canvas canvas, Size size) {
    if (pageWidth <= 0 || pageHeight <= 0) return;
    final paint = Paint()..color = color;
    final scaleX = size.width / pageWidth;
    final scaleY = size.height / pageHeight;

    for (final box in bounds) {
      final rect = Rect.fromLTRB(
        box.minX * scaleX - _padding,
        box.minY * scaleY - _padding,
        box.maxX * scaleX + _padding,
        box.maxY * scaleY + _padding,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(_cornerRadius)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HighlightPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.bounds != bounds ||
      oldDelegate.pageWidth != pageWidth ||
      oldDelegate.pageHeight != pageHeight;
}
