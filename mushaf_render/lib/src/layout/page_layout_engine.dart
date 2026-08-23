import '../db/models.dart';
import '../db/quran_reference_db.dart';
import 'layout_models.dart';

/// Faithful port of `lib/Quran/Image/Page.pm`'s `create`/`_get_box`/
/// `_set_box`/`_get_max_box` from the legacy Perl/GD renderer, driven by
/// precomputed `glyph_metrics`/`font_metrics` instead of GD/FreeType.
///
/// Two GD/FreeType quirks this deliberately reproduces bug-for-bug (see
/// research notes -- deviating would silently diverge from the legacy pixel
/// output with no way to verify against it in this environment):
///  - Every glyph in a line is measured/drawn using the *line's* font (the
///    font of the first-fetched glyph, `position DESC`), not its own row's
///    font_file -- see `DB.pm`'s `get_page_lines`, which never stores a
///    per-glyph font.
///
/// A second legacy quirk is deliberately NOT reproduced: the sura header-box
/// ornament is measured at `ptsize * 1.8` (it has to be, to size the
/// cartouche), and Page.pm merged that inflated box wholesale into the line's
/// running max-box -- including `char_up`/`char_down`, which are whole-font
/// ascent/descent scaled by whatever ptsize the box was measured at. That fed
/// 1.8x the line's real ascent into the line advance, and made the ornament
/// sit a full line above its own baseline so every header also had to shove
/// the rest of the page down to clear it: ~2.5 extra line slots per Surah
/// header. A header occupies exactly one of a page's fifteen line slots in
/// the Mushaf, so [layout] centres the cartouche in its own slot and advances
/// by one normal line -- see [_ornamentBaselineOffset] and [_isOpeningSpread].
///
/// One legacy quirk is deliberately NOT reproduced: Page.pm advanced the pen
/// by the previous glyph's *ink* right edge (`max_x`) rather than its
/// advance width, which drops each word's trailing sidebearing and makes
/// every line's width depend on which letters happen to end its words. That
/// is what left the text ragged instead of justified. Each QCF page font is
/// metrically designed so one page's lines all fill the same measure when
/// laid out with real `hmtx` advances (measured spread: ~7-10px out of
/// ~950px, versus ~90px using ink edges), so this advances by `advanceWidth`
/// and distributes the small remainder across the line's word gaps -- see
/// [_justifyTargetMeasure].
class PageLayoutEngine {
  final QuranReferenceDb db;

  PageLayoutEngine(this.db);

  static const double phi = 1.6180339887498949; // (sqrt(5)+1)/2

  static const _bsmlSubstituteFonts = ['P105', 'P237', 'P552', 'P554'];

  /// Pages 1 and 2 are the Mushaf's decorated opening spread -- Al-Fatihah and
  /// the opening of Al-Baqarah, set as *eight* widely-spaced lines inside a
  /// frame instead of the usual fifteen. They keep the legacy opening-spread
  /// geometry verbatim: tighter leading ([phi] rather than 2 ascents per
  /// line), the fixed [_openingSpreadTextDrop] under the header, and a header
  /// that reserves its whole ornament height above the text rather than
  /// sitting inside one line slot. Every other page is an ordinary
  /// fifteen-line page and gets ordinary line spacing.
  static bool _isOpeningSpread(int pageNumber) => pageNumber == 1 || pageNumber == 2;

  /// Fixed pixel drop applied to every non-header line of the opening spread,
  /// so its eight framed lines hang below the cartouche instead of crowding
  /// it. Legacy constant; it applies nowhere else.
  static const int _openingSpreadTextDrop = 100;

  /// A line is stretched to the page measure only if it already reaches this
  /// fraction of it. Shorter lines are the genuinely-short ones -- the last
  /// line of a sura, or a short sura sharing a page -- which a real Mushaf
  /// leaves centred rather than stretched, exactly like the last line of a
  /// justified paragraph.
  static const double _justifyThreshold = 0.85;

