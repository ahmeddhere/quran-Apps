import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../sessions/presentation/reading_session_provider.dart';
import '../domain/hadith.dart';
import '../domain/hadith_baab.dart';
import '../domain/hadith_book.dart';
import '../domain/hadith_chapter.dart';
import '../domain/hadith_grade_record.dart';
import '../domain/hadith_markup.dart';
import '../domain/hadith_metadata.dart';
import '../domain/hadith_progress_repository.dart';
import '../domain/hadith_reading_position.dart';
import '../domain/hadith_repository.dart';
import '../domain/hadith_scholarly.dart';

/// Drives the Hadith feature: the Nine Books, loaded once at startup (see
/// `AppDependencies.bootstrap`, matching how Quran metadata and the Adkar
/// catalog are both hydrated before the first frame), plus pass-through
/// reads for chapters/hadiths/search — each screen in the Nine Books →
/// Chapters → Hadith Detail flow queries only what it shows, rather than
/// this provider holding the whole ~62,000-hadith corpus.
class HadithProvider extends ChangeNotifier {
  final HadithRepository _repository;

  /// Where the last hadith read is persisted. Null only in tests that build
  /// this provider without one: the position is still tracked in memory, so
  /// restoring works within the session, it just doesn't outlive it.
  final HadithProgressRepository? _progress;

  /// Holds the Hadith reader's sessions; the active one follows every hadith
  /// read, the same way the Mushaf's active session follows its pages. Null
  /// only in tests that build this provider without one — [positionFor] then
  /// only knows [lastPosition].
  final ReadingSessionProvider? _sessions;

  final List<HadithBook> books;

  HadithProvider(
    this._repository, {
    required this.books,
    HadithProgressRepository? progress,
    ReadingSessionProvider? sessions,
    HadithReadingPosition? initialPosition,
  }) : _progress = progress,
       _sessions = sessions,
       _lastPosition = initialPosition;

  /// The last hadith read, seeded at startup from [_progress] so it is
  /// already correct on the first frame — see `AppDependencies.resolve`.
  /// Null until something has actually been read on this device.
  HadithReadingPosition? _lastPosition;
  HadithReadingPosition? get lastPosition => _lastPosition;

  /// Where to resume [bookId]: the active Hadith session's position if it
  /// is in this book — so a session switched to is where the book reopens —
  /// otherwise the last hadith read, if that was in this book. Null when
  /// neither is.
  HadithReadingPosition? positionFor(int bookId) {
    final session = _sessions?.activeHadithSession?.hadith;
    if (session != null && session.bookId == bookId) return session;
    final last = _lastPosition;
    if (last != null && last.bookId == bookId) return last;
    return null;
  }

  /// Records [hadith] as the hadith currently being read and persists it
  /// at once — one small preferences write, so the hadith a reader is on is
  /// the one that reopens even if the app is killed a moment later. Called
  /// by the reader as it opens and on every move — see `HadithPage`.
  ///
  /// Deliberately does **not** notify: nothing renders the position, it is
  /// only read imperatively at the moment a chapter is opened (see
  /// `HadithScreen`). Notifying would rebuild every `showTranslation`
  /// watcher — the reader among them — once per swipe, for a value none of
  /// them display, and the reader records its first position while it is
  /// still building. Anything that does come to *show* this (a "continue
  /// reading" row, say) needs a notification added here for it.
  void updateLastPosition(Hadith hadith) {
    final position = HadithReadingPosition(
      bookId: hadith.bookId,
      chapterId: hadith.chapterId,
      hadithId: hadith.id,
      hadithKey: hadith.hadithKey,
    );
    if (position == _lastPosition) return;
    _lastPosition = position;
    _sessions?.updateHadithPosition(position);
    final progress = _progress;
    if (progress != null) unawaited(progress.savePosition(position));
  }

  /// The exact hadith [position] names, re-read from the database — by its
  /// stable `hadith_key` where the position has one (row ids can move when
  /// the bundled database is rebuilt), else by its saved id, and only if
  /// that row is still in the book the position says. Null when the hadith
  /// can no longer be found: never a guessed neighbour.
  Future<Hadith?> resolvePosition(HadithReadingPosition position) async {
    final key = position.hadithKey;
    final hadith = key != null
        ? await hadithByKey(key)
        : await getHadith(position.hadithId);
    if (hadith == null) return null;
    if (key == null && hadith.bookId != position.bookId) return null;
    return hadith;
  }

  /// The hadith the Hadith tab reopens on — the last one read, kept across
  /// tab switches and restarts — re-read from the database, with its book.
  /// Null on a device that has read nothing yet (or after
  /// [clearLastPosition]), and when that hadith can no longer be found:
  /// the tab then opens on the Nine Books, as on the very first launch.
  Future<(HadithBook, Hadith)?> resumeTarget() async {
    final position = _lastPosition;
    if (position == null) return null;
    final Hadith? hadith;
    try {
      hadith = await resolvePosition(position);
    } on Object catch (error) {
      debugPrint('HadithProvider: last hadith not restored ($error)');
      return null;
    }
    if (hadith == null) return null;
    final book = books.where((b) => b.id == hadith!.bookId).firstOrNull;
    return book == null ? null : (book, hadith);
  }

