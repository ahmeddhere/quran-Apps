import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../quran/presentation/page_fit.dart';

/// The page-coloured cover drawn over every ayah in a Subac range whose turn
/// has not yet come — one opaque strip per line, covering the ayah's words
/// and its number roundel alike so none of it can be read ahead of turn.
///
/// Sits inside `AyahHighlightLayer`'s stack, in the same rendered pixel space
/// its highlight painters use, so a strip tracks a pinch or drag with the
/// text it hides. When an ayah's turn begins it drops out of [hiddenAyahs]
/// and its strips fade away — a smooth reveal, no flicker — over
/// [AppMotion.standard] (instant under reduced motion).
class SubacCurtain extends StatefulWidget {
  /// The size the page is actually rendered at right now.
  final Size renderedSize;

  /// The page's own layout pixel size — the space [hiddenAyahs]' rects are
  /// measured in.
  final double pageWidth;
  final double pageHeight;

  final Color color;

  /// Hidden ayahs on this page, each mapped to the line rects (in page-layout
  /// pixels) covering the whole ayah — words and number roundel. Keyed by a
  /// stable `(surah, ayah)` record so an ayah keeps its identity — and so
  /// animates its fade-out — as it leaves the map. An ayah the reader is
  /// reciting with AI listening is covered word by word instead, one
  /// `(surah, ayah, wordPosition)` key per word, so each word's cover fades
  /// on its own as the word is said right.
  final Map<Object, List<Rect>> hiddenAyahs;

  const SubacCurtain({
    super.key,
    required this.renderedSize,
    required this.pageWidth,
    required this.pageHeight,
    required this.color,
    required this.hiddenAyahs,
  });

  @override
  State<SubacCurtain> createState() => _SubacCurtainState();
}

class _SubacCurtainState extends State<SubacCurtain> {
  /// Ayahs that were hidden last build and are not now — kept a moment longer
  /// so their strips animate from opaque to clear rather than vanishing.
  final Map<Object, List<Rect>> _fadingOut = {};

  @override
  void didUpdateWidget(SubacCurtain oldWidget) {
    super.didUpdateWidget(oldWidget);
    for (final entry in oldWidget.hiddenAyahs.entries) {
      if (!widget.hiddenAyahs.containsKey(entry.key)) {
        _fadingOut[entry.key] = entry.value;
      }
    }
    // An ayah that somehow went back to hidden (a session restarted over the
    // same page) is covered again outright rather than left mid-fade.
    for (final key in widget.hiddenAyahs.keys) {
      _fadingOut.remove(key);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.pageWidth <= 0 || widget.pageHeight <= 0) {
      return const SizedBox.shrink();
    }
    // The same rect the page image is drawn into (see [fitPageRect]), so a
    // strip covers exactly the words it hides.
    final page = fitPageRect(
      widget.renderedSize,
      widget.pageWidth,
      widget.pageHeight,
    );
    final scale = page.width / widget.pageWidth;

    final tiles = <Widget>[];
    void addTiles(Object key, List<Rect> rects, {required bool covered}) {
      for (var i = 0; i < rects.length; i++) {
        final rect = rects[i];
        tiles.add(
          Positioned(
            key: ValueKey((key, i)),
            left: page.left + rect.left * scale,
            top: page.top + rect.top * scale,
            width: rect.width * scale,
            height: rect.height * scale,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: covered ? 1 : 0,
                duration: AppMotion.duration(context, AppMotion.standard),
                curve: AppMotion.exit,
                onEnd: covered
                    ? null
                    : () {
                        if (mounted) {
                          setState(() => _fadingOut.remove(key));
                        }
                      },
                child: ColoredBox(color: widget.color),
              ),
            ),
          ),
        );
      }
    }

    for (final entry in widget.hiddenAyahs.entries) {
      addTiles(entry.key, entry.value, covered: true);
    }
    for (final entry in _fadingOut.entries) {
      addTiles(entry.key, entry.value, covered: false);
    }

    return Stack(fit: StackFit.expand, children: tiles);
  }
}
