import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/mushaf_colors.dart';
import '../../../../l10n/l10n.dart';
import '../../../quran/domain/page_layout.dart';
import '../../../quran/presentation/page_fit.dart';
import '../../domain/word_note.dart';

/// Marks the words a reader has pinned a note to on a Mushaf page, and shows a
/// note in a small popup above its word when that word is tapped.
///
/// Sits inside `AyahHighlightLayer`'s [Stack], in the very same pixel space
/// its highlight washes are placed in: coordinates come from the page's own
/// layout ([PageLayout.wordBboxes]) scaled to the size the page is currently
/// rendered at. Nothing here ever changes where a glyph of the Quran sits, and
/// a note's text is never drawn on the page itself — only a soft wash over the
/// one word it belongs to. The text lives in an [Overlay] popup, so it can
/// neither push the script about nor be clipped by the page.
///
/// The popup goes away on its own after [autoDismissAfter], or at once when
/// the reader touches anywhere outside it. Dismissing it leaves the note and
/// its wash alone; tapping the word again brings it back. Tapping the popup
/// hands the word to [onEditNote].
class WordNotesLayer extends StatefulWidget {
  /// How long a note's popup stays up when left alone.
  static const autoDismissAfter = Duration(seconds: 10);

  /// Exposed so widget tests can find the popup without depending on its text.
  static const popupKey = Key('word-note-popup');

  final List<WordNote> notes;

  /// The page's own layout — where every word's pixel box comes from.
  final PageLayout layout;

  /// The size the page (and this overlay) is currently laid out at.
  final Size renderedSize;

  /// Called with a noted word when the reader taps its popup, to edit or
  /// delete the note.
  final ValueChanged<WordBbox>? onEditNote;

  /// Called with the word whose popup just opened, and with null when it
  /// closes — lets the page show that one word on its own while its note is up.
  final ValueChanged<WordBbox?>? onOpenWordChanged;

  const WordNotesLayer({
    super.key,
    required this.notes,
    required this.layout,
    required this.renderedSize,
    this.onEditNote,
    this.onOpenWordChanged,
  });

  @override
  State<WordNotesLayer> createState() => _WordNotesLayerState();
}

class _WordNotesLayerState extends State<WordNotesLayer> {
  /// Extra room round a noted word's tap target, beyond its wash — a
  /// fingertip is wider than a short word.
  static const double _hitPadding = 4;

  /// Space between the popup and the word it belongs to.
  static const double _popupGap = 6;

  final _portal = OverlayPortalController();
  final _link = LayerLink();

  /// Shared by the popup and every noted word, so a touch on either does not
  /// count as touching "outside" — tapping a word while another's popup is
  /// up moves the popup instead of closing it.
  final _tapGroup = Object();

  Timer? _dismissTimer;

  /// The note whose popup is up, and its word's box on this page.
  ({WordNote note, WordBbox box})? _open;

  /// Where the screen sat relative to this layer when the popup opened, in
  /// this layer's own coordinates — what keeps the popup on screen near an
  /// edge. See [_PopupLayout].
  Rect _screen = Rect.zero;
  EdgeInsets _safeArea = EdgeInsets.zero;