  /// Forgets the last hadith read — the Nine Books' explicit "start from the
  /// beginning". Only this resets it: leaving the section, switching tabs
  /// or restarting the app never does.
  Future<void> clearLastPosition() async {
    _lastPosition = null;
    await _progress?.clearPosition();
  }

  /// Persists the tracked position immediately, without waiting out the
  /// debounce — what the reader does as it closes, so leaving the screen
  /// can't outrun the write.
  Future<void> commitLastPosition() async {
    final position = _lastPosition;
    if (position == null) return;
    await _progress?.savePosition(position);
    await _sessions?.commitHadithPosition();
  }

  /// Whether the English translation shows alongside the Arabic text —
  /// off by default (the user's request), toggleable from the reader's app bar for an
  /// Arabic-only reading view. Session-scoped rather than persisted: this
  /// is a per-sitting reading preference, not durable settings state.
  bool _showTranslation = false;
  bool get showTranslation => _showTranslation;

  void toggleShowTranslation() {
    _showTranslation = !_showTranslation;
    notifyListeners();
  }

  /// Memoized by book id: `HadithPage.show` re-queries this and
  /// [hadithsForBook] on *every* hadith tapped, even within the same book
  /// already open, since a hadith's own detail carries no chapter/hadith
  /// list of its own. Without caching, opening any hadith re-ran a
  /// several-thousand-row SQLite query and re-decoded every row into a
  /// [Hadith] each time — the multi-second wait on every tap into a book
  /// already loaded this session. Held for the provider's lifetime rather
  /// than evicted: a handful of books' worth of chapters/hadiths is small
  /// next to the ~62,000-hadith corpus this provider otherwise avoids
  /// holding in full (see the class doc).
  final Map<int, Future<List<HadithChapter>>> _chaptersCache = {};
  final Map<int, Future<List<Hadith>>> _hadithsForBookCache = {};

  Future<List<HadithChapter>> chaptersFor(HadithBook book) =>
      _chaptersCache[book.id] ??= _repository.getChapters(book.id);

  Future<List<Hadith>> hadithsFor(HadithChapter chapter) =>
      _repository.getHadiths(chapter.id);

  /// [chapter]'s Baabs — memoized like [chaptersFor], since opening a Kitab
  /// asks for them first to decide whether a Baab list comes next.
  final Map<int, Future<List<HadithBaab>>> _baabsCache = {};

  Future<List<HadithBaab>> baabsFor(HadithChapter chapter) =>
      _baabsCache[chapter.id] ??= _repository.getBaabs(chapter.id);

  /// Every hadith of [book], across all its chapters — what
  /// `HadithPage` swipes through so reaching the end of one
  /// chapter continues straight into the next.
  Future<List<Hadith>> hadithsForBook(HadithBook book) =>
      _hadithsForBookCache[book.id] ??= _repository.getHadithsForBook(book.id);

  Future<Hadith?> getHadith(int id) => _repository.getHadith(id);

  /// The "Today's Reminder" hadith for [dayIndex], from [bookId] when
  /// given — see `HadithRepository.getDailyHadith`.
  Future<Hadith?> dailyHadith(int dayIndex, {int? bookId}) =>
      _repository.getDailyHadith(dayIndex, bookId: bookId);

  /// The hadith whose stable `hadith_key` is [key], or null when the
  /// database has none — what opening a hadith by key resolves through.
  Future<Hadith?> hadithByKey(String key) async =>
      (await _repository.getHadithsByKeys([key]))[key];

  /// [hadith]'s gradings, one per grader — see `HadithRepository.getGrades`.
  Future<List<HadithGradeRecord>> gradesFor(Hadith hadith) =>
      _repository.getGrades(hadith);

  /// Other recorded narrations of [hadith] — see
  /// `HadithRepository.getRelatedNarrations`.
  Future<List<Hadith>> relatedNarrations(Hadith hadith) =>
      _repository.getRelatedNarrations(hadith);

  /// [hadith]'s narrator chain — see `HadithRepository.getChain`.
  Future<List<HadithChainLink>> chainFor(Hadith hadith) =>
      _repository.getChain(hadith);

  Future<NarratorProfile?> narrator(int narratorId) =>
      _repository.getNarrator(narratorId);

  Future<List<NarratorCriticOpinion>> criticOpinions(int narratorId) =>
      _repository.getCriticOpinions(narratorId);

  /// The narrations the takhrij links with [hadith] — see
  /// `HadithRepository.getRelatedHadiths`.
  Future<List<RelatedNarration>> relatedHadiths(Hadith hadith) =>
      _remember(_relatedCache, hadith.id, () {
        return _repository.getRelatedHadiths(hadith);
      });

