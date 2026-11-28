import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/reading_progress_repository.dart';

/// Tracks the page the reader is on and persists it as the last-read page.
///
/// Seeded with [initialPage] read during startup, so "continue reading" is
/// correct on the first frame.
class ReadingProgressProvider extends ChangeNotifier {
  /// Writes are held back this long while the user keeps swiping, so a fast
  /// scroll through the Mushaf produces one write instead of hundreds.
  static const Duration _writeDelay = Duration(milliseconds: 400);

  final ReadingProgressRepository _repository;

  /// Told of every page the reader moves to — the Activity Report's page
  /// tracking (see `ActivityProvider.quranPageShown`).
  final ValueChanged<int>? onPageShown;

  ReadingProgressProvider(
    this._repository, {
    required int initialPage,
    this.onPageShown,
  }) : _lastReadPage = initialPage;

  int _lastReadPage;
  Timer? _debounce;

  int get lastReadPage => _lastReadPage;

  /// Updates the in-memory page immediately and persists it after a short
  /// debounce.
  void updateCurrentPage(int pageNumber) {
    if (pageNumber == _lastReadPage) return;
    _lastReadPage = pageNumber;
    onPageShown?.call(pageNumber);
    notifyListeners();
    _debounce?.cancel();
    _debounce = Timer(
      _writeDelay,
      () => _repository.saveLastReadPage(pageNumber),
    );
  }

  /// Persists immediately, e.g. when the reader screen is closed.
  Future<void> commitCurrentPage(int pageNumber) async {
    _debounce?.cancel();
    _lastReadPage = pageNumber;
    await _repository.saveLastReadPage(pageNumber);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