  @override
  void didUpdateWidget(WordNotesLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The open note was edited or deleted: follow the edit, or close with it.
    final open = _open;
    if (open == null) return;
    final current = _noteFor(open.box);
    if (current == null) {
      _dismissTimer?.cancel();
      _dismissTimer = null;
      _open = null;
      // An overlay cannot be hidden mid-build; this frame already draws the
      // popup empty, so the portal is put away straight after it.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_open == null && _portal.isShowing) _portal.hide();
        if (_open == null && mounted) widget.onOpenWordChanged?.call(null);
      });
    } else if (current.text != open.note.text) {
      _open = (note: current, box: open.box);
    }
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    super.dispose();
  }

  void _show(WordNote note, WordBbox box) {
    final self = context.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.maybeOf(context)?.context.findRenderObject() as RenderBox?;
    if (self == null || overlay == null || !self.hasSize) return;

    final origin = overlay.globalToLocal(self.localToGlobal(Offset.zero));
    _screen = (-origin) & overlay.size;
    _safeArea = MediaQuery.paddingOf(context);

    _dismissTimer?.cancel();
    _dismissTimer = Timer(WordNotesLayer.autoDismissAfter, _dismiss);
    setState(() => _open = (note: note, box: box));
    _portal.show();
    widget.onOpenWordChanged?.call(box);
  }

  void _dismiss() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    if (!mounted || _open == null) return;
    _portal.hide();
    setState(() => _open = null);
    widget.onOpenWordChanged?.call(null);
  }

  void _edit() {
    final open = _open;
    _dismiss();
    if (open != null) widget.onEditNote?.call(open.box);
  }

  WordNote? _noteFor(WordBbox box) {
    for (final note in widget.notes) {
      if (note.surahNumber == box.suraNumber &&
          note.ayahNumber == box.ayahNumber &&
          note.wordIndex == box.wordPosition) {
        return note;
      }
    }
    return null;
  }

  WordBbox? _boxFor(WordNote note) {
    for (final box in widget.layout.wordBboxes) {
      if (box.suraNumber == note.surahNumber &&
          box.ayahNumber == note.ayahNumber &&
          box.wordPosition == note.wordIndex) {
        return box;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final layout = widget.layout;
    final renderedSize = widget.renderedSize;
    if (widget.notes.isEmpty ||
        layout.width <= 0 ||
        layout.height <= 0 ||
        !renderedSize.isFinite ||
        renderedSize.shortestSide <= 0) {
      return const SizedBox.shrink();
    }

    // The same rect the page image is drawn into (see [fitPageRect]): one
    // uniform scale, never stretched, so a wash sits exactly over its word.
    final page = fitPageRect(renderedSize, layout.width, layout.height);
    final scale = page.width / layout.width;
    Rect rectOf(WordBbox box) => Rect.fromLTRB(
      page.left + box.minX * scale,
      page.top + box.minY * scale,
      page.left + box.maxX * scale,
      page.top + box.maxY * scale,
    );

    final wash = MushafColors.of(context).noteHighlight;
    final l10n = context.l10n;

    final words = <Widget>[];
    for (final note in widget.notes) {
      final box = _boxFor(note);
      if (box == null) continue;
      final word = rectOf(box);
      // A little bleed round the tight glyph box, so the wash also takes in
      // the word's marks without reaching its neighbours.
      final bleed = word.height * 0.08;
      words.add(
        Positioned.fromRect(
          rect: word.inflate(bleed + _hitPadding),
          child: _NotedWordTarget(
            child: TapRegion(
              groupId: _tapGroup,
              child: Semantics(
                button: true,
                label: '${l10n.commonNote}: ${note.text}',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _show(note, box),
                  // A swipe begun on a noted word is held here rather than
                  // turning the page under a reader reaching for the note.
                  onHorizontalDragStart: (_) {},
                  child: Padding(
                    padding: const EdgeInsets.all(_hitPadding),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: wash,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (words.isEmpty) return const SizedBox.shrink();

    final open = _open;
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) => open == null
            ? const SizedBox.shrink()
            : _popup(context, open.note, rectOf(open.box)),
        child: Stack(clipBehavior: Clip.none, children: words),
      ),
    );
  }

  /// The open note, laid out above [word] (in this layer's coordinates) and
  /// carried along with the page by a [CompositedTransformFollower] should
  /// the page move while it is up.
  Widget _popup(BuildContext context, WordNote note, Rect word) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return CompositedTransformFollower(
      link: _link,
      showWhenUnlinked: false,
      child: CustomSingleChildLayout(
        delegate: _PopupLayout(
          word: word,
          screen: _screen,
          safeArea: _safeArea,
          gap: _popupGap,
        ),
        child: TapRegion(
          groupId: _tapGroup,
          onTapOutside: (_) => _dismiss(),
          child: TweenAnimationBuilder<double>(
            key: ValueKey(note),
            tween: Tween(begin: 0, end: 1),
            duration: AppMotion.duration(context, AppMotion.fast),
            curve: AppMotion.enter,
            builder: (context, t, child) => Opacity(
              opacity: t,
              child: Transform.scale(scale: 0.95 + 0.05 * t, child: child),
            ),
            child: Material(
              key: WordNotesLayer.popupKey,
              color: theme.dialogTheme.backgroundColor ?? scheme.surface,
              elevation: 4,
              shadowColor: Colors.black38,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: InkWell(
                onTap: widget.onEditNote == null ? null : _edit,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          note.text,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      if (widget.onEditNote != null) ...[
                        const SizedBox(width: AppSpacing.sm),
                        Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: scheme.onSurfaceVariant,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Where the noted words are on screen right now. The reader's edge page-turn
/// strips lie over the page and would otherwise take a tap meant for a noted
/// word near the edge; they ask [contains] and let such a touch through, so
/// the word's note opens instead of the page turning.
abstract final class NotedWordTargets {
  static final Set<RenderBox> _boxes = {};

  /// Whether [globalPosition] falls on a noted word's tap target.
  static bool contains(Offset globalPosition) {
    for (final box in _boxes) {
      if (!box.attached || !box.hasSize) continue;
      if ((Offset.zero & box.size).contains(
        box.globalToLocal(globalPosition),
      )) {
        return true;
      }
    }
    return false;
  }
}

/// Lets a touch on a noted word (see [NotedWordTargets]) pass through
/// [child] — a page-turn strip lying over the page — to the word beneath, so
/// its note opens instead of the page turning. Every other touch [child] takes
/// as before.
class YieldToNotedWords extends SingleChildRenderObjectWidget {
  const YieldToNotedWords({super.key, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderYieldToNotedWords();
}

class _RenderYieldToNotedWords extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (NotedWordTargets.contains(localToGlobal(position))) return false;
    return super.hitTest(result, position: position);
  }
}

/// Registers its noted word's tap target with [NotedWordTargets] for as long
/// as it is on screen.
class _NotedWordTarget extends SingleChildRenderObjectWidget {
  const _NotedWordTarget({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderNotedWordTarget();
}

class _RenderNotedWordTarget extends RenderProxyBox {
  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    NotedWordTargets._boxes.add(this);
  }

  @override
  void detach() {
    NotedWordTargets._boxes.remove(this);
    super.detach();
  }
}

/// Places a note's popup centred directly above its word, or below it when
/// there is no room above, and slides it sideways to stay clear of the
/// screen's edges.
///
/// Laid out in the noted page's own coordinates (the follower's origin is the
/// page layer's top-left), with [screen] — the visible screen in those same
/// coordinates, captured when the popup opened — as the bounds to stay within.
class _PopupLayout extends SingleChildLayoutDelegate {
  /// Keeps the popup this far from any screen edge.
  static const double _margin = AppSpacing.sm;

  /// The widest a popup gets, however long its note.
  static const double _maxWidth = 260;

  final Rect word;
  final Rect screen;
  final EdgeInsets safeArea;
  final double gap;

  const _PopupLayout({
    required this.word,
    required this.screen,
    required this.safeArea,
    required this.gap,
  });

  Rect get _bounds => Rect.fromLTRB(
    screen.left + safeArea.left + _margin,
    screen.top + safeArea.top + _margin,
    screen.right - safeArea.right - _margin,
    screen.bottom - safeArea.bottom - _margin,
  );

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        maxWidth: math.max(0.0, math.min(_maxWidth, _bounds.width)),
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final bounds = _bounds;
    final x = (word.center.dx - childSize.width / 2)
        .clamp(
          bounds.left,
          math.max(bounds.left, bounds.right - childSize.width),
        )
        .toDouble();

    final above = word.top - gap - childSize.height;
    final below = word.bottom + gap;
    final double y;
    if (above >= bounds.top) {
      y = above;
    } else if (below + childSize.height <= bounds.bottom) {
      y = below;
    } else {
      y = bounds.top;
    }
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_PopupLayout old) =>
      old.word != word ||
      old.screen != screen ||
      old.safeArea != safeArea ||
      old.gap != gap;
}