  /// Where [hadith]'s isnad, matn and marked words are — see
  /// `HadithRepository.getMarkup`.
  Future<HadithMarkup?> markupFor(Hadith hadith) =>
      _remember(_markupCache, hadith.id, () => _repository.getMarkup(hadith));

  /// The شرح printed under [hadith], or null.
  Future<String?> sharhFor(Hadith hadith) =>
      _remember(_sharhCache, hadith.id, () => _repository.getSharh(hadith));

  Future<String?> gharibMeaning(int gharibId) =>
      _repository.getGharibMeaning(gharibId);

  Future<String?> footnote(int footnoteId) =>
      _repository.getFootnote(footnoteId);

  /// What each study tool holds for [hadith] — see [HadithToolSummary].
  /// [chapter] and [bookSlug] are [hadith]'s own, for the Baab tarjama and
  /// the compiler's remark that make up شرح.
  Future<HadithToolSummary> toolSummary(
    Hadith hadith, {
    required HadithChapter? chapter,
    required String bookSlug,
  }) => _remember(_summaryCache, hadith.id, () async {
    final related = await relatedHadiths(hadith);
    final chain = await chainFor(hadith);
    final grades = await gradesFor(hadith);
    final sharh = await sharhFor(hadith);
    final markup = await markupFor(hadith);
    final baabId = hadith.baabId;
    final baab = chapter == null || baabId == null
        ? null
        : (await baabsFor(chapter)).where((b) => b.id == baabId).firstOrNull;
    bool filled(String? s) => s != null && s.trim().isNotEmpty;
    final remark = markup == null
        ? null
        : splitCompilerRemark(
            markup.slice(markup.tail),
            bookSlug,
          ).compilerRemark;
    return HadithToolSummary(
      related: related.length,
      mutabaat: related
          .where((r) => r.kind == RelatedNarrationKind.mutabaah)
          .length,
      shawahid: related
          .where((r) => r.kind == RelatedNarrationKind.shahid)
          .length,
      chain: chain.length,
      hasRawah:
          chain.isNotEmpty ||
          filled(hadith.sanadText) ||
          filled(hadith.narrator),
      hasGrade: isSahihayn(bookSlug) || grades.isNotEmpty,
      hasSharh:
          filled(sharh) ||
          filled(remark) ||
          compilerNoteOf(hadith, bookSlug) != null ||
          filled(baab?.introAr) ||
          filled(baab?.introEn),
    );
  });

  /// The last few hadiths' related lists, markup, شرح and tool summaries:
  /// swiping back and forth, or opening a tool on the hadith just
  /// summarized, never queries twice. Bounded — the oldest entry goes first.
  final Map<int, Future<List<RelatedNarration>>> _relatedCache = {};
  final Map<int, Future<HadithToolSummary>> _summaryCache = {};
  final Map<int, Future<HadithMarkup?>> _markupCache = {};
  final Map<int, Future<String?>> _sharhCache = {};

  static Future<T> _remember<T>(
    Map<int, Future<T>> cache,
    int id,
    Future<T> Function() load,
  ) {
    final cached = cache.remove(id);
    if (cached != null) return cache[id] = cached;
    if (cache.length >= 24) cache.remove(cache.keys.first);
    return cache[id] = load();
  }

  /// Hadiths matching [query].
  ///
  /// A query that is nothing but digits is taken as a hadith *number* and
  /// looked up as one (see `HadithRepository.searchByNumber`); anything else
  /// is matched against the text — see `HadithRepositoryImpl.search` for how
  /// Arabic and English are matched together. Searching the text for a bare
  /// number would answer with whichever narrations happen to mention that
  /// figure, which is never what typing "137" into a hadith app means.
  Future<List<Hadith>> search(String query) {
    if (hadithNumberQuery(query) case final number?) {
      return _repository.searchByNumber(number);
    }
    return _repository.search(query);
  }

  /// Hadiths whose narrator or chain matches [query] — the search screen's
  /// الرواة tab.
  Future<List<Hadith>> searchNarrators(String query) =>
      _repository.searchNarrators(query);

  /// Baabs whose title matches [query] — the search screen's الأبواب tab.
  Future<List<HadithBaabMatch>> searchBaabs(String query) =>
      _repository.searchBaabs(query);
}

/// [query] read as a hadith number, or null when it isn't one.
///
/// Arabic-Indic (٠-٩) and Persian (۰-۹) digits fold to ASCII first, so the
/// number a reader types on an Arabic keyboard is the number that gets looked
/// up rather than a miss.
int? hadithNumberQuery(String query) {
  final buffer = StringBuffer();
  for (final rune in query.trim().runes) {
    final digit = switch (rune) {
      >= 0x0030 && <= 0x0039 => rune - 0x0030, // 0-9
      >= 0x0660 && <= 0x0669 => rune - 0x0660, // ٠-٩
      >= 0x06F0 && <= 0x06F9 => rune - 0x06F0, // ۰-۹
      _ => null,
    };
    if (digit == null) return null;
    buffer.write(digit);
  }
  return buffer.isEmpty ? null : int.tryParse(buffer.toString());
}