  PageLayout layout(int pageNumber, double width) {
    final fontfactor = pageNumber == 270 ? 22.5 : 21.0;
    final naturalHeight = width * phi;
    final ptsize = (width / fontfactor).floorToDouble();
    final marginTop = ptsize / 2;
    final openingSpread = _isOpeningSpread(pageNumber);
    var coordY = marginTop;
    var maxContentBottom = 0.0;

    final lines = db.getPageLines(pageNumber);
    final positioned = <PositionedGlyph>[];
    final wordBboxes = <WordBbox>[];
    final targetMeasure = _justifyTargetMeasure(lines, ptsize);

    for (final line in lines) {
      if (line.glyphs.isEmpty) continue;
      final lineFont = line.glyphs.first.fontFile;
      final lineCodes = [for (final g in line.glyphs) g.glyphCode];
      final lineBoxInit = _measureText(lineFont, lineCodes, ptsize, width, coordY);

      // Guard the page's very first line against clipping above the canvas
      // top (y<0) -- only relevant there, since every later line starts
      // right after the previous one's own reserved space.
      if (coordY <= marginTop && lineBoxInit.minY < 0) {
        coordY -= lineBoxInit.minY;
      }

      // A sura line is a header cartouche with the sura's name inside it. The
      // cartouche is one glyph drawn at ptsize*1.8 -- measured here, once,
      // because three separate things need it: where to draw it, where to
      // centre the title inside it, and how much room the line needs.
      _SuraHeader? sura;
      if (line.lineType == 'sura') {
        final ornamentPtsize = ptsize * 1.8;
        final ornamentCode = db.getOrnamentGlyphCode('header-box');
        final ornamentBox = _measureText(lineFont, [ornamentCode], ornamentPtsize, width, coordY);
        final baselineOffset = _ornamentBaselineOffset(ornamentBox, lineBoxInit, openingSpread);
        final ornamentTop = ornamentBox.minY + baselineOffset;

        if (openingSpread) {
          // Legacy opening-spread headroom: the cartouche is hung a full line
          // above its own baseline there, so the line unconditionally
          // reserves that whole overhang above itself.
          if (ornamentTop < 0) coordY -= ornamentTop;
        } else if (coordY + ornamentTop < 0) {
          // Elsewhere the cartouche sits inside its own line slot, so it only
          // ever needs nudging when a header opens the page and its ink would
          // fall off the top of the canvas -- exactly the guard above, which
          // measures the title text and not the taller box around it.
          coordY = -ornamentTop;
        }

        // Centre the title text's own ink box on the cartouche's ink centre,
        // so the name sits squarely inside it. Both offsets are computed from
        // coordY-independent font metrics, so their *difference* stays valid
        // however coordY itself just got adjusted above.
        final ornamentCenterOffset = baselineOffset + (ornamentBox.minY + ornamentBox.maxY) / 2;
        final titleCenterOffset = (lineBoxInit.minY + lineBoxInit.maxY) / 2;
        sura = _SuraHeader(
          glyphCode: ornamentCode,
          ptsize: ornamentPtsize,
          box: ornamentBox,
          baselineOffset: baselineOffset,
          titleCoordYOffset: ornamentCenterOffset - titleCenterOffset,
        );
      }
      final suraTitleCoordY = sura == null ? null : coordY + sura.titleCoordYOffset;

      // `runningBox` exists only to carry char_up/char_down into the line
      // advance at the bottom of this loop. Those are whole-font
      // ascent/descent scaled by the ptsize the box was measured at -- so
      // merging the cartouche's box in would feed 1.8x the line's real
      // ascent into the advance and push everything below a Surah header
      // down by an extra line and a half. The cartouche's *ink* is smaller
      // than the line band it is centred in (see [_ornamentBaselineOffset]),
      // so it needs no extra room at all; only the opening spread, whose
      // header deliberately hangs outside its line, still merges it.
      var runningBox = (openingSpread && sura != null) ? mergeMaxBox(sura.box, lineBoxInit) : lineBoxInit.copy();

      // Horizontal placement: pen positions relative to the line's origin,
      // advancing by each glyph's own advance width, plus an equal share of
      // any justification slack in every word gap.
      final glyphBoxes = [
        for (final glyph in line.glyphs) _measureText(lineFont, [glyph.glyphCode], ptsize, width, coordY),
      ];
      // Fit on painted INK extent rather than on the advance sum: matching
      // advance sums still leaves the visible edges ragged by whatever each
      // line's first and last glyph carry as sidebearings, and it is the ink
      // the eye lines up against.
      final gaps = line.glyphs.length - 1;
      final natural = _penRun(lineFont, line.glyphs, ptsize, 0);
      final naturalSpan = natural.inkHi - natural.inkLo;
      final stretch = line.lineType == 'ayah' &&
          gaps > 0 &&
          targetMeasure > 0 &&
          naturalSpan >= _justifyThreshold * targetMeasure;
      final run = stretch ? _fitToMeasure(lineFont, line.glyphs, ptsize, targetMeasure) : natural;
      final relPens = run.pens;

      // Justified lines all share one measure, so they share one left and
      // one right ink edge; a short line stays centred on its own ink. A
      // sura title instead centres on the header box's ink, so the name sits
      // squarely inside the cartouche rather than on the page axis (the box
      // is not exactly page-centred, and the title's own sidebearings would
      // otherwise pull it off-centre).
      var originX = (width - (stretch ? targetMeasure : naturalSpan)) / 2 - run.inkLo;
      if (sura != null) {
        final boxInkCenter = sura.box.coordX + (sura.box.minX + sura.box.maxX) / 2;
        originX = boxInkCenter - (run.inkLo + run.inkHi) / 2;
      }

      for (var i = 0; i < line.glyphs.length; i++) {
        final glyph = line.glyphs[i];
        final glyphBox = glyphBoxes[i];
        var useCoordY = false;
        var yOffset = 0;

        if (line.lineType != 'sura' && openingSpread) {
          useCoordY = true;
          glyphBox.coordY += _openingSpreadTextDrop;
          yOffset = _openingSpreadTextDrop;
        }

        if (glyph.position == 1 && sura != null) {
          _placeHeaderBoxOrnament(
            positioned: positioned,
            lineFont: lineFont,
            coordY: coordY,
            sura: sura,
            line: line,
          );
        }

        final pageCoordX = originX + relPens[i];

        if (sura != null) {
          useCoordY = true;
          glyphBox.coordY = suraTitleCoordY!;
        }

        final finalCoordX = pageCoordX;
        final finalCoordY = useCoordY ? glyphBox.coordY : coordY;

        final glyphBottom = finalCoordY + glyphBox.maxY + (yOffset != 0 ? yOffset : 0);
        if (glyphBottom > maxContentBottom) maxContentBottom = glyphBottom;

        if (line.lineType == 'ayah') {
          final minXInt = (pageCoordX + glyphBox.minX).floor();
          final maxXInt = (minXInt + (glyphBox.maxX - glyphBox.minX) + 0.5).floor();
          final minYInt = (coordY + glyphBox.minY).floor();
          final maxYInt = (minYInt + (glyphBox.maxY - glyphBox.minY) + 0.5).floor();
          wordBboxes.add(WordBbox(
            glyphPageLineId: glyph.glyphPageLineId,
            lineNumber: line.lineNumber,
            suraNumber: glyph.suraNumber ?? 0,
            ayahNumber: glyph.ayahNumber ?? 0,
            wordPosition: glyph.wordPosition ?? 0,
            minX: minXInt,
            maxX: maxXInt,
            minY: yOffset != 0 ? minYInt + yOffset : minYInt,
            maxY: yOffset != 0 ? maxYInt + yOffset : maxYInt,
          ));
        }

        positioned.add(PositionedGlyph(
          glyphPageLineId: glyph.glyphPageLineId,
          fontFile: lineFont,
          glyphCode: glyph.glyphCode,
          penX: finalCoordX,
          penY: finalCoordY,
          ptsize: ptsize,
          lineNumber: line.lineNumber,
          lineType: line.lineType,
        ));

        runningBox = mergeMaxBox(glyphBox, runningBox);
      }

      coordY -= runningBox.charDown;
      coordY += (openingSpread ? phi : 2) * runningBox.charUp;
    }

    // width * phi is only a starting guess at the page's aspect ratio; on
    // full 15-line pages the actual content commonly runs a bit taller than
    // that guess, which used to clip the last line against a fixed-size
    // canvas (see PageRenderer.renderImage). Grow to fit real content,
    // mirroring marginTop as a symmetric bottom margin.
    final height = maxContentBottom + marginTop > naturalHeight ? maxContentBottom + marginTop : naturalHeight;

    return PageLayout(
      pageNumber: pageNumber,
      width: width,
      height: height,
      ptsize: ptsize,
      glyphs: positioned,
      wordBboxes: wordBboxes,
    );
  }

