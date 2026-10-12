import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:quran_app/core/constants/mushaf.dart';
import 'package:quran_app/features/sessions/domain/reading_session.dart';
import 'package:quran_app/features/sessions/presentation/reading_session_provider.dart';
import 'package:quran_app/features/settings/data/app_settings.dart';
import 'package:quran_app/features/settings/domain/scrolling_mode.dart';

import 'fake_reading_session_repository.dart';

/// The extra providers `QuranReaderScreen` needs beyond what a given test's own
/// tree supplies. Kept as a helper so the many reader tests that spread it do
/// not each have to know exactly which providers the screen depends on.
///
/// Named for the since-removed Memorization Mode; the name is only kept to
/// avoid touching every call site and can be renamed in a follow-up.
List<SingleChildWidget> readerScreenProviders(AppSettings appSettings) => [
  Provider<AppSettings>.value(value: appSettings),
  // The reader reads and writes the active session's position on every page
  // change; an in-memory fake stands in for the real sqflite-backed one, the
  // same reason [readerScreenProviders]'s other fakes exist.
  ChangeNotifierProvider(
    create: (_) => ReadingSessionProvider(
      FakeReadingSessionRepository(),
      initialSessions: [_defaultTestSession()],
    ),
  ),
];

ReadingSession _defaultTestSession() {
  final now = DateTime.now();
  return ReadingSession(
    id: 'test-session',
    title: 'My Reading',
    lastSurah: 1,
    lastAyah: 1,
    lastPage: Mushaf.firstPage,
    readingMode: ScrollingMode.juz,
    createdAt: now,
    lastReadAt: now,
    isActive: true,
  );
}
