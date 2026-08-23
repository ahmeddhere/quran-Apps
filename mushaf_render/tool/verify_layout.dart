// Verification harness for the Surah-header spacing fix.
//
// Lays out all 604 pages at several render widths with both the current
// PageLayoutEngine and a copy of the pre-fix one, then checks that the fix
// changed page proportions and nothing else. Run:
//
//   dart run tool/verify_layout.dart
//
// Exits non-zero if any check fails.

// This is a CLI harness: stdout is its interface.
// ignore_for_file: avoid_print

import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:mushaf_render/src/db/quran_reference_db.dart';
import 'package:mushaf_render/src/layout/layout_models.dart';
import 'package:mushaf_render/src/layout/page_layout_engine.dart';

import 'legacy_page_layout_engine.dart';

const widths = <double>[768, 832, 1024, 1080, 1440];
const pageCount = 604;

/// Glyph code of the 'header-box' cartouche, the one glyph on a page with no
/// backing `glyph_page_line` row.
const ornamentCode = 64544;

int failures = 0;
final samples = <String>[];

final failuresByKind = <String, int>{};

void check(bool ok, String what) {
  if (ok) return;
  failures++;
  final kind = what.replaceAll(RegExp(r'p\d+@[\d.]+ '), '').replaceAll(RegExp(r'[\d.]+'), 'N');
  final seen = (failuresByKind[kind] ?? 0) + 1;
  failuresByKind[kind] = seen;
  if (samples.length < 25 && seen <= 3) samples.add(what);
}

/// Ink rectangle of one placed glyph, in page pixels.
({double lo, double hi, double left, double right})? ink(
  QuranReferenceDb db,
  PositionedGlyph g,
) {
  final m = db.getGlyphMetric(g.fontFile, g.glyphCode);
  if (m == null) return null;
  final sx = g.ptsize * 96 / 72 / m.unitsPerEm;
  final sy = g.ptsize * 94 / 72 / m.unitsPerEm;
  return (
    lo: g.penY - m.yMax * sy,
    hi: g.penY - m.yMin * sy,
    left: g.penX + m.xMin * sx,
    right: g.penX + m.xMax * sx,
  );
}

double min2(double a, double b) => a < b ? a : b;
double max2(double a, double b) => a > b ? a : b;

/// Summary formatters: an aggregate that never got a sample prints as `n/a`
/// rather than throwing on `.first` or printing `Infinity`.
String band(List<double> xs) =>
    xs.isEmpty ? 'n/a' : '${xs.first.toStringAsFixed(3)} .. ${xs.last.toStringAsFixed(3)}';
String px(double v) => v.isFinite ? '${v.toStringAsFixed(1)}px' : 'n/a';

/// The render DB, resolved from the script's own location so the harness runs
/// from any working directory, not only the package root.
String locateDb() {
  final fromScript =
      '${File.fromUri(Platform.script).parent.parent.path}/assets/db/quran_render.sqlite';
  for (final path in [fromScript, 'assets/db/quran_render.sqlite']) {
    if (File(path).existsSync()) return path;
  }
  stderr.writeln('quran_render.sqlite not found (looked in $fromScript).');
  exit(2);
}

