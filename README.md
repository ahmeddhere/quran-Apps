# quran_app

A 604-page Mushaf reader that **renders every page on the device** — no page
pictures ship with the app — over a prebuilt SQLite index. Browse by Surah,
Juz' or bookmark; read right-to-left like a physical Mushaf; search the Quran
with or without harakat.

## Architecture

The codebase is **feature-first**: each feature owns its own vertical slice of
domain, data and presentation code. `core/` holds only what more than one
feature needs, and `app/` is the composition root.

```
lib/
  main.dart              entry point: caps the image cache, bootstraps, runApp
  app/
    dependencies.dart    builds every repository and reads startup state
    app.dart             publishes providers, MaterialApp, themes
  core/
    constants/mushaf.dart   Mushaf page/range constants (pure Dart)
    theme/                  ThemeData + MushafColors theme extension
    database/               opens the bundled Mushaf DB and the writable user DB
    utils/arabic_text.dart  diacritic folding for Arabic search
    widgets/                shared widgets (EmptyState)
  features/
    quran/               pages, Surahs, Juz', verse search, the reader
                         (data/mushaf_page_store.dart renders and caches pages)
    bookmarks/           saved pages
    reading_progress/    last-read page
    settings/            theme preference
    home/                the tabbed index that composes the others

mushaf_render/           vendored package: glyph layout, the QCF fonts and the
                         reference database that turn a page number + a pixel
                         width into glyph coordinates and an image
```

Every feature follows the same three-layer shape:

```
features/<feature>/
  domain/        entities + repository interface   (no Flutter, no SQL)
  data/          repository implementation + data sources
  presentation/  screens, widgets, ChangeNotifier providers
```

### Dependency rules

1. `domain` depends on nothing but Dart and `core/constants`.
2. `data` implements `domain`'s interfaces; nothing outside the feature imports
   its `data` package except `app/dependencies.dart`, which wires it up.
3. `presentation` talks to `domain` interfaces only, never to `data`.
4. A feature may use another feature's `domain` types and `presentation`
   widgets/providers — `home` composes all of them — but never its `data`.

`app/dependencies.dart` is the only place that knows which implementation
backs which interface.

### There is deliberately no use-case layer

Repository interfaces are the seam. Earlier revisions wrapped each repository
method in a one-line `UseCase` class; those were pure ceremony for an app whose
logic is this thin, and half of them were never even called. The two pieces of
real behaviour now live where they belong:

- toggling a bookmark is `BookmarkProvider.toggle`, built on the repository's
  plain `saveBookmark`/`removeBookmark` — the provider is what knows "toggle"
  means "add if absent, else remove", and it applies that in memory before the
  write lands so the reader's icon flips on the frame it was tapped;
- clamping the last-read page into range is the reading-progress repository's
  job, symmetric with the validation it already does on read.

Please don't reintroduce pass-through use-case classes.

### Startup

`AppDependencies.bootstrap()` opens SharedPreferences and **two** SQLite
databases, opens the page renderer, builds the repositories, loads the Mushaf
metadata cache, imports any bookmarks left in the pre-SQLite preferences store,
and reads the stored bookmarks, last-read page and theme — all **before**
`runApp`. Providers are then seeded with that state via constructor arguments.

The payoff is that the first frame is already correct: no loading spinners, no
post-frame callbacks, and no flash of the wrong theme.

### Where the app opens

Both answers hinge on one fact — whether this device has ever read a page.
`ReadingProgressRepository.getLastReadPage()` returns `int?` precisely so that
"never read anything" is a different answer from "page 1", which it otherwise
could not be.

| | route stack | theme |
|---|---|---|
| never read a page | the index | light |
| read before | the index, with that page on top of it | whatever was chosen |

The returning reader's stack is built by `onGenerateInitialRoutes` rather than
pushed from the index's own `initState`. That is what makes the page the
*first* thing painted: pushing after the fact would show the index for a frame
and then animate away from it, on every single launch. The index stays
underneath either way, so back out of the reader still lands on it.

The theme default is **light**, not `system`. A Mushaf is paper, and reading
against a dark ground is a deliberate choice rather than one inherited from the
phone's chrome — following the system would open the app on a dark page for
anyone whose phone happens to be dark. Dark mode is one tap away in either
menu, and once chosen it is remembered and wins over this default forever
after.

