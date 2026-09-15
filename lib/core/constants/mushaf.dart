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

  /// Width ÷ height of every Mushaf page — `1 / phi`, the golden ratio the
  /// Mushaf's own proportions are cut to.
  ///
  /// The `quran-image` server renders every page as this same rectangle
  /// (`height == (width * phi).floor()`, Surah headers included), so it is
  /// effectively constant. The reader still reads it back per page from the
  /// fetched `PageLayout` so a page image and the box drawn over it always
  /// agree; this is the value used before a page's layout has arrived.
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