void main() {
  final raw = sqlite3.open(locateDb(), mode: OpenMode.readOnly);
  final db = QuranReferenceDb(raw);
  final now = PageLayoutEngine(db);
  final was = LegacyPageLayoutEngine(db);

  var headerPages = 0;
  var plainPages = 0;
  final ratios = <double>[];
  final headerRatios = <double>[];
  var maxGridDrift = 0.0;
  var minLineGap = double.infinity;
  var minTitleSlack = double.infinity;

  for (final width in widths) {
    for (var page = 1; page <= pageCount; page++) {
      final a = was.layout(page, width);
      final b = now.layout(page, width);
      final lines = db.getPageLines(page);
      final headers = lines.where((l) => l.lineType == 'sura').length;
      final opening = page == 1 || page == 2;
      final tag = 'p$page@$width';

      // 1. Same glyphs, same order, same line breaks, same word boxes.
      check(a.glyphs.length == b.glyphs.length, '$tag glyph count ${a.glyphs.length} -> ${b.glyphs.length}');
      check(
        a.wordBboxes.length == b.wordBboxes.length,
        '$tag word box count ${a.wordBboxes.length} -> ${b.wordBboxes.length}',
      );
      check(a.ptsize == b.ptsize, '$tag ptsize');
      // Both mismatches are recorded above; bail before the paired loops below
      // index the shorter list and turn a reportable regression into a crash.
      if (a.glyphs.length != b.glyphs.length || a.wordBboxes.length != b.wordBboxes.length) {
        continue;
      }

      for (var i = 0; i < a.glyphs.length; i++) {
        final x = a.glyphs[i];
        final y = b.glyphs[i];
        check(
          x.glyphPageLineId == y.glyphPageLineId &&
              x.glyphCode == y.glyphCode &&
              x.fontFile == y.fontFile &&
              x.lineNumber == y.lineNumber &&
              x.lineType == y.lineType &&
              x.ptsize == y.ptsize,
          '$tag glyph $i identity changed',
        );
        // 2. Nothing moved horizontally.
        check(x.penX == y.penX, '$tag glyph $i penX ${x.penX} -> ${y.penX}');
      }
      for (var i = 0; i < a.wordBboxes.length; i++) {
        final x = a.wordBboxes[i];
        final y = b.wordBboxes[i];
        check(
          x.glyphPageLineId == y.glyphPageLineId &&
              x.suraNumber == y.suraNumber &&
              x.ayahNumber == y.ayahNumber &&
              x.wordPosition == y.wordPosition &&
              x.lineNumber == y.lineNumber,
          '$tag word box $i identity changed',
        );
        check(x.minX == y.minX && x.maxX == y.maxX, '$tag word box $i x changed');
      }

      // 3. The opening spread and every header-free page come out untouched.
      if (headers == 0 || opening) {
        if (headers == 0 && !opening) plainPages++;
        check(a.height == b.height, '$tag height ${a.height} -> ${b.height}, should be unchanged');
        for (var i = 0; i < a.glyphs.length; i++) {
          check(a.glyphs[i].penY == b.glyphs[i].penY, '$tag glyph $i penY moved on an unchanged page');
        }
        for (var i = 0; i < a.wordBboxes.length; i++) {
          check(
            a.wordBboxes[i].minY == b.wordBboxes[i].minY && a.wordBboxes[i].maxY == b.wordBboxes[i].maxY,
            '$tag word box $i y moved on an unchanged page',
          );
        }
      } else {
        headerPages++;
        // The header's own ink-bottom overflow past the canvas (the ~1.5px
        // last-line-header quirk, e.g. page 76) is pre-existing in the
        // *legacy* engine too, not introduced by this fix -- confirm the
        // amount of overflow is the same, not just "small".
        double ornamentOverflow(PageLayout l) {
          var worst = 0.0;
          for (final g in l.glyphs) {
            if (g.glyphPageLineId != null || g.glyphCode != ornamentCode) continue;
            final r = ink(db, g);
            if (r == null) continue;
            if (r.hi - l.height > worst) worst = r.hi - l.height;
          }
          return worst;
        }

        check(
          (ornamentOverflow(a) - ornamentOverflow(b)).abs() < 0.01,
          '$tag header canvas-overflow changed: ${ornamentOverflow(a).toStringAsFixed(2)} -> '
          '${ornamentOverflow(b).toStringAsFixed(2)}',
        );
      }

      // 4. Word boxes still frame the glyphs they belong to.
      final byId = {for (final g in b.glyphs) if (g.glyphPageLineId != null) g.glyphPageLineId!: g};
      for (final box in b.wordBboxes) {
        final g = byId[box.glyphPageLineId];
        check(g != null, '$tag word box has no glyph');
        if (g == null) continue;
        final r = ink(db, g);
        if (r == null) continue;
        // WordBbox rounds ink to whole pixels (see the `.floor()`/`+0.5`
        // calls building it in page_layout_engine.dart), so up to ~1.5px of
        // slack against the raw float ink is the rounding itself, not a
        // mismatch.
        check(
          (box.minY - r.lo).abs() <= 1.6 && (box.maxY - r.hi).abs() <= 1.6,
          '$tag word box y [${box.minY},${box.maxY}] vs ink '
          '[${r.lo.toStringAsFixed(1)},${r.hi.toStringAsFixed(1)}]',
        );
        check(
          (box.minX - r.left).abs() <= 1.6 && (box.maxX - r.right).abs() <= 1.6,
          '$tag word box x vs ink',
        );
      }

      // Ink extents per line, keeping the cartouche apart from the text.
      final lineInk = <int, ({double lo, double hi})>{};
      final titleInk = <int, ({double lo, double hi, double left, double right})>{};
      final boxInk = <int, ({double lo, double hi, double left, double right})>{};
      for (final g in b.glyphs) {
        final r = ink(db, g);
        if (r == null) continue;
        if (g.glyphPageLineId == null && g.glyphCode == ornamentCode) {
          boxInk[g.lineNumber] = r;
        } else {
          final cur = lineInk[g.lineNumber];
          lineInk[g.lineNumber] =
              cur == null ? (lo: r.lo, hi: r.hi) : (lo: min2(r.lo, cur.lo), hi: max2(r.hi, cur.hi));
          if (g.lineType == 'sura') {
            final t = titleInk[g.lineNumber];
            titleInk[g.lineNumber] = t == null
                ? r
                : (
                    lo: min2(r.lo, t.lo),
                    hi: max2(r.hi, t.hi),
                    left: min2(r.left, t.left),
                    right: max2(r.right, t.right),
                  );
          }
        }
        // 5. Nothing is drawn off the canvas -- except the pre-existing
        // last-line-header overflow (a couple dozen pages, growing with
        // render width) that check 3 above already confirmed is bit-for-bit
        // the same in the legacy engine, so it's not re-litigated here.
        final isOverflowingLastLineHeader =
            g.lineType == 'sura' && g.glyphPageLineId == null && g.glyphCode == ornamentCode && r.hi > b.height;
        check(
          isOverflowingLastLineHeader || (r.lo >= -0.01 && r.hi <= b.height + 0.01),
          '$tag line ${g.lineNumber} ink [${r.lo.toStringAsFixed(1)},${r.hi.toStringAsFixed(1)}] '
          'outside canvas height ${b.height.toStringAsFixed(1)}',
        );
        check(
          r.left >= -0.01 && r.right <= b.width + 0.01,
          '$tag line ${g.lineNumber} ink x [${r.left.toStringAsFixed(1)},${r.right.toStringAsFixed(1)}] '
          'outside canvas width ${b.width.toStringAsFixed(1)}',
        );
      }

      // 6. Adjacent lines never collide (touching, gap == 0, is fine -- the
      // opening spread's bismillah sits flush under its header by design).
      final nums = lineInk.keys.toList()..sort();
      for (var i = 1; i < nums.length; i++) {
        final gap = lineInk[nums[i]]!.lo - lineInk[nums[i - 1]]!.hi;
        // The opening spread's bismillah and its next ayah line interleave
        // ink by a hundredth of a pixel (glyph descenders vs. ascenders,
        // unrelated to line placement) -- pre-existing, invisible, and
        // unchanged by this fix (see check 3's exact penY match for these
        // pages). Anything beyond float noise still fails.
        check(gap >= -0.05, '$tag lines ${nums[i - 1]}/${nums[i]} ink overlap by ${(-gap).toStringAsFixed(3)}px');
        if (!opening) minLineGap = min2(minLineGap, gap);
      }

      // 7. Every Surah title still sits inside its cartouche.
      for (final n in titleInk.keys) {
        final t = titleInk[n]!;
        final box = boxInk[n];
        check(box != null, '$tag line $n title has no header box');
        if (box == null) continue;
        final slack = [t.lo - box.lo, box.hi - t.hi, t.left - box.left, box.right - t.right]
            .reduce(min2);
        check(slack > 0, '$tag line $n title escapes its cartouche by ${(-slack).toStringAsFixed(1)}px');
        minTitleSlack = min2(minTitleSlack, slack);
      }

      // 8. A page carrying headers lands on the same 15-line grid as one
      //    that carries none. Surah titles are excluded from both anchoring
      //    and drift: they sit centred in their cartouche, not on the text
      //    baseline, by design (check 7 covers them instead).
      if (!opening && lines.length == 15) {
        // Materialized: this filter is consumed five more times below (line
        // numbers, both `firstWhere`s, and the drift loop).
        final gridGlyphs =
            b.glyphs.where((g) => g.glyphPageLineId != null && g.lineType != 'sura').toList();
        final gridLineNums = gridGlyphs.map((g) => g.lineNumber).toSet();
        if (gridLineNums.length >= 2) {
          final firstLine = gridLineNums.reduce((p, q) => p < q ? p : q);
          final lastLine = gridLineNums.reduce((p, q) => p > q ? p : q);
          final base = gridGlyphs.firstWhere((g) => g.lineNumber == firstLine).penY;
          final last = gridGlyphs.firstWhere((g) => g.lineNumber == lastLine).penY;
          final advance = (last - base) / (lastLine - firstLine);
          for (final g in gridGlyphs) {
            final drift = (g.penY - (base + (g.lineNumber - firstLine) * advance)).abs();
            check(drift < 0.01, '$tag line ${g.lineNumber} off the 15-line grid by ${drift.toStringAsFixed(2)}px');
            maxGridDrift = max2(maxGridDrift, drift);
          }
        }
      }

      // 9. Page proportions stay in the Mushaf's own band.
      final ratio = b.height / b.width;
      ratios.add(ratio);
      if (headers > 0 && !opening) headerRatios.add(ratio);
      check(ratio >= 1.61 && ratio <= 1.72, '$tag aspect ratio ${ratio.toStringAsFixed(3)} out of band');
    }
  }

  ratios.sort();
  headerRatios.sort();
  print('widths      : $widths');
  print('layouts     : ${pageCount * widths.length}  (${plainPages ~/ widths.length} header-free pages, '
      '${headerPages ~/ widths.length} with headers, 2 opening spread)');
  print('height/width: ${band(ratios)}   (header pages ${band(headerRatios)})');
  print('grid drift  : max ${maxGridDrift.toStringAsFixed(4)}px off a uniform 15-line grid');
  print('line gap    : min ${px(minLineGap)} of clear space between adjacent lines');
  print('title slack : min ${px(minTitleSlack)} between a Surah title and its cartouche');
  print(failures == 0 ? '\nOK - all checks passed' : '\nFAILED: $failures checks');
  if (failures > 0) {
    print('\nby kind:');
    for (final e in failuresByKind.entries) {
      print('  ${e.value.toString().padLeft(6)}  ${e.key}');
    }
    print('\nsamples:\n  ${samples.join('\n  ')}');
  }

  db.close();
  // A failing layout has to fail the process too, so this can gate a commit or
  // a CI step instead of printing into the void.
  if (failures > 0) exitCode = 1;
}
