import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../../../l10n/l10n.dart';
import '../../fiqh/domain/fiqh_reading_position.dart';
import '../../hadith/domain/hadith_reading_position.dart';
import '../../settings/domain/scrolling_mode.dart';
import '../domain/reading_session.dart';
import '../domain/reading_session_repository.dart';

/// Exposes the reader's saved sessions to the UI and keeps them in sync with
/// storage, including the active session's position as the reader turns
/// pages.
///
/// Seeded with [initialSessions] read during startup — see `AppDependencies`,
/// which also guarantees the list is never empty: a device with none yet gets
/// a default "My Reading" session created before the first frame.
///
/// Every mutation is applied to the in-memory list first and persisted after,
/// the same optimistic-then-rollback shape as `BookmarkProvider`. Position
/// updates additionally debounce their write — see [updatePosition] — the
/// same reason `ReadingProgressProvider` does.
///
/// Hadith sessions ([ReadingSession.isHadith]) live in the same list and work
/// the same way — created, switched, renamed and deleted with the same
/// methods — but the Hadith reader has its own active session
/// ([activeHadithSession]), kept up to date by [updateHadithPosition]. Fiqh
/// sessions ([ReadingSession.isFiqh]) are the same again for the Fiqh books
/// — [activeFiqhSession], [updateFiqhPosition]. Switching one reader's
/// session never touches another's.
class ReadingSessionProvider extends ChangeNotifier {
  static const Duration _writeDelay = Duration(milliseconds: 400);
  static final Random _random = Random();

  final ReadingSessionRepository _repository;

  ReadingSessionProvider(
    this._repository, {
    required List<ReadingSession> initialSessions,
  }) : _sessions = _sorted(initialSessions);

  List<ReadingSession> _sessions;
  Timer? _debounce;

  /// Builds the message for the last write that failed, in whatever
  /// language the UI reading it is in; null when nothing has failed.
  String Function(AppLocalizations l10n)? _error;

  /// The id of the Hadith or Fiqh session [_updateAuxPosition] moved whose
  /// save is still waiting out its debounce — what [_commitPending] flushes.
  /// One timer per kind, kept apart from the Mushaf's own [_debounce], so
  /// reading one never cancels another's pending write.
  final Map<SessionKind, Timer> _auxDebounce = {};
  final Map<SessionKind, String> _pendingIds = {};
  bool _disposed = false;

  /// Saved sessions, most recently read first.
  List<ReadingSession> get sessions => List.unmodifiable(_sessions);

  /// The one session currently "in progress" in the reader, or null if none
  /// has ever been activated (a state only reachable before startup's
  /// default session is created).
  ReadingSession? get activeSession => activeOf(SessionKind.mushaf);

  /// The Hadith reader's own session in progress — the [activeSession] of
  /// the Hadith sessions. Null until the Hadith reader has first been used.
  ReadingSession? get activeHadithSession => activeOf(SessionKind.hadith);

  /// The Fiqh books' own session in progress. Null until a Fiqh book has
  /// first been read.
  ReadingSession? get activeFiqhSession => activeOf(SessionKind.fiqh);

  ReadingSession? activeOf(SessionKind kind) {
    for (final session in _sessions) {
      if (session.isActive && session.kind == kind) return session;
    }
    return null;
  }

  /// Set when a write failed and the change was rolled back. The UI shows it
  /// once and calls [clearError].
  String? errorMessage(AppLocalizations l10n) => _error?.call(l10n);

  ReadingSession? sessionFor(String id) {
    for (final session in _sessions) {
      if (session.id == id) return session;
    }
    return null;
  }

  /// Creates a session at the given position and makes it active, leaving
  /// whichever session was active before at whatever position it was last
  /// saved on.
  Future<ReadingSession> create({
    String? title,
    required int page,
    required int surah,
    required int ayah,
    required ScrollingMode readingMode,
  }) async {
    final now = DateTime.now();
    return _createActive(
      ReadingSession(
        id: _newId(),
        title: _titleOrDefault(title, SessionKind.mushaf),
        lastSurah: surah,
        lastAyah: ayah,
        lastPage: page,
        readingMode: readingMode,
        createdAt: now,
        lastReadAt: now,
        isActive: true,
      ),
    );
  }

