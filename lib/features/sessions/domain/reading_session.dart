import 'package:flutter/foundation.dart';

import '../../fiqh/domain/fiqh_reading_position.dart';
import '../../hadith/domain/hadith_reading_position.dart';
import '../../settings/domain/scrolling_mode.dart';

/// A named, resumable reading position in the Mushaf.
///
/// A reader can keep several of these at once — one for daily Juz' reading,
/// one for memorisation review, one for a tafsir study — each remembering its
/// own place. Exactly one Mushaf session is ever [isActive]: the session the
/// reader is currently in, whose position the reader screen keeps up to date
/// as they swipe. See `ReadingSessionProvider`.
///
/// A Hadith session ([isHadith]) is the same idea for the Hadith reader, and
/// a Fiqh session ([isFiqh]) for the Fiqh books — each [SessionKind] keeps
/// its own separate active session.
@immutable
class ReadingSession {
  /// Client-generated, stable for the session's life — never reused, unlike a
  /// database row id, which a delete-then-recreate could hand out again.
  final String id;

  /// User-editable, e.g. "Daily Juz'", "Hifz Review". Never empty — an
  /// untitled session falls back to "Session N" at creation time.
  final String title;

  final int lastSurah;
  final int lastAyah;

  /// 1-based Mushaf page, 1..604.
  final int lastPage;

  /// The unit this session was reading by when it was last open.
  final ScrollingMode readingMode;

  final DateTime createdAt;

  /// When this session's position was last touched — either by reading or by
  /// being switched to. The list's sort key.
  final DateTime lastReadAt;

  final bool isActive;

  /// Where a Hadith session is — set only on one, which is what makes it a
  /// Hadith session. Its [lastSurah]/[lastAyah]/[lastPage]/[readingMode] are
  /// placeholders that only exist to satisfy the shared table's constraints.
  final HadithReadingPosition? hadith;

  /// Where a Fiqh session is — set only on one, which is what makes it a
  /// Fiqh session; the Mushaf fields are placeholders, as for [hadith].
  final FiqhReadingPosition? fiqh;

  const ReadingSession({
    required this.id,
    required this.title,
    required this.lastSurah,
    required this.lastAyah,
    required this.lastPage,
    required this.readingMode,
    required this.createdAt,
    required this.lastReadAt,
    required this.isActive,
    this.hadith,
    this.fiqh,
  });

  SessionKind get kind => hadith != null
      ? SessionKind.hadith
      : fiqh != null
      ? SessionKind.fiqh
      : SessionKind.mushaf;

  bool get isMushaf => kind == SessionKind.mushaf;
  bool get isHadith => kind == SessionKind.hadith;
  bool get isFiqh => kind == SessionKind.fiqh;

  ReadingSession copyWith({
    String? title,
    int? lastSurah,
    int? lastAyah,
    int? lastPage,
    ScrollingMode? readingMode,
    DateTime? lastReadAt,
    bool? isActive,
    HadithReadingPosition? hadith,
    FiqhReadingPosition? fiqh,
  }) {
    return ReadingSession(
      id: id,
      title: title ?? this.title,
      lastSurah: lastSurah ?? this.lastSurah,
      lastAyah: lastAyah ?? this.lastAyah,
      lastPage: lastPage ?? this.lastPage,
      readingMode: readingMode ?? this.readingMode,
      createdAt: createdAt,
      lastReadAt: lastReadAt ?? this.lastReadAt,
      isActive: isActive ?? this.isActive,
      hadith: hadith ?? this.hadith,
      fiqh: fiqh ?? this.fiqh,
    );
  }

  /// Equality is by id — two copies of the same session, mid-edit, are still
  /// the same session, the same way [Bookmark] equates by page.
  @override
  bool operator ==(Object other) => other is ReadingSession && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'ReadingSession($id, "$title", page: $lastPage, active: $isActive)';
}

/// Which reader a session belongs to — the main section it was saved from,
/// and so where resuming it leads. Each kind has its own active session.
enum SessionKind { mushaf, hadith, fiqh }
