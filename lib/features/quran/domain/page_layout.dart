/// The geometry of one Mushaf page as the `quran-image` server laid it out:
/// the pixel box of every word, in the coordinate space of the page image
/// rendered at [width] × [height].
///
/// Pure Dart on purpose — no Flutter import — so the domain and data layers can
/// carry it without dragging the framework in. Fetched as JSON from
/// `GET /v1/pages/{page}/layout?w=<width>` alongside the page image itself; the
/// two always belong together and are cached together (see
/// `QuranImageClient` / `PageAssetCache`).
///
/// This replaces the type of the same name that the old on-device
/// `mushaf_render` package produced. The field names are kept identical so the
/// highlight, notes, Subac and tap-selection layers that consume word boxes did
/// not have to change — only their import.
library;

/// The pixel bounding box of a single word on a page, plus which verse and
/// which Mushaf line it belongs to.
///
/// Coordinates are in the rendered image's own pixel space at
/// [PageLayout.width]; a widget drawing over the page scales them by
/// `renderedSize / PageLayout.size`. The server normalises degenerate boxes so
/// [minX] ≤ [maxX] and [minY] ≤ [maxY] always hold.
class WordBbox {
  /// 1..15, the Mushaf line this word sits on.
  final int lineNumber;

  final int suraNumber;
  final int ayahNumber;

  /// Position of the word within its ayah: **0 is the ayah's number roundel**,
  /// 1 onward are its words in recitation order. The 1-based part lines up with
  /// `QuranMetadataRepository.getAyahWords`, so word notes and the selection
  /// toolbar address a word by the same index the page geometry uses — see
  /// `WordNote.wordIndex`, which is pinned to this same numbering.
  ///
  /// A Surah-opening page also carries a few extra boxes at position 0 for the
  /// decorative header and Basmalah line, which belong to no word.
  final int wordPosition;

  final int minX;
  final int maxX;
  final int minY;
  final int maxY;

  const WordBbox({
    required this.lineNumber,
    required this.suraNumber,
    required this.ayahNumber,
    required this.wordPosition,
    required this.minX,
    required this.maxX,
    required this.minY,
    required this.maxY,
  });

  factory WordBbox.fromJson(Map<String, dynamic> json) => WordBbox(
    lineNumber: (json['line'] as num).toInt(),
    suraNumber: (json['sura'] as num).toInt(),
    ayahNumber: (json['ayah'] as num).toInt(),
    wordPosition: (json['word'] as num).toInt(),
    minX: (json['min_x'] as num).toInt(),
    maxX: (json['max_x'] as num).toInt(),
    minY: (json['min_y'] as num).toInt(),
    maxY: (json['max_y'] as num).toInt(),
  );

  bool contains(double x, double y) =>
      x >= minX && x <= maxX && y >= minY && y <= maxY;
}

/// One page's word boxes together with the pixel size they were measured at.
class PageLayout {
  final int pageNumber;

  /// The pixel size of the page image these boxes are measured against —
  /// `height == (width * φ).floor()` for every page (the server never grows a
  /// page for Surah headers the way `mushaf_render` did).
  final double width;
  final double height;

  final List<WordBbox> wordBboxes;

  /// Where the drawn script actually starts and ends on this page, in the same
  /// pixel space as [wordBboxes], and how far apart its lines are.
  ///
  /// These come from the server rather than being derived here because
  /// [wordBboxes] genuinely cannot answer for them:
  ///
  ///  * a Surah-opening page draws its ornament and Basmalah with **no word
  ///    boxes at all** — page 50's boxes start on line 3, some 270px below its
  ///    real first ink — so the first box is not the first line; and
  ///  * a short page (the Fatiha spread) has its block centred rather than run
  ///    to the margins, so neither end can be inferred from the page box.
  ///
  /// Null when the server that produced this layout predates the fields, or
  /// when it was read from a cache entry written by one; a caller must then
  /// fall back to placing itself against the page box. See
  /// `QuranPageMetadata`, which uses these to sit the running header and the
  /// folio a fixed number of lines off the script.
  final double? inkTop;
  final double? inkBottom;
  final double? lineHeight;

  const PageLayout({
    required this.pageNumber,
    required this.width,
    required this.height,
    required this.wordBboxes,
    this.inkTop,
    this.inkBottom,
    this.lineHeight,
  });

  double get aspectRatio => width / height;

  /// [inkTop], [inkBottom] and [lineHeight] as fractions of the page's own
  /// height, which is the form a widget needs: it knows the rect it drew the
  /// page into, not the pixel size the page was rendered at.
  ///
  /// Null unless all three arrived and are usable — a caller gets either the
  /// whole geometry or none of it, never a half-placed label.
  PageInkExtent? get inkExtent {
    final top = inkTop;
    final bottom = inkBottom;
    final line = lineHeight;
    if (top == null || bottom == null || line == null) return null;
    if (height <= 0 || line <= 0 || bottom <= top) return null;
    return PageInkExtent(
      topFraction: top / height,
      bottomFraction: bottom / height,
      lineHeightFraction: line / height,
    );
  }

  factory PageLayout.fromJson(Map<String, dynamic> json) => PageLayout(
    pageNumber: (json['page'] as num).toInt(),
    width: (json['width'] as num).toDouble(),
    height: (json['height'] as num).toDouble(),
    inkTop: (json['ink_top'] as num?)?.toDouble(),
    inkBottom: (json['ink_bottom'] as num?)?.toDouble(),
    lineHeight: (json['line_height'] as num?)?.toDouble(),
    wordBboxes: [
      for (final w in (json['words'] as List<dynamic>))
        WordBbox.fromJson(w as Map<String, dynamic>),
    ],
  );
}

/// One page's script, as fractions of the height of the rect it is drawn into.
///
/// Stated as fractions for the same reason [MushafPagePosition] states the
/// reader's place that way: the numbers then mean the same thing whatever size
/// the page happens to be laid out at, so a caller can multiply by the rect it
/// actually drew and be done.
class PageInkExtent {
  /// Top of the first drawn line, 0 → 1 down the page.
  final double topFraction;

  /// Bottom of the last drawn line.
  final double bottomFraction;

  /// Line-to-line distance — the leading the page was actually drawn at, which
  /// on a page cut to a tall window is wider than on a phi one.
  final double lineHeightFraction;

  const PageInkExtent({
    required this.topFraction,
    required this.bottomFraction,
    required this.lineHeightFraction,
  });
}
