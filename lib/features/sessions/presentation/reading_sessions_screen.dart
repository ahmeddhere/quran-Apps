import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_transitions.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../bookmarks/domain/page_bookmark_factory.dart';
import '../../quran/domain/quran_metadata_repository.dart';
import '../../quran/presentation/widgets/reader_bottom_nav.dart';
import '../../settings/domain/scrolling_mode.dart';
import '../domain/reading_session.dart';
import 'reading_session_provider.dart';
import 'session_kind_labels.dart';
import 'widgets/session_list_tile.dart';
import 'widgets/session_title_dialog.dart';

/// The reader's saved reading sessions, opened from the bottom nav's Sessions
/// destination.
///
/// Tapping a session makes it active and pops this screen with it, so the
/// reader that pushed this screen turns to its saved position — the same
/// "pop with what the reader should do" contract [BookmarksScreen] and
/// [QuranSearchScreen] use, so the reader stays one screen rather than
/// stacking a second copy of itself on top.
class ReadingSessionsScreen extends StatelessWidget {
  /// Tapping a destination on the glass bottom nav other than Sessions
  /// itself — see [ReaderBottomNav] for why the bar rides along onto every
  /// screen it can lead to rather than only living on the Mushaf itself.
  final ValueChanged<ReaderDestination> onSwitchDestination;

  const ReadingSessionsScreen({super.key, required this.onSwitchDestination});

  /// Opens the screen and resolves to the session the reader should resume,
  /// or null if it was dismissed without choosing one.
  static Future<ReadingSession?> show(
    BuildContext context, {
    required ValueChanged<ReaderDestination> onSwitchDestination,
  }) {
    return Navigator.of(context).push<ReadingSession>(
      FadeThroughPageRoute(
        builder: (_) =>
            ReadingSessionsScreen(onSwitchDestination: onSwitchDestination),
      ),
    );
  }

  /// The dialog's Cancel and its blank-submit both resolve to null — the
  /// field itself defaults an empty title to "Session N" — so a plain Cancel
  /// is told apart by simply not reaching this method: [SessionTitleDialog]
  /// only pops a non-null value on Create, whatever the field held.
  Future<void> _create(BuildContext context) async {
    final provider = context.read<ReadingSessionProvider>();
    final active = provider.activeSession;
    final title = await SessionTitleDialog.show(
      context,
      actionLabel: context.l10n.commonCreate,
      kind: SessionKind.mushaf,
    );
    if (title == null || !context.mounted) return;

    // Seeds the new session at the active session's own position — "wherever
    // the user opens it" per the feature's spec, which for a reader who
    // already has a session open is exactly where they are now rather than
    // always Al-Fatiha 1:1.
    final created = await provider.create(
      title: title,
      page: active?.lastPage ?? 1,
      surah: active?.lastSurah ?? 1,
      ayah: active?.lastAyah ?? 1,
      readingMode: active?.readingMode ?? ScrollingMode.juz,
    );
    if (!context.mounted) return;
    Navigator.of(context).pop(created);
  }

  Future<void> _delete(BuildContext context, ReadingSession session) async {
    await context.read<ReadingSessionProvider>().delete(session.id);
  }

  Future<void> _resume(BuildContext context, ReadingSession session) async {
    await context.read<ReadingSessionProvider>().activate(session.id);
    if (!context.mounted) return;
    Navigator.of(context).pop(
      context.read<ReadingSessionProvider>().sessionFor(session.id) ?? session,
    );
  }

  @override
  Widget build(BuildContext context) {
    final metadata = context.read<QuranMetadataRepository>();

    return Scaffold(
      appBar: AppBar(
        title: Text(SessionKind.mushaf.screenTitle(context.l10n)),
        actions: [
          IconButton(
            icon: const Icon(FlutterRemix.add_line, size: AppIconSize.appBar),
            tooltip: context.l10n.commonNewSession,
            onPressed: () => _create(context),
          ),
        ],
      ),
      body: SheetBody(
        child: Stack(
          children: [
            Consumer<ReadingSessionProvider>(
              builder: (context, provider, _) {
                // Mushaf sessions only — Hadith and Fiqh ones are listed from
                // their own sections (`HadithSessionsScreen`, `FiqhSessionsScreen`).
                final sessions = provider.sessions
                    .where((session) => session.isMushaf)
                    .toList();
                if (sessions.isEmpty) {
                  return EmptyState(
                    icon: FlutterRemix.book_mark_line,
                    title: context.l10n.commonNoReadingSessions,
                    subtitle: context.l10n.commonNoReadingSessionsHint,
                  );
                }

                return ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.xl,
                    AppSpacing.lg,
                    AppSpacing.xl,
                    AppSpacing.lg + ReaderBottomNav.heightOf(context),
                  ),
                  itemCount: sessions.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    final session = sessions[index];
                    return SessionListTile(
                      session: session,
                      surah: PageBookmarkFactory.surahFor(
                        session.lastSurah,
                        metadata,
                      ),
                      onTap: () => _resume(context, session),
                      onDelete: () => _delete(context, session),
                    );
                  },
                );
              },
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: ReaderBottomNav(
                visible: true,
                selected: ReaderDestination.sessions,
                onSelected: (destination) {
                  if (destination == ReaderDestination.sessions) return;
                  if (destination == ReaderDestination.quran) {
                    Navigator.of(context).pop();
                    return;
                  }
                  onSwitchDestination(destination);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