  /// Runs the pen across one line's glyphs, advancing by each glyph's own
  /// `hmtx` advance width plus [extraPerGap] of justification slack, and
  /// reports both the pen positions (relative to the line origin) and the
  /// ink extent they produce.
  ({List<double> pens, double inkLo, double inkHi}) _penRun(
    String fontFile,
    List<RawGlyph> glyphs,
    double ptsize,
    double extraPerGap,
  ) {
    final scaleX = ptsize * 96 / 72 / db.getFontMetric(fontFile).unitsPerEm;
    final pens = <double>[];
    var penX = 0.0;
    var inkLo = double.infinity;
    var inkHi = double.negativeInfinity;

    for (final glyph in glyphs) {
      pens.add(penX);
      final m = db.getGlyphMetric(fontFile, glyph.glyphCode);
      if (m != null) {
        final lo = penX + m.xMin * scaleX;
        final hi = penX + m.xMax * scaleX;
        if (lo < inkLo) inkLo = lo;
        if (hi > inkHi) inkHi = hi;
        penX += m.advanceWidth * scaleX;
      }
      penX += extraPerGap;
    }

    if (!inkLo.isFinite) {
      inkLo = 0;
      inkHi = 0;
    }
    return (pens: pens, inkLo: inkLo, inkHi: inkHi);
  }

