/// How a span of Mushaf pages is written wherever the index shows one.
///
/// Stated once because the index says it in three places — a Juz', a Jalad and
/// each Maqra' — and a division that opens and closes on the same page has to
/// read "Page 84", not "Pages 84–84".
class PageLabel {
  const PageLabel._();

  /// e.g. "Page 84", "Pages 84–87".
  ///
  /// An en dash rather than a hyphen: it is a range, and at 13px a hyphen
  /// between two numerals reads as a minus sign.
  static String range(int startPage, int endPage) {
    if (endPage <= startPage) return single(startPage);
    return 'Pages $startPage–$endPage';
  }

  /// e.g. "Page 84".
  static String single(int page) => 'Page $page';
}