  /// [create] for the Hadith reader: a session at [position], made the
  /// active Hadith session. The Mushaf's active session is left alone.
  Future<ReadingSession> createHadith({
    String? title,
    required HadithReadingPosition position,
  }) {
    return _createActive(
      _newAuxSession(
        _titleOrDefault(title, SessionKind.hadith),
        hadith: position,
      ),
    );
  }

  /// [create] for the Fiqh books: a session at [position], made the active
  /// Fiqh session. The other readers' active sessions are left alone.
  Future<ReadingSession> createFiqh({
    String? title,
    required FiqhReadingPosition position,
  }) {
    return _createActive(
      _newAuxSession(_titleOrDefault(title, SessionKind.fiqh), fiqh: position),
    );
  }

  Future<ReadingSession> _createActive(ReadingSession session) async {
    final previous = _snapshot();
    _apply([session, ..._deactivated(_sessions, session.kind)]);

    await _persist(
      () async {
        await _repository.saveSession(session);
        final activated = await _repository.activate(session.id);
        if (activated != null) _apply(_replacing(activated));
      },
      onFailure: previous,
      message: (l10n) => l10n.sessionCreateFailed,
    );

    return sessionFor(session.id) ?? session;
  }

  /// Makes [id] the active session of its kind — a Hadith session replaces
  /// only the active Hadith session, a Fiqh one only Fiqh's, a Mushaf one
  /// only the Mushaf's.
  Future<void> activate(String id) async {
    final session = sessionFor(id);
    if (session == null || session.isActive) return;
    final previous = _snapshot();
    _apply(_withActivated(session));

    await _persist(
      () async {
        final activated = await _repository.activate(id);
        if (activated != null) _apply(_replacing(activated));
      },
      onFailure: previous,
      message: (l10n) => l10n.sessionSwitchFailed,
    );
  }

  Future<void> rename(String id, String title) async {
    final session = sessionFor(id);
    final trimmed = title.trim();
    if (session == null || trimmed.isEmpty || trimmed == session.title) {
      return;
    }

    final previous = _snapshot();
    final renamed = session.copyWith(title: trimmed);
    _apply(_replacing(renamed));

    await _persist(
      () async {
        final saved = await _repository.saveSession(renamed);
        _apply(_replacing(saved));
      },
      onFailure: previous,
      message: (l10n) => l10n.sessionRenameFailed,
    );
  }

  Future<void> delete(String id) async {
    final session = sessionFor(id);
    if (session == null) return;
    final previous = _snapshot();
    final wasActive = session.isActive;
    _apply(_sessions.where((s) => s.id != id));

    await _persist(
      () async {
        await _repository.deleteSession(id);
        // Somebody has to hold the position now — the most recently read
        // survivor of the same kind picks it up, the same way an explicit
        // switch would.
        final successor = _sessions
            .where((s) => s.kind == session.kind)
            .firstOrNull;
        if (wasActive && successor != null) {
          final activated = await _repository.activate(successor.id);
          if (activated != null) _apply(_replacing(activated));
        }
      },
      onFailure: previous,
      message: (l10n) => l10n.sessionDeleteFailed,
    );
  }

  /// Debounced auto-save of the active session's position — called on every
  /// page/ayah change in the reader. Applied to the in-memory list
  /// immediately, so a session switch away and back sees it without waiting
  /// on the write; persisted after a short pause so a fast series of page
  /// turns produces one write instead of many.
  void updatePosition({
    required int page,
    required int surah,
    required int ayah,
  }) {
    final active = activeSession;
    if (active == null) return;
    if (active.lastPage == page &&
        active.lastSurah == surah &&
        active.lastAyah == ayah) {
      return;
    }

    final updated = active.copyWith(
      lastPage: page,
      lastSurah: surah,
      lastAyah: ayah,
      lastReadAt: DateTime.now(),
    );
    _apply(_replacing(updated));

    _debounce?.cancel();
    _debounce = Timer(
      _writeDelay,
      () => unawaited(_repository.saveSession(updated)),
    );
  }

