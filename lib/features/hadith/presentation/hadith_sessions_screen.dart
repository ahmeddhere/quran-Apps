import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../sessions/domain/reading_session.dart';
import '../../sessions/presentation/reading_session_provider.dart';
import '../../sessions/presentation/session_kind_labels.dart';
import '../../sessions/presentation/widgets/session_list_tile.dart';
import '../../sessions/presentation/widgets/session_title_dialog.dart';
import '../domain/hadith.dart';
import '../domain/hadith_reading_position.dart';
import 'hadith_provider.dart';
import 'widgets/hadith_bottom_nav.dart';

/// The Hadith reader's saved reading sessions, opened from its bottom bar's
/// Sessions slot — the Hadith counterpart of `ReadingSessionsScreen`, and
/// deliberately the same screen in every way that matters: create one with
/// +, tap one to make it active and resume it, long-press to rename, swipe
/// to delete. Both lists live in [ReadingSessionProvider]; this one shows
/// only the Hadith sessions, and switching here never touches the Mushaf's
/// active session.
///
/// Tapping (or creating) a session pops this screen with it, and the reader
/// that pushed this screen turns to its hadith — the same "pop with what the
/// reader should do" contract the Mushaf's Sessions screen has.
class HadithSessionsScreen extends StatelessWidget {
  /// Where the reader is now — what a new session starts at, the same way a
  /// new Mushaf session starts where the Mushaf reader is. Null when opened
  /// from outside the reader: a new session then starts at the active Hadith
  /// session's place, or the first collection's first hadith.
  final HadithReadingPosition? current;

  /// The reader's own `HadithBottomNav`, floated over the foot of the
  /// screen so it stays put while this screen is open — see
  /// `HadithTocScreen.bottomNav`.
  final Widget? bottomNav;

  const HadithSessionsScreen({super.key, this.current, this.bottomNav});

  /// Opens the screen and resolves to the session the reader should resume,
  /// or null if it was dismissed without choosing one.
  static Future<ReadingSession?> show(
    BuildContext context, {
    HadithReadingPosition? current,
    Widget? bottomNav,
  }) {
    return Navigator.of(context).push<ReadingSession>(
      MaterialPageRoute(
        builder: (_) =>
            HadithSessionsScreen(current: current, bottomNav: bottomNav),
      ),
    );
  }

  /// Where a new session starts when there is no [current]: the active
  /// Hadith session's place, else the first collection's first hadith — the
  /// Hadith counterpart of a new Mushaf session falling back to page 1.
  static Future<HadithReadingPosition?> _fallbackStart(
    BuildContext context,
  ) async {
    final active = context
        .read<ReadingSessionProvider>()
        .activeHadithSession
        ?.hadith;
    if (active != null) return active;
    final hadiths = context.read<HadithProvider>();
    final book = hadiths.books.firstOrNull;
    if (book == null) return null;
    final first = (await hadiths.hadithsForBook(book)).firstOrNull;
    if (first == null) return null;
    return HadithReadingPosition(
      bookId: first.bookId,
      chapterId: first.chapterId,
      hadithId: first.id,
      hadithKey: first.hadithKey,
    );
  }

  Future<void> _create(BuildContext context) async {
    final title = await SessionTitleDialog.show(
      context,
      actionLabel: context.l10n.commonCreate,
      kind: SessionKind.hadith,
    );
    if (title == null || !context.mounted) return;
    final position = current ?? await _fallbackStart(context);
    if (position == null || !context.mounted) return;
    final created = await context.read<ReadingSessionProvider>().createHadith(
      title: title,
      position: position,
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
    final bottomNav = this.bottomNav;
    final list = _list(
      bottomNav == null ? 0 : HadithBottomNav.heightOf(context),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(SessionKind.hadith.screenTitle(context.l10n)),
        actions: [
          IconButton(
            icon: const Icon(FlutterRemix.add_line, size: AppIconSize.appBar),
            tooltip: context.l10n.commonNewSession,
            onPressed: () => _create(context),
          ),
        ],
      ),
      body: SheetBody(
        child: bottomNav == null
            ? list
            : Stack(
                children: [
                  list,
                  Align(
                    alignment: Alignment.bottomCenter,
                    // Drawn under RTL like the reader's own, so الرئيسية keeps
                    // its place on the right.
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: bottomNav,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _list(double bottomPadding) {
    return Consumer<ReadingSessionProvider>(
      builder: (context, provider, _) {
        final sessions = provider.sessions
            .where((session) => session.isHadith)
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
            AppSpacing.lg + bottomPadding,
          ),
          itemCount: sessions.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (context, index) {
            final session = sessions[index];
            return _HadithSessionTile(
              key: ValueKey(session.id),
              session: session,
              onTap: () => _resume(context, session),
              onDelete: () => _delete(context, session),
            );
          },
        );
      },
    );
  }
}

/// A Hadith session's row: [SessionListTile] once its hadith has been looked
/// up for a label. Stateful only to hold that lookup, so a list rebuild
/// doesn't re-query it — it is redone only when the session moves on.
class _HadithSessionTile extends StatefulWidget {
  final ReadingSession session;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _HadithSessionTile({
    super.key,
    required this.session,
    required this.onTap,
    required this.onDelete,
  });

  @override
  State<_HadithSessionTile> createState() => _HadithSessionTileState();
}

class _HadithSessionTileState extends State<_HadithSessionTile> {
  late Future<Hadith?> _hadith;

  @override
  void initState() {
    super.initState();
    _hadith = _lookUp();
  }

  @override
  void didUpdateWidget(_HadithSessionTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.hadith != widget.session.hadith) _hadith = _lookUp();
  }

  Future<Hadith?> _lookUp() =>
      context.read<HadithProvider>().getHadith(widget.session.hadith!.hadithId);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Hadith?>(
      future: _hadith,
      builder: (context, snapshot) {
        final hadith = snapshot.data;
        // Its collection and number, e.g. "Sahih al-Bukhari 2" — where a
        // Mushaf session shows its surah and ayah.
        final label = switch (snapshot.connectionState) {
          ConnectionState.done when hadith == null =>
            context.l10n.sessionsHadithUnavailable,
          ConnectionState.done => hadith!.reference,
          _ => null,
        };
        return SessionListTile(
          session: widget.session,
          surah: null,
          hadithLabel: label,
          onTap: widget.onTap,
          onDelete: widget.onDelete,
        );
      },
    );
  }
}
