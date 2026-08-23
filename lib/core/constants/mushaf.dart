/// Structural constants of the standard 604-page Madani Mushaf.
///
/// Pure Dart on purpose — no Flutter import — so the domain layer of every
/// feature can depend on it without dragging the framework in. Colours live in
/// `core/theme/mushaf_colors.dart`; storage keys live with the repository that
/// owns them.
class Mushaf {
  const Mushaf._();

  /// Number of pages in the Mushaf.
  static const int pageCount = 604;

  /// First page number. Page numbers are 1-based throughout the app.
  static const int firstPage = 1;

  /// Last page number, derived so [pageCount] stays the single source of truth.
  static const int lastPage = firstPage + pageCount - 1;

  /// The shape of a page whose content fits the canvas the layout engine
  /// first reserves for it — `width * phi`, the golden ratio the Mushaf's own
  /// proportions are cut to.
  ///
  /// Only a *fallback*. A page's real shape is whatever `mushaf_render` lays
  /// it out to, which is this or taller — a page carrying Surah headers needs
  /// more height than the initial canvas — and the reader asks
  /// `MushafPageStore.aspectRatioOf` for it page by page. This is the answer
  /// used before that index has been built, or for a page missing from it: a
  /// page-shaped box rather than no box at all.
  static const double naturalPageAspectRatio = 1 / 1.6180339887498949;

  /// Lines per page in the standard Madani Mushaf. Used to state the gap
  /// between pages in Auto Scroll's view as a number of lines rather than a
  /// bare figure of dp, so it stays proportional to the page.
  static const int linesPerPage = 15;

  /// True when [pageNumber] addresses a real Mushaf page.
  static bool containsPage(int pageNumber) =>
      pageNumber >= firstPage && pageNumber <= lastPage;

  /// Pulls [pageNumber] into the valid range, so out-of-range input degrades
  /// to the nearest real page instead of throwing.
  static int clampPage(int pageNumber) => pageNumber.clamp(firstPage, lastPage);
}
