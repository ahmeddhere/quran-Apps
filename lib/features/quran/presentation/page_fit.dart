import 'dart:math' as math;
import 'dart:ui' show Rect, Size;

/// Where a page of [pageWidth] × [pageHeight] pixels is drawn inside [box]:
/// as large as fits **at the page's own proportions**, centred.
///
/// The one rule every layer drawn over a Mushaf page shares — the page image
/// itself, the ayah washes, the Subac curtain — so they stay in one
/// coordinate space and the page is never stretched to the box. In normal use
/// the box already has the page's exact shape (`MushafPageStore.aspectRatioOf`
/// reads it from the set's own layouts) and this returns the whole box; it is
/// what keeps the page true if a box and an image ever disagree.
Rect fitPageRect(Size box, double pageWidth, double pageHeight) {
  if (box.isEmpty || pageWidth <= 0 || pageHeight <= 0) return Rect.zero;
  final scale = math.min(box.width / pageWidth, box.height / pageHeight);
  final width = pageWidth * scale;
  final height = pageHeight * scale;
  return Rect.fromLTWH(
    (box.width - width) / 2,
    (box.height - height) / 2,
    width,
    height,
  );
}
