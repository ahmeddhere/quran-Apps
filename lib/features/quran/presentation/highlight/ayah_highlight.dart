import 'package:flutter/foundation.dart';

/// The kinds of coloured wash the app lays under Mushaf text. Declaration order
/// is the stacking order, bottom first: a tag is the quietest backdrop, a
/// touch selection sits over it, and the live playing mark sits over that — so
/// when two land on the same ayah the more meaningful one still reads.
///
/// Each style resolves to a colour (from `MushafColors`) and a shape —
/// per-word rounded boxes for a mark that means "this verse, right now"
/// ([selection], [playing], [subacUser]), or one continuous strip per line for
/// a quiet whole-verse filing mark ([tag]) — inside `MushafHighlightLayer`.
enum AyahHighlightStyle { tag, selection, playing, subacUser }

/// One ayah to wash, and how. The single unit every surface that shows Mushaf
/// text passes to `MushafHighlightLayer` — the reader's paginated and
/// continuous views today, anything else that renders a page later.
@immutable
class AyahHighlight {
  final int surah;
  final int ayah;
  final AyahHighlightStyle style;

  const AyahHighlight(this.surah, this.ayah, this.style);

  @override
  bool operator ==(Object other) =>
      other is AyahHighlight &&
      other.surah == surah &&
      other.ayah == ayah &&
      other.style == style;

  @override
  int get hashCode => Object.hash(surah, ayah, style);

  @override
  String toString() => 'AyahHighlight($surah:$ayah, ${style.name})';
}