## Rendering a page

There are no page images in this repository. Every leaf is laid out and
rasterized on the device by the **`mushaf_render`** package (vendored at
`mushaf_render/`), which owns the whole of it: glyph layout ported from the
legacy Perl/GD renderer, the QCF page fonts, and the reference database of
glyph and font metrics behind them. Nothing about a page's geometry lives in
this app.

`MushafPageStore` (`features/quran/data/mushaf_page_store.dart`) is the app's
side of that: one instance per app, published as a provider.

### One render width per session

Layout is resolution-**dependent** by design — point size, line advance and the
page's own height all derive from the requested pixel width, so a new width is
a full re-layout rather than a scale. The store therefore picks **one** width
and stays on it:

- taken from the *display's* longest side, which neither a rotation nor a
  resized desktop window can change, and which bounds how wide a page will ever
  be drawn;
- rounded up to a multiple of 64 px, so every device in the same band shares
  one set of renders;
- clamped to 768–1440 px — the floor keeps the script legible on a small
  screen, the ceiling is where a 16 MB bitmap stops repaying its cost against a
  3× maximum zoom.

### What gets kept, and where

| cache | holds | lives |
|---|---|---|
| memory | 8 rendered pages (`ui.Image` + its `PageLayout`) | the store |
| memory | 32 page layouts — what a long press hit-tests against | the store |
| disk | one PNG per page ever rendered | `<appSupport>/mushaf_pages/w<width>/` |
| disk | the page-shape index, 604 × 8 bytes | `<appSupport>/mushaf_pages/aspects_<width>.bin` |

A cached PNG is only used when its pixel size still matches the layout it is
being asked for, so a cache left behind by an older build of the layout engine
is discarded rather than drawn. Anything generated for a width the device no
longer renders at is deleted on the next launch.

### Page shape, and why there is an index

The layout engine starts from a golden-ratio canvas (`width * phi`) and grows
it to fit whatever the page's content actually needs, so **pages are not all
the same shape**: page 1 comes out at 0.618 width ÷ height, a full text page
around 0.51, and page 603 — three Surah headers on one leaf — at 0.396. The
reader sizes the box a page will occupy *before* asking for the page, and Auto
Scroll's list needs the shape of the tallest page in the Mushaf to give every
leaf one extent, so all 604 shapes are recorded once in the index above.

Building that index means laying out all 604 pages, which is seconds of
arithmetic. It runs on a **background isolate** and is deliberately *not*
awaited at startup: holding the first frame behind it would trade a one-off
reflow for a one-off blank screen. Until it lands every page reports
`Mushaf.naturalPageAspectRatio`, and the store notifies its listeners once when
the real shapes arrive. Every later launch reads the index — under 5 KB — off
disk before the store is handed out, and nothing is ever notified.

### Colour

The renderer produces black glyphs on a **transparent** ground, so the page's
colour is the theme's rather than the picture's: `QuranPageImage` paints the
paper as `MushafColors.pageBackground` and tints the ink to
`MushafColors.pageInk` with a `srcIn` colour filter. Dark mode is therefore a
genuinely dark page, not a white sheet run through an inversion.

### Word boxes

Laying a page out also produces one pixel box per word, in that page's own
render space — `PageLayout.wordBboxes`, tagged with surah, ayah and word
position. `AyahHighlightLayer` hit-tests a long press against them and paints
the selected ayah from the very same numbers, so the highlight cannot drift out
of step with the glyphs underneath it. Each ayah's boxes include the roundel
carrying its number, so pressing that selects the ayah it closes.

## Data pipeline

`assets/Database.sql` is the upstream **MySQL** dump (InnoDB, backticks,
`AUTO_INCREMENT`). SQLite cannot read it directly, so it is converted offline
into `assets/quran.db`:

```bash
python tool/build_quran_db.py assets/Database.sql assets/quran.db
```

The converter:

- parses `surahs`, `pages`, `juz`, `hizb` and all 114 `quran_text` inserts;
- resolves each page/juz boundary to an absolute ayah index via
  `surahs.start_ayah`, then derives **surah → start page** and
  **juz → start page** by binary search over page boundaries;
- asserts page start positions increase monotonically;
- writes an app-focused schema and reports verification counts.

Expected output: 114 surahs, 604 pages, 30 juz, 60 hizb, **6236 ayahs** (the
canonical total).

