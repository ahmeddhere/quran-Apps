# mushaf_render

Standalone Mushaf page rendering extracted from `mushaf_app`: glyph layout,
coordinate calculation, and rasterization. No app UI, no page caching, no
navigation — just "page number + pixel width → glyph coordinates + image".

The layout engine and renderer were originally copied **verbatim** from the
legacy project and verified byte-for-byte identical to it across all 604
pages. One deliberate deviation since: the legacy engine merged the Surah
header-box ornament's inflated (`ptsize * 1.8`) box into the line-advance
metrics, which pushed every line below a header down by ~2.5 line slots. Off
the decorated opening spread (pages 1-2, which keep the legacy geometry
verbatim), a header now reserves exactly the one line slot it occupies in the
Mushaf, and page proportions across all 604 pages are re-verified after every
change to `page_layout_engine.dart` by `tool/verify_layout.dart` (glyph
identity, line-grid uniformity, word-box/ink agreement, and title/cartouche
containment against a frozen copy of the pre-fix engine).

## What's inside

| Path | Role |
| --- | --- |
| `src/layout/page_layout_engine.dart` | Coordinate calculation — port of the legacy Perl/GD `Page.pm` |
| `src/layout/layout_models.dart` | `GlyphBox`, `PositionedGlyph`, `PageLayout` |
| `src/render/page_renderer.dart` | Rasterizes a `PageLayout` to a transparent-background PNG |
| `src/fonts/font_manager.dart` | Lazily registers the per-page QCF fonts |
| `src/db/quran_reference_db.dart` | Read-only glyph / metrics / ornament queries |
| `src/db/models.dart` | Row + `WordBbox` models |
| `src/mushaf_renderer.dart` | `MushafRenderer` facade |
| `assets/db/quran_render.sqlite` | Render-only database (39.6 MB) |
| `assets/fonts/QCF_*.TTF` | The 605 fonts (93 MB) |

## Install

Add it as a path dependency:

```yaml
dependencies:
  mushaf_render:
    path: ../mushaf_render
```

Assets are declared by this package, so the host app needs no asset entries.

On Android you also need the SQLite native library in the host app:

```yaml
dependencies:
  sqlite3_flutter_libs: ^0.5.0
```

## Use

```dart
final renderer = await MushafRenderer.open();

// Coordinates only — cheap, no rasterization.
final layout = renderer.layoutPage(1, 1080);
for (final box in layout.wordBboxes) {
  // box.minX/maxX/minY/maxY are pixels within the rendered page,
  // tagged with box.suraNumber / box.ayahNumber / box.wordPosition.
}

// Coordinates + PNG in one step.
final page = await renderer.generatePage(1, 1080);
Image.memory(page.png, width: page.width / MediaQuery.of(context).devicePixelRatio);

renderer.close();
```

`MushafRenderer.open()` copies the database asset into the app support
directory on first launch (SQLite cannot read an asset in place) and opens it
read-only.

### Widths and hit-testing

Layout is resolution-dependent by design: point size, line advance and page
height all derive from the requested pixel `width`, so rendering at a new
width is a full re-layout rather than a scale. Pass the *physical* pixel width
(`logicalWidth * devicePixelRatio`) and use the same width's `wordBboxes` when
hit-testing, converting taps back with `localPosition * devicePixelRatio`.

Pages are rendered on a **transparent** background; draw your own paper colour
underneath. The layout centres text across the full requested width with no
side margins, so add any visual gutter by rendering narrower than the screen.

## Notes on the extraction

- **Fonts.** All 605 (`QCF_P001`–`QCF_P604` plus `QCF_BSML`) are required and
  bundled; verified against the exact set the layouts reference. `QCF_BSML`
  supplies the basmala glyphs *and* substitutes vertical metrics for four
  known-buggy page fonts. The `asciifix/` variants are not used and were left
  behind.
- **Database.** Trimmed from 57.1 MB to 39.6 MB by dropping tables unrelated
  to rendering (`word_translation`, `word_arabic`, `word_lemma`, `word_root`,
  `word_stem`, `language`), unread columns (`glyph.description`,
  `glyph_metrics.ascent`/`descent`, and others), and unused indexes. Every
  render query was diffed against the original database and returns identical
  rows.
- **Dropped from the app.** The PNG disk cache and its writable
  `generated.sqlite` (`GeneratedDb`, `PageGenerationService`), the reader UI
  (`MushafPageView`, `PageImageView`, tap highlighting), `main.dart`, tests,
  and the `tool/` migration scripts. Caching is an app-level policy decision,
  so it is left to the host; `generatePage` returns bytes, not a file path.
