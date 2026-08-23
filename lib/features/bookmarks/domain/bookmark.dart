import 'package:flutter/foundation.dart';

/// A user-saved position in the Mushaf.
///
/// A bookmark is identified by its [pageNumber] — one Mushaf page holds at most
/// one bookmark, which is what makes the reader's top-bar toggle a toggle. The
/// Surah/Ayah/Juz' fields are the *context* of that page: where in the Quran it
/// begins, resolved when the bookmark is saved so the list can show it without
/// re-deriving anything.
@immutable
class Bookmark {
  /// Row id, assigned by the database. Null before the bookmark is stored.
  final int? id;

  /// 1-based Mushaf page, 1..604.
  final int pageNumber;

  /// Surah the page opens with.
  final int surahId;

  /// Ayah number, within [surahId], the page opens with.
  final int ayahNumber;

  /// Juz' the page belongs to, 1..30.
  final int juzNumber;

  /// The Surah's transliterated name at the time of saving, e.g. "Al-Baqara".
  ///
  /// Denormalised on purpose: the list renders from the bookmark row alone, so
  /// a row is readable even if the Surah lookup is unavailable. Null on rows
  /// carried over from the pre-SQLite store that never recorded one.
  final String? label;

  /// When the bookmark was first saved. The list's sort key.
  final DateTime createdAt;

  /// When its context was last rewritten. Equal to [createdAt] until a
  /// re-save updates the row in place.
  final DateTime updatedAt;

  const Bookmark({
    required this.pageNumber,
    required this.surahId,
    required this.ayahNumber,
    required this.juzNumber,
    required this.createdAt,
    required this.updatedAt,
    this.id,
    this.label,
  });

  Bookmark copyWith({
    int? id,
    int? pageNumber,
    int? surahId,
    int? ayahNumber,
    int? juzNumber,
    String? label,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Bookmark(
      id: id ?? this.id,
      pageNumber: pageNumber ?? this.pageNumber,
      surahId: surahId ?? this.surahId,
      ayahNumber: ayahNumber ?? this.ayahNumber,
      juzNumber: juzNumber ?? this.juzNumber,
      label: label ?? this.label,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Equality is by page, matching the database's unique constraint: two
  /// bookmarks on the same page are the same bookmark however their timestamps
  /// differ. This is what lets the provider swap an optimistic row for the
  /// stored one without the list flickering.
  @override
  bool operator ==(Object other) =>
      other is Bookmark && other.pageNumber == pageNumber;

  @override
  int get hashCode => pageNumber.hashCode;

  @override
  String toString() =>
      'Bookmark(page: $pageNumber, surah: $surahId, ayah: $ayahNumber)';
}