  /// Persists the active session's position immediately — called when the
  /// reader screen closes, so an app killed right after never loses more
  /// than the reader itself already lost.
  Future<void> commitPosition({
    required int page,
    required int surah,
    required int ayah,
  }) async {
    final active = activeSession;
    if (active == null) return;
    _debounce?.cancel();
    final updated = active.copyWith(
      lastPage: page,
      lastSurah: surah,
      lastAyah: ayah,
      lastReadAt: DateTime.now(),
    );
    _sessions = _sorted(_replacing(updated));
    _notifyOutsideFrameLock();
    await _repository.saveSession(updated);
  }

  /// [notifyListeners], but never while the widget tree is locked.
  ///
  /// [commitPosition] is called from the reader's `dispose`, which runs while
  /// the framework is finalizing the tree mid-frame — notifying then asks the
  /// dependents to rebuild while that is forbidden. In that phase the list is
  /// already updated and the notification waits for the same frame's
  /// post-frame callbacks, once the tree is unlocked again.
  void _notifyOutsideFrameLock() {
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      notifyListeners();
      return;
    }
    scheduler.addPostFrameCallback((_) {
      if (!_disposed) notifyListeners();
    });
  }

  /// Updates the active session's reading mode without touching its
  /// position — the reader calls this when the scrolling-mode preference
  /// changes mid-session, rather than that becoming a new session.
  void updateReadingMode(ScrollingMode mode) {
    final active = activeSession;
    if (active == null || active.readingMode == mode) return;
    final updated = active.copyWith(
      readingMode: mode,
      lastReadAt: DateTime.now(),
    );
    _apply(_replacing(updated));

    _debounce?.cancel();
    _debounce = Timer(
      _writeDelay,
      () => unawaited(_repository.saveSession(updated)),
    );
  }

  /// Debounced auto-save of the Hadith reader's position into the active
  /// Hadith session — the Hadith counterpart of [updatePosition]. The first
  /// time the Hadith reader is used there is no such session yet, and a
  /// "My Reading" one is started for it, the same default the Mushaf gets
  /// at first launch (see `AppDependencies`).
  void updateHadithPosition(HadithReadingPosition position) {
    final active = activeHadithSession;
    if (active?.hadith == position) return;
    _updateAuxPosition(
      active?.copyWith(hadith: position, lastReadAt: DateTime.now()) ??
          _newAuxSession('My Reading', hadith: position),
      replacing: active != null,
    );
  }

  /// Writes the pending Hadith position now rather than after the debounce —
  /// called as the Hadith reader closes. See [_commitPending].
  Future<void> commitHadithPosition() => _commitPending(SessionKind.hadith);

  /// [updateHadithPosition] for the Fiqh section reader: debounced auto-save
  /// of the active Fiqh session's position, starting a "My Reading" one the
  /// first time a Fiqh book is read.
  void updateFiqhPosition(FiqhReadingPosition position) {
    final active = activeFiqhSession;
    if (active?.fiqh == position) return;
    _updateAuxPosition(
      active?.copyWith(fiqh: position, lastReadAt: DateTime.now()) ??
          _newAuxSession('My Reading', fiqh: position),
      replacing: active != null,
    );
  }

  /// Writes the pending Fiqh position now — called as the Fiqh reader
  /// closes. See [_commitPending].
  Future<void> commitFiqhPosition() => _commitPending(SessionKind.fiqh);

  /// Applied to the in-memory list without notifying: the Hadith reader
  /// calls this while it is still building (see `HadithPage`), and a
  /// Sessions screen underneath it would be marked dirty mid-build.
  /// Listeners hear about it when the write lands instead.
  void _updateAuxPosition(ReadingSession updated, {required bool replacing}) {
    _sessions = _sorted(
      replacing ? _replacing(updated) : [updated, ..._sessions],
    );

    final kind = updated.kind;
    _pendingIds[kind] = updated.id;
    _auxDebounce[kind]?.cancel();
    _auxDebounce[kind] = Timer(
      _writeDelay,
      () => unawaited(_commitPending(kind)),
    );
  }

  /// Saves the session as it stands *now* rather than as it stood when it
  /// moved, so a switch made in between is never undone by it. A failed
  /// write is logged and dropped rather than surfaced: the position is still
  /// correct in memory, and the next swipe tries again.
  Future<void> _commitPending(SessionKind kind) async {
    _auxDebounce.remove(kind)?.cancel();
    final pendingId = _pendingIds.remove(kind);
    final pending = pendingId == null ? null : sessionFor(pendingId);
    if (pending == null) return;
    try {
      await _repository.saveSession(pending);
    } catch (error) {
      debugPrint(
        'ReadingSessionProvider: failed to save ${kind.name} session — $error',
      );
    }
    if (!_disposed) notifyListeners();
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  // ---- internals ----------------------------------------------------------

  List<ReadingSession> _snapshot() => List.of(_sessions);

  /// [sessions] with the active flag cleared on those of one kind only.
  Iterable<ReadingSession> _deactivated(
    Iterable<ReadingSession> sessions,
    SessionKind kind,
  ) => sessions.map(
    (s) => s.isActive && s.kind == kind ? s.copyWith(isActive: false) : s,
  );

  List<ReadingSession> _withActivated(ReadingSession target) => [
    for (final session in _deactivated(_sessions, target.kind))
      if (session.id == target.id)
        session.copyWith(isActive: true, lastReadAt: DateTime.now())
      else
        session,
  ];

  String _titleOrDefault(String? title, SessionKind kind) {
    if (title != null && title.trim().isNotEmpty) return title.trim();
    final count = _sessions.where((s) => s.kind == kind).length;
    return 'Session ${count + 1}';
  }

  /// A new active Hadith or Fiqh session — exactly one of [hadith] and
  /// [fiqh] given.
  static ReadingSession _newAuxSession(
    String title, {
    HadithReadingPosition? hadith,
    FiqhReadingPosition? fiqh,
  }) {
    final now = DateTime.now();
    return ReadingSession(
      id: _newId(),
      title: title,
      // Placeholders — see [ReadingSession.hadith] and [ReadingSession.fiqh].
      lastSurah: 1,
      lastAyah: 1,
      lastPage: 1,
      readingMode: ScrollingMode.juz,
      createdAt: now,
      lastReadAt: now,
      isActive: true,
      hadith: hadith,
      fiqh: fiqh,
    );
  }

  List<ReadingSession> _replacing(ReadingSession session) => [
    for (final existing in _sessions)
      if (existing.id == session.id) session else existing,
  ];

  /// Replaces the list, re-sorts and repaints.
  void _apply(Iterable<ReadingSession> sessions) {
    _sessions = _sorted(sessions);
    notifyListeners();
  }

  /// Runs a write, rolling the in-memory list back to [onFailure] if it
  /// throws.
  Future<void> _persist(
    Future<void> Function() write, {
    required List<ReadingSession> onFailure,
    required String Function(AppLocalizations l10n) message,
  }) async {
    try {
      await write();
      if (_error != null) clearError();
    } catch (error) {
      _apply(onFailure);
      _fail(message, error);
    }
  }

  void _fail(String Function(AppLocalizations l10n) message, Object error) {
    debugPrint('ReadingSessionProvider: write failed — $error');
    _error = message;
    notifyListeners();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    for (final timer in _auxDebounce.values) {
      timer.cancel();
    }
    _disposed = true;
    super.dispose();
  }

  /// Most recently read first, ties broken by id for an order that agrees
  /// whether the list was just rebuilt from an optimistic update or from what
  /// the database returns next.
  static List<ReadingSession> _sorted(Iterable<ReadingSession> sessions) {
    return [...sessions]..sort((a, b) {
      final byTime = b.lastReadAt.compareTo(a.lastReadAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
  }

  /// A fresh id, unique for practical purposes without a uuid package: the
  /// microsecond clock plus a random salt, both base-36 for a short string.
  static String _newId() {
    final clock = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final salt = _random.nextInt(1 << 32).toRadixString(36);
    return '$clock-$salt';
  }
}