`Database.sql` is a build input, not a shipped asset: `pubspec.yaml` bundles
only `assets/quran.db` (~1.6 MB). The Mushaf's own glyphs come from
`mushaf_render`, which bundles its own reference database and fonts (see
[Rendering a page](#rendering-a-page)). Re-run the converter and rebuild
whenever the dump changes.

### Schema (`assets/quran.db`)

| table        | purpose |
|--------------|---------|
| `pages`      | `page_number` PK, start surah/ayah, `juz_number` |
| `surahs`     | names (ar/en/translation), type, ayah count, `start_page` |
| `juz`        | `start_page` and start surah/ayah |
| `hizb`       | the 60 hizb: `juz_id`, page range, start surah/ayah |
| `quran_text` | all 6236 ayah texts, indexed by `(surah_id, ayah_number)` |

### The user database (`quran_user.db`)

Bookmarks — and anything else the user creates in future — live in a
**second**, writable SQLite file, opened by `AppDatabase`. This is deliberate,
not incidental: `quran.db` is opened `readOnly` and is **re-copied wholesale**
from the app bundle whenever a shipped update changes its size (see
`QuranDatabase`), which is how a Quran data update reaches existing installs.
Anything the user had saved inside that file would be destroyed by the next
such copy. `quran_user.db` is never touched by that path; it is migrated in
place instead, versioned by `AppDatabase`'s own `onCreate`/`onUpgrade`.

Each feature that persists something owns its own migration steps (see
`BookmarkTable.migrations`) and hands them to `AppDatabase.instance()`; there
is no central list of every table in the app to keep in sync.

| table       | purpose |
|-------------|---------|
| `bookmarks` | one row per saved Mushaf page: `id` PK, `page_number` (unique), `surah_id`, `ayah_number`, `juz_number`, `label`, `created_at`, `updated_at` |

`page_number` carries a `UNIQUE` index, which is what makes the reader's
bookmark button a *toggle* rather than a way to pile up duplicates — enforced
by the database, not by whoever writes to it next. `CHECK` constraints mirror
`Mushaf`'s own bounds as a last line of defence; every writer clamps first, so
a constraint violation here means a bug, not bad user input.

Readers who installed a build from before bookmarks moved into SQLite have
their saved pages carried over automatically: `LegacyBookmarkStore` reads the
old `SharedPreferences` list once at startup, `BookmarkRepositoryImpl`
resolves each page's Surah/Ayah/Juz' context and inserts it, and the old key is
cleared only once the insert commits.

## Hadith data pipeline

The Hadith feature (Nine Books → Chapters → Baabs → Hadith Detail, hadiths read one
by one in a swipeable reader rather than through an intermediate list) is
sourced from sunnah.com, which has no current public API. Two offline
scripts, run manually before a build — never on-device — turn it into
`assets/hadith.db`:

```bash
python tool/scrape_sunnah.py          # scrapes sunnah.com -> tool/hadith_raw/
python tool/build_hadith_db.py        # tool/hadith_raw/ -> assets/hadith.db
```

`tool/scrape_sunnah.py` fetches each of the Nine Books' chapter lists and
hadiths as HTML, parses them, and writes one JSON file per (book, chapter)
under `tool/hadith_raw/`. It is deliberately slow (a fixed delay between
requests) and resumable: rerunning it skips any chapter already on disk, and
a chapter that fails every retry is recorded in
`tool/hadith_raw/_failed.json` rather than silently dropped. Two flags help
recover from an interrupted run:

- `python tool/scrape_sunnah.py --verify` — reports exactly which chapters
  are missing or recorded as failed, without fetching anything.
- `python tool/scrape_sunnah.py --retry-failed` — retries only the entries
  in `_failed.json`.

`tool/build_hadith_db.py` runs that same verification automatically and
**refuses to build** on an incomplete scrape (`--allow-incomplete` overrides
this for local iteration against a partial fetch — never for a release
build). It validates referential integrity (every hadith resolves to a real
chapter, every chapter to a real book) and reports per-book counts before
writing the database.

### Schema (`assets/hadith.db`)

| table | purpose |
|---|---|
| `hadith_books` | the Nine Books: `id` PK, `slug`, `name_ar`, `name_en`, `sort_order` |
| `hadith_chapters` | `id` PK, `book_id` FK, `chapter_number` (0 for an introduction, 35 for Nasa'i `35b`), `source_id` (sunnah.com path: `1`, `35b`, `introduction`), `title_ar`, `title_en` — ordered by `id` (page order) |
| `hadith_baabs` | `id` PK, `chapter_id` FK, `baab_number` (sunnah.com's label), `title_ar`, `title_en`, `intro_ar`, `intro_en` — only where sunnah.com marks Baabs up (none for Ahmad, Darimi, or Malik outside Kitabs 42/49) |
| `hadith` | `id` PK, `book_id`/`chapter_id` FK, `baab_id` FK (nullable), `hadith_number` (null for entries sunnah.com doesn't number), `reference`, `in_book_reference`, `narrator`, `arabic_text`, `translation_text` (nullable), `grade` (nullable) |

Bundled read-only and copied into app storage the same way `quran.db` is
(`HadithDatabase`, mirroring `QuranDatabase`) — deliberately **not** a table
inside `quran_user.db`, for the same reason bookmarks aren't inside
`quran.db`: this is reference content that gets replaced wholesale by a
shipped update, not user data. See `AppDatabase`'s own doc comment.

Which hadith was last read is therefore **not** a column here. It lives in
`SharedPreferences` as a single `book:chapter:hadith` string
(`HadithProgressRepositoryImpl`), the Hadith counterpart to
`reading_progress/`'s last-read page — one value, written whole, so a
partially-updated position can never name a hadith in a chapter it isn't in.
Tapping a book with a saved position skips its Fahras (chapter index) *and*
its chapter list entirely, landing straight in the reader on the hadith it
was left on — checked by a single indexed row lookup (`HadithProvider.
getHadith`) rather than pulling the whole book, which doubles as the
staleness check: an id a shipped database update dropped or renumbered reads
exactly like "no saved position" and falls back to the normal Fahras →
chapter list → reader flow. See `HadithScreen._openBook`. The
chapter-scoped version of the same restore (`HadithListScreen`) still
applies wherever a chapter is opened without going through that bypass —
browsing the Fahras from inside the reader's own "Books" button, say.

Offline search (Arabic and English together) is a normalized in-memory
substring index built lazily on first use —
`HadithRepositoryImpl._buildSearchIndex`, the same shape
`QuranMetadataRepositoryImpl.searchAyahs` already uses for Quran search,
scaled to the Hadith corpus. A SQLite FTS5 index was tried first but
dropped: FTS5's default tokenizer only matches from the start of a token,
which misses Arabic words carrying an attached prefix (a preposition or
article with no space before the word it attaches to) unless the query
happens to start at the same place — a real correctness problem for Arabic,
not just a rare edge case.

## Page ordering

Ordering is enforced at four independent layers, so a page can never render out
of sequence:

1. `page_number` is the SQLite primary key.
2. Every query is explicitly `ORDER BY page_number ASC` — never physical row
   order.
3. `QuranMetadataRepositoryImpl.load` re-sorts defensively after loading.
4. `PageView.builder` maps index `i` → page `i + 1`, and `itemCount` is fixed
   at `Mushaf.pageCount`, which structurally prevents going below page 1 or
   past 604.

`test/quran_page_order_test.dart` covers all of this against the real shipped
database.

### Lookups are binary searches

`getSurahForPage` and `pageForAyah` both answer "the last record starting at or
before this position", over lists that `load` has already sorted. They share one
`lastWhereAtOrBefore` helper. Surah start pages are only *non-decreasing* —
several short Surahs can share a page — so taking the **last** match is what
picks the Surah a page opens with.

## Home screen

A tabbed Mushaf index: **SURAHS**, **JUZ'**, **BOOKMARKS**. The Surahs tab
lists Surahs 1 → 114 only; Juz' have their own tab rather than being interleaved
as bands.

App bar actions: the book icon resumes at the last-read page, the magnifier
searches Surahs (or jumps straight to a typed page number), and the overflow
menu offers **Search**, **Go to page…** and **Dark Mode**.

`IndexMenuButton` builds that menu from the same `showAppMenu` sheet the
reader's `ReaderMenuButton` uses, with the same headings, so "the menu" is one
thing wherever it is reached from. Bookmarks is the one reader row missing, and
deliberately: the index already shows them as a tab. Like the reader's button it
only *reports* the chosen action — `HomeScreen._onMenuSelected` is what knows
that Search means the index's own inline bar and Dark Mode means
`ThemeProvider.toggleDarkMode`.

### Surah naming caveat

The source database's columns are misleadingly named:

| column | actually holds | example |
|---|---|---|
| `name_translation` | Latin **transliteration** | `Al-Faatiha` |
| `name_en` | English **meaning** | `The Opening` |

`Surah.transliteration` and `Surah.meaning` map them to their true roles. List
rows show the transliteration, matching a printed Mushaf index.

## Bookmarks

A bookmark saves a Mushaf **page**, not a bare page number: `PageBookmarkFactory`
resolves the Surah, Ayah and Juz' the page opens with at save time, so a row in
the list is readable — "Al-Baqara, Ayah 1, Juz' 1, Page 2" — without a join back
to the metadata cache every time it renders.

- **Where it's saved from**: the bookmark toggle in the reader's top bar, which
  reflects the page on screen and flips as the reader swipes, taps an edge zone,
  searches, follows a bookmark, or rotates the device.
- **Where it's read from**: the **BOOKMARKS** tab on the Mushaf index, and the
  reader's own ⋮ → Bookmarks screen, opened mid-session without leaving the
  page being read. Both are the same `BookmarksView` widget, so the list can
  never drift into being two different lists.
- **Opening one**: tapping a row turns the *same* reader to that page rather
  than pushing a second reader on top — the Bookmarks screen resolves with the
  chosen page number and the reader that opened it does the navigating.
- **Deleting**: swipe a row away, or its ✕; both offer an `Undo` snackbar.
  Clearing all bookmarks confirms first (`AlertDialog`) and still offers itself
  back afterwards — a confirmed mistake is still a mistake.
- **Writes are optimistic**: `BookmarkProvider` updates its in-memory list
  before the database write lands, since the toggle changes one glyph and
  waiting on disk I/O to show that would put a visible delay on the only
  feedback the tap produces. A failed write rolls the list back and surfaces a
  message rather than silently disagreeing with what's on disk.

## Reader behaviour

The reader reads **right-to-left**, like a physical Mushaf. The page *sequence*
is never reversed — `PageView` index `i` always renders page `i + 1`. Only the
axis is flipped, via `reverse: true`, which puts page 1 at the right edge with
page 2 to its left:

| gesture / control | result |
|---|---|
| drag toward the **right** | next page (1 → 2) |
| drag toward the **left** | previous page |
| tap right edge zone | next page |
| tap left edge zone | previous page |

Flipping direction with an RTL `Directionality` instead looks equivalent but is
not: the initial scroll offset then resolves against a mirrored axis and the
reader opens on an arbitrary page.

- The title shows the Surah's Arabic name over **`page N`**.
- **No bottom bar** — the page fills the full available height.
- Edge tap zones use tap-only recognizers, so a horizontal drag still reaches
  the `PageView` behind them.
- Boundaries are structural: `itemCount` is fixed, and the edge zones are
  inert on pages 1 and 604.
- Pages are rendered on the device at one width for the whole session — see
  [Rendering a page](#rendering-a-page) — and kept, so swiping the Mushaf never
  re-renders a page already read and a rotation re-uses the very same bitmap.
- **A leaf is never anything but paper or ink.** Either the page is already in
  memory — taken synchronously and painted on the first frame, with no
  loading state at any point — or the leaf shows blank paper until the page
  replaces it. Real renders are 47–122 ms and a disk-cache read is 40–50 ms,
  short enough that there is nothing worth narrating; a loading indicator was
  tried and dropped; see `quran_page_image.dart`.
- In dark mode the ink is painted in the theme's own `pageInk` rather than the
  page being inverted: the renderer hands over black glyphs on a *transparent*
  ground, so there is no white sheet to invert in the first place.
- Every leaf is **ruled down both long edges**, so one page on a screen reads
  as one half of an open spread. A Mushaf is bound right-to-left, so odd pages
  are rectos — spine on the **left**, outer edge on the right — and even pages
  mirror them:

  | page | gutter edge | outer edge |
  |---|---|---|
  | odd | left: single divider | right: double line |
  | even | right: single divider | left: double line |

  The ruling is built per page inside the `PageView`, so it belongs to the leaf
  and turns with it. It is painted *over* the page — which is opaque paper the
  full width of the frame — in the margin the script leaves blank: the
  innermost rule stops at 4% of the width and no page's script starts before
  5.2%.
- Last-read page persists (debounced 400 ms while swiping, committed
  immediately on exit).
- A page that cannot be rendered degrades to an inline placeholder — in the
  same spot as the loading badge, and for the same reason — instead of
  breaking the `PageView`.
- Search runs inline in the top bar: the reader is never torn down, and results
  drop down over a still-visible page.

### Rotation, zoom and the place in a page

A page is drawn inside the **window** its margins leave it — that is
`MushafPageSurface` — and is free to be bigger than that window:

| orientation | default | consequence |
|---|---|---|
| portrait | the whole page, contained | it fits; there is nothing to scroll |
| landscape | the full window **width** | it runs off the bottom, and scrolls |

Landscape has to fit the width: containing a whole Mushaf page in a viewport that
short would shrink the script to an unreadable band across the middle of the
screen.

Pinching magnifies the page up to **3 window-widths**, and down to whole-page.
Zoomed in past the width, a horizontal drag pans the page instead of turning the
leaf; the edge zones remain the way to turn a page while zoomed.

Nothing is re-derived when the device turns, because nothing is stored in a form
that a change of window shape would invalidate:

| what | held as | so a rotation… |
|---|---|---|
| the page | a `PageController` index | is carried across the viewport change by the controller itself |
| the place in the page | a **fraction** of the page's travel, not a pixel offset | resolves the same fraction against the new, taller page |
| the zoom | a **multiple of the window's width**, not an absolute size | means the same thing in a window of another shape |

A rotation is therefore a plain relayout: the reader's `State` survives it and the
first frame in the new orientation is already correct. There is no post-rotation
correction to be seen happening — which is what would read as a jump.

`MushafPageSurface` handles its own transform and gestures rather than nesting
`Scrollable`s or an `InteractiveViewer`. Two reasons: a `Scrollable` holds its
position in pixels and, when the viewport changes under it, keeps those pixels
and clamps them — on a rotation exactly the wrong answer, and correcting it
afterwards costs a frame at the wrong offset. And an `InteractiveViewer`'s
`ScaleGestureRecognizer` claims a sequence as soon as *one* pointer passes the pan
slop, which takes every drag away from the `PageView` turning the leaves. Here the
pinch recognizer withholds acceptance until a second finger is down, and the drag
recognizers are only registered on an axis that actually has somewhere to go.

### Keeping the screen awake

The screen stays awake for as long as the app is in front, on every screen —
a Mushaf page, a hadith or a dhikr is looked at for minutes without being
touched, which is exactly what the system's idle timer reads as "nobody is
here". There is **one** holder, `KeepScreenAwake`
(`lib/core/utils/keep_screen_awake.dart`), mounted in `QuranApp` above the
`MaterialApp`; no screen takes or drops the lock itself.

It has to be one. The platform has a single lock, and per-screen holders each
kept their own idea of whether it was held: popping the Hadith reader back to
the Mushaf released it out from under the Mushaf, and on first launch the
download screen's release left the language and permission steps — each stage
swaps the whole `MaterialApp` — with none, so the screen slept only the first
time the app was opened.

| event | what happens to the lock |
|---|---|
| the activity is created | taken natively in `MainActivity.onCreate`, before the first frame |
| the app widget mounts | taken from Dart too (and on iOS) |
| any route is pushed, popped or replaced; a first-launch stage changes | untouched |
| the device is rotated | untouched — nothing above the navigator remounts |
| the app is inactive, hidden or paused | untouched — the lock only applies to a visible window, so a backgrounded app never holds the device awake |
| the app is resumed | re-asserted |

On Android this is `FLAG_KEEP_SCREEN_ON` on the activity's window — no
manifest permission and no `WakeLock` — and on iOS `isIdleTimerDisabled`.
Platform calls are chained rather than fired concurrently, and a platform that
has no wakelock to give (or a plugin that is not registered, as under
`flutter test`) is swallowed.

## Theming

Two themes, `AppTheme.light` and `AppTheme.dark`. Colours with no Material
counterpart — the page paper, the reader's grey bar, the Juz' band, the binding
rules — live in a `MushafColors` [`ThemeExtension`], read as
`MushafColors.of(context)`.

Widgets should never branch on `Theme.of(context).brightness` to pick a colour;
add the pair to `MushafColors` instead.

[`ThemeExtension`]: https://api.flutter.dev/flutter/material/ThemeExtension-class.html

## Search

Arabic is matched through `ArabicText.normalize`, which strips harakat and
Quranic annotation marks and folds letter variants (`آأإٱ` → `ا`, `ة` → `ه`, …).
A query typed plainly — `الرحمن` — therefore matches the fully vocalised text
`ٱلرَّحْمَٰنِ`. Both verse search and Surah-name search use it, so the two behave
the same.

The verse index (6236 normalized verses) is built lazily on the first search
and cached for the process lifetime.

## Testing

```bash
flutter pub get
flutter analyze     # expected: no issues
flutter test        # expected: all tests pass
dart format lib test
```

| file | covers |
|---|---|
| `test/quran_page_order_test.dart` | the shipped database: ordering, landmark pages, both binary-search lookups |
| `test/mushaf_word_boxes_test.dart` | the renderer's word boxes across all 604 pages: every page covered, every ayah of every surah, each page opening where the index says, every box inside its page |
| `test/quran_page_loading_test.dart` | what a leaf shows while its page is being made: never blank, a page already in memory never showing it, only the waiting leaf showing it, the light sheet under it, the failure state, and where the badge sits |
| `test/startup_destination_test.dart` | where the app opens and in which theme: the index in light for a device that has never read, the last-read page over the index for one that has, and a stored theme still winning |
| `test/reader_navigation_test.dart` | RTL navigation, chrome, inline search, go-to-page, bookmarks, dark mode |
| `test/reader_rotation_test.dart` | rotation keeping the page, the place in it, the zoom, the reading direction (and that the reader leaves the screen wakelock alone); pinch, pan and drag |
| `test/continuous_auto_scroll_test.dart` | Auto Scroll: the one button, its continuous view, pausing/resuming from the middle of the page, the speed zones, the immersive top bar, rotation, and what it preserves from paginated reading |
| `test/reader_menu_test.dart` | the reader's ⋮ menu in isolation: anchoring, sizing, colours, dismissal |
| `test/index_menu_test.dart` | the index's ⋮ menu in isolation: its three actions, headings, tap targets, toggle state |
| `test/keep_screen_awake_test.dart` | the app-wide wakelock: taken on mount, untouched by routes, stage swaps, backgrounding and rotation, re-asserted on resume |
| `test/quran_page_metadata_test.dart` | the margins around a page: Surah/Juz'/folio placement, the binding rules riding with the leaf, both across screen sizes and the gesture bar |
| `test/mushaf_binding_rules_test.dart` | the ruling geometry as pure maths: which edge is the gutter, the pair staying a pair, and both staying in the margin |
| `test/theme_contrast_test.dart` | WCAG contrast of every ink/ground pair both themes actually paint |
| `test/home_screen_test.dart` | the index tabs, the routes into the reader, and the ⋮ menu wired up end to end |
| `test/bookmark_repository_test.dart` | the `bookmarks` table against a real, throwaway SQLite file: schema, constraints, migrations, CRUD, the legacy import, failure paths |
| `test/bookmarks_view_test.dart` | the bookmarks list UI against a fake repository: rows, both deletes, undo, clear-all and its confirmation, the empty state, error surfacing |

Widget tests run against the **real** `assets/quran.db` via `sqflite_common_ffi`
and a fake, in-memory `BookmarkRepository` (`test/support/fake_bookmark_repository.dart`)
— real bookmark storage is exercised separately in `bookmark_repository_test.dart`,
against a throwaway SQLite file, since sqflite's I/O never completes inside a
widget test's fake-async zone.

Two constraints to know before adding tests:

- Load the database in `setUpAll`, not inside `testWidgets`. The ffi database
  needs real async, and `testWidgets`' fake-async zone will never let that
  future complete.
- For the same reason, repository code must not `await` a future created during
  test setup on a hot path. `searchAyahs` caches its index as a plain list and
  keeps the `await` inside a `??=` so it runs only once.

`analysis_options.yaml` enables lints beyond `flutter_lints` (single quotes,
directive ordering, explicit return types, `unawaited_futures`, strict casts)
and promotes unused code to warnings. It is expected to pass clean.