  /// Stretches one line to span exactly [target] of ink by sharing slack
  /// equally between its word gaps.
  ///
  /// Solved by iteration rather than one division because a line's widest
  /// ink is not always its last glyph: where an earlier glyph overhangs
  /// furthest, only the gaps before that glyph widen the span, so dividing
  /// the shortfall across every gap under-shoots. Each pass corrects the
  /// remaining shortfall, which converges upward in two or three rounds.
  ({List<double> pens, double inkLo, double inkHi}) _fitToMeasure(
    String fontFile,
    List<RawGlyph> glyphs,
    double ptsize,
    double target,
  ) {
    final gaps = glyphs.length - 1;
    var run = _penRun(fontFile, glyphs, ptsize, 0);
    if (gaps <= 0) return run;

    var extraPerGap = 0.0;
    for (var i = 0; i < 8; i++) {
      final shortfall = target - (run.inkHi - run.inkLo);
      if (shortfall.abs() < 0.01) break;
      extraPerGap += shortfall / gaps;
      run = _penRun(fontFile, glyphs, ptsize, extraPerGap);
    }
    return run;
  }

  /// The ink width every full line on this page should span, taken as the
  /// widest natural ayah-line ink extent. Each QCF page font is cut so its
  /// own page's lines already share a measure to within a few pixels, so the
  /// widest line *is* that measure and the rest fall only a hair short of
  /// it; stretching them to match removes the residual raggedness without
  /// inventing a width the font was never designed for. Returns 0 when the
  /// page has no ayah lines to derive a measure from, which disables
  /// justification for that page.
  double _justifyTargetMeasure(List<RawLine> lines, double ptsize) {
    var target = 0.0;
    for (final line in lines) {
      if (line.lineType != 'ayah' || line.glyphs.isEmpty) continue;
      final run = _penRun(line.glyphs.first.fontFile, line.glyphs, ptsize, 0);
      final span = run.inkHi - run.inkLo;
      if (span > target) target = span;
    }
    return target;
  }

  /// Where the header cartouche's baseline sits, as an offset from the
  /// baseline of the line it belongs to.
  ///
  /// The cartouche is measured at `ptsize * 1.8`, so its own `charDown` is
  /// 1.8x the line's -- hanging it at `-charDown`, as Page.pm did, lifts it
  /// most of a line above the text it heads, which is why the legacy code
  /// then had to push the whole rest of the page down to clear it.
  ///
  /// A Surah header takes exactly one of a page's fifteen line slots in the
  /// Mushaf, so off the opening spread the cartouche is centred on that
  /// slot's own typographic band -- `[coordY - charUp, coordY + charDown]`
  /// of the line's text metrics. Its ink is shorter than that band (108px
  /// against 117px at a 1000px page width), so it clears its neighbours
  /// without the line needing a scrap of extra height.
  double _ornamentBaselineOffset(GlyphBox ornamentBox, GlyphBox lineBox, bool openingSpread) {
    if (openingSpread) return -ornamentBox.charDown;
    final bandCenter = (lineBox.charDown - lineBox.charUp) / 2;
    return bandCenter - (ornamentBox.minY + ornamentBox.maxY) / 2;
  }

