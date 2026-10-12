import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../quran/presentation/widgets/reader_bottom_nav.dart';
import '../../sessions/domain/reading_session.dart';
import '../../sessions/presentation/reading_session_provider.dart';
import '../../sessions/presentation/session_kind_labels.dart';
import '../../sessions/presentation/widgets/session_list_tile.dart';
import '../../sessions/presentation/widgets/session_title_dialog.dart';
import '../data/fiqh_book_texts.dart';
import '../domain/fiqh_book.dart';
import '../domain/fiqh_level.dart';
import '../domain/fiqh_reading_position.dart';
import 'fiqh_screen.dart';
import 'fiqh_section_reader_screen.dart';
import 'widgets/fiqh_bottom_nav.dart';

/// The Fiqh books' saved reading sessions — the Fiqh counterpart of
/// `ReadingSessionsScreen` and `HadithSessionsScreen`, opened from the
/// bottom nav's Sessions slot on any Fiqh screen (see [FiqhBottomNav]).
/// Create one with +, tap one to make it active and resume it, long-press
/// or swipe to delete. Lists only Fiqh sessions, and switching here never
/// touches the Mushaf's or the Hadith reader's active session.
///
/// Tapping (or creating) a session pops this screen with it; [open] then
/// takes the reader into that book at that section.
class FiqhSessionsScreen extends StatelessWidget {
  /// See [FiqhScreen.onSwitchDestination].
  final ValueChanged<ReaderDestination> onSwitchDestination;

  const FiqhSessionsScreen({super.key, required this.onSwitchDestination});

  /// Opens the screen and, if a session was picked, resumes it: the Fiqh
  /// screens above the levels list are dropped and the section reader opens
  /// on the session's book and section.
  static Future<void> open(
    BuildContext context, {
    required ValueChanged<ReaderDestination> onSwitchDestination,
  }) async {
    final navigator = Navigator.of(context);
    final session = await navigator.push<ReadingSession>(
      MaterialPageRoute(
        builder: (_) =>
            FiqhSessionsScreen(onSwitchDestination: onSwitchDestination),
      ),
    );
    final position = session?.fiqh;
    if (position == null || !navigator.mounted) return;
    await resume(
      navigator,
      position: position,
      onSwitchDestination: onSwitchDestination,
    );
  }

  /// Takes [navigator] into [position]'s book at its section, over the Fiqh
  /// levels list.
  static Future<void> resume(
    NavigatorState navigator, {
    required FiqhReadingPosition position,
    required ValueChanged<ReaderDestination> onSwitchDestination,
  }) async {
    final FiqhBook book;
    try {
      book = await FiqhBookTexts.load(position.bookTitle);
    } catch (error) {
      debugPrint('FiqhSessionsScreen: could not open book — $error');
      if (!navigator.mounted) return;
      ScaffoldMessenger.maybeOf(navigator.context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(navigator.context.l10n.fiqhBookComingSoon)),
        );
      return;
    }
    if (!navigator.mounted || book.entries.isEmpty) return;

    navigator.popUntil(FiqhScreen.isFiqhRoot);
    unawaited(
      navigator.push(
        FiqhSectionReaderScreen.route(
          title: position.bookTitle,
          book: book,
          // The book may have changed length since the session was saved.
          initialPage: position.entryIndex.clamp(0, book.entries.length - 1),
          onSwitchDestination: onSwitchDestination,
        ),
      ),
    );
  }

  /// Where a new session starts when no Fiqh book has been read yet: the
  /// start of the curriculum's first book that has its text — the Fiqh
  /// counterpart of a new Mushaf session falling back to page 1.
  static FiqhReadingPosition get _firstBook => FiqhReadingPosition(
    bookTitle: FiqhLevel.all
        .expand((level) => level.books)
        .firstWhere(FiqhBookTexts.hasText),
    entryIndex: 0,
  );

  /// A new session starts where Fiqh reading is now — the active Fiqh
  /// session's position, which the section reader keeps current — or at
  /// [_firstBook] before any has been read.
  Future<void> _create(BuildContext context) async {
    final provider = context.read<ReadingSessionProvider>();
    final position = provider.activeFiqhSession?.fiqh ?? _firstBook;
    final title = await SessionTitleDialog.show(
      context,
      actionLabel: context.l10n.commonCreate,
      kind: SessionKind.fiqh,
    );
    if (title == null || !context.mounted) return;
    final created = await provider.createFiqh(title: title, position: position);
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
    return Scaffold(
      appBar: AppBar(
        title: Text(SessionKind.fiqh.screenTitle(context.l10n)),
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
                final sessions = provider.sessions
                    .where((session) => session.isFiqh)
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
                      key: ValueKey(session.id),
                      session: session,
                      surah: null,
                      onTap: () => _resume(context, session),
                      onDelete: () => _delete(context, session),
                    );
                  },
                );
              },
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: FiqhBottomNav(
                selected: ReaderDestination.sessions,
                onSwitchDestination: onSwitchDestination,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