  /// Draws the sura header-box ornament immediately (a side effect, exactly
  /// like the Perl `if ($glyph->{position} == 1 and $line->{type} eq 'sura')`
  /// block) -- it does not participate in the main glyph's pen advance.
  void _placeHeaderBoxOrnament({
    required List<PositionedGlyph> positioned,
    required String lineFont,
    required double coordY,
    required _SuraHeader sura,
    required RawLine line,
  }) {
    positioned.add(PositionedGlyph(
      glyphPageLineId: null,
      fontFile: lineFont,
      glyphCode: sura.glyphCode,
      penX: sura.box.coordX,
      penY: coordY + sura.baselineOffset,
      ptsize: sura.ptsize,
      lineNumber: line.lineNumber,
      lineType: line.lineType,
    ));
  }

  /// Port of `_get_box`, generalized over 1+ codepoints so the same function
  /// serves both a whole line's concatenated text (for the initial centering
  /// measurement) and a single glyph (for placement) -- exactly like Perl's
  /// `_get_box` being called with either a `line` or a `glyph` hash.
  ///
  /// Horizontal advance uses each glyph's own advance width (hmtx) -- normal
  /// text shaping with kerning=0. Individual glyph placement in [layout]
  /// instead advances the pen by the *previous glyph's ink max_x*, matching
  /// GD::Text's pen-advance quirk (see class doc).
  GlyphBox _measureText(String fontFile, List<int> codes, double ptsize, double pageWidth, double coordY) {
    final fontInfo = db.getFontMetric(fontFile);
    final scaleX = ptsize * 96 / 72 / fontInfo.unitsPerEm;
    final scaleY = ptsize * 94 / 72 / fontInfo.unitsPerEm;

    var penX = 0.0;
    var minX = double.infinity;
    var maxX = double.negativeInfinity;
    var minY = double.infinity;
    var maxY = double.negativeInfinity;

    for (final code in codes) {
      final m = db.getGlyphMetric(fontFile, code);
      if (m == null) continue;
      final gMinX = penX + m.xMin * scaleX;
      final gMaxX = penX + m.xMax * scaleX;
      // Device space is Y-down (like GD and dart:ui Canvas): the topmost
      // point of a glyph is -yMax*scale (negative, above baseline), the
      // bottommost is -yMin*scale (positive when there's a descender).
      final gMinY = -m.yMax * scaleY;
      final gMaxY = -m.yMin * scaleY;
      if (gMinX < minX) minX = gMinX;
      if (gMaxX > maxX) maxX = gMaxX;
      if (gMinY < minY) minY = gMinY;
      if (gMaxY > maxY) maxY = gMaxY;
      penX += m.advanceWidth * scaleX;
    }
    if (minX.isInfinite) {
      minX = 0;
      maxX = 0;
      minY = 0;
      maxY = 0;
    }

    final widthOfText = maxX; // Perl: `my $width = $max_x;` (not max_x - min_x)
    final heightOfText = maxY - minY;
    final coordX = (pageWidth - widthOfText) / 2;

    // char_up/char_down are whole-font constants (GD::Text ascent/descent),
    // with the legacy BSML-substitution workaround for 4 known-buggy fonts.
    final metricsFont = _bsmlSubstituteFonts.any(fontFile.contains) ? 'QCF_BSML.TTF' : fontFile;
    final fm = metricsFont == fontFile ? fontInfo : db.getFontMetric(metricsFont);
    final charScaleY = ptsize * 94 / 72 / fm.unitsPerEm;
    final charUp = fm.ascent * charScaleY;
    final charDown = -fm.descent * charScaleY;

    return GlyphBox(
      coordX: coordX,
      coordY: coordY,
      minX: minX,
      maxX: maxX,
      minY: minY,
      maxY: maxY,
      charUp: charUp,
      charDown: charDown,
      width: widthOfText,
      height: heightOfText,
    );
  }
}

/// The header cartouche of one 'sura' line, measured once and then reused for
/// drawing it, for centring the sura's name inside it, and for the opening
/// spread's line advance.
class _SuraHeader {
  /// Glyph code of the 'header-box' ornament, drawn in the line's own font.
  final int glyphCode;

  /// The inflated size the cartouche is drawn at: `ptsize * 1.8`.
  final double ptsize;

  /// The cartouche's box as measured at [ptsize] -- ink extents plus the
  /// whole-font char_up/char_down at that inflated size.
  final GlyphBox box;

  /// The cartouche's baseline, relative to its line's baseline.
  final double baselineOffset;

  /// The sura title's baseline, relative to its line's baseline.
  final double titleCoordYOffset;

  const _SuraHeader({
    required this.glyphCode,
    required this.ptsize,
    required this.box,
    required this.baselineOffset,
    required this.titleCoordYOffset,
  });
}
