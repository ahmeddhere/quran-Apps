import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_transitions.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../quran/presentation/widgets/reader_bottom_nav.dart';
import '../domain/hadith_book.dart';
import 'hadith_baab_list_screen.dart';
import 'hadith_page.dart';
import 'hadith_provider.dart';
import 'hadith_search_screen.dart';
import 'hadith_toc_screen.dart';
import 'widgets/hadith_index_card.dart';
import 'widgets/hadith_section_nav.dart';

/// Counts a Nine Books route into [HadithScreen.isOnStack] for as long as
/// its page is mounted — which is as long as the route is on the stack.
class _HadithRootMarker extends StatefulWidget {
  final Widget child;

  const _HadithRootMarker({required this.child});

  @override
  State<_HadithRootMarker> createState() => _HadithRootMarkerState();
}

class _HadithRootMarkerState extends State<_HadithRootMarker> {
  @override
  void initState() {
    super.initState();
    HadithScreen._onStack++;
  }

  @override
  void dispose() {
    HadithScreen._onStack--;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The Hadith destination's home screen — the Nine Books, the first step of
/// Nine Books → Chapters → Hadith Detail. Reached from the Mushaf reader's
/// own bottom nav's Hadith slot; see [ReaderDestination.hadith].
///
/// Structured like `ToolsScreen`/`FiqhScreen`: the Mushaf reader's own
/// [ReaderBottomNav] rides along here and on every screen further into the
/// Hadith feature, rather than living only on the Mushaf itself — see
/// [onSwitchDestination].
///
/// Every level opens as a list to choose from — a book opens its Fahras:
/// Book → Kitab list → Baab list (where sunnah.com has Baabs) → hadith list
/// → Hadith Detail. Entering the tab itself ([open]) resumes the hadith last
/// read on top of this screen; the app bar's "start from the beginning"
/// forgets it.
class HadithScreen extends StatelessWidget {
  /// The name every `HadithScreen` route carries, so a nested Hadith screen
  /// can `popUntil` back to it.
  static const routeName = '/hadith';

  /// How to leave the Hadith feature entirely and switch to a different
  /// Mushaf-reader destination — passed straight through to every screen
  /// that can lead to the reader, which is what actually shows the nav bar
  /// this fires from.
  final ValueChanged<ReaderDestination> onSwitchDestination;

  const HadithScreen({super.key, required this.onSwitchDestination});

  /// How many Nine Books routes are on the stack — counted by
  /// [_HadithRootMarker] as long as each one's page stays mounted.
  static int _onStack = 0;

  /// Whether a Nine Books route lies somewhere below, for a nested Hadith
  /// screen to `popUntil` back to. False when the reader was opened from
  /// outside the feature (the daily reminder card on Maktabadda), where
  /// popping until [routeName] would pop every route and leave a blank screen.
  static bool get isOnStack => _onStack > 0;

  static Route<void> _route(
    ValueChanged<ReaderDestination> onSwitchDestination,
  ) => FadeThroughPageRoute(
    settings: const RouteSettings(name: routeName),
    builder: (_) => _HadithRootMarker(
      child: HadithScreen(onSwitchDestination: onSwitchDestination),
    ),
  );

  /// Opens the Hadith feature on the Nine Books.
  static Future<void> show(
    BuildContext context, {
    required ValueChanged<ReaderDestination> onSwitchDestination,
  }) {
    return Navigator.of(context).push<void>(_route(onSwitchDestination));
  }

  /// Opens the Hadith tab where the reader left it: on the hadith last read
  /// — in its book, Kitab and Baab, with no list to pick through again —
  /// and with the Nine Books beneath it, so Back and Home still lead there.
  /// With nothing read yet (the first launch, or after "start from the
  /// beginning") it opens on the Nine Books: Book → Kitab → Baab → Hadith.
  ///
  /// What the Mushaf's Hadith slot calls each time the tab is entered —
  /// switching to another tab and back, or restarting the app, reopens the
  /// same hadith (see `HadithProvider.updateLastPosition`).
  static Future<void> open(
    BuildContext context, {
    required ValueChanged<ReaderDestination> onSwitchDestination,
  }) async {
    final navigator = Navigator.of(context);
    final target = await context.read<HadithProvider>().resumeTarget();
    if (!navigator.mounted) return;
    unawaited(navigator.push<void>(_route(onSwitchDestination)));
    if (target == null) return;
    final (book, hadith) = target;
    unawaited(
      HadithPage.show(
        navigator.context,
        book: book,
        initialHadithId: hadith.id,
        onSwitchDestination: onSwitchDestination,
      ),
    );
  }

  /// Puts the Nine Books in place of the top route — for a reader entered
  /// from outside the feature, whose Home has no Nine Books to go back to.
  /// Back from them then returns to wherever the reader was opened from.
  static Future<void> showInPlaceOf(
    BuildContext context, {
    required ValueChanged<ReaderDestination> onSwitchDestination,
  }) {
    return Navigator.of(
      context,
    ).pushReplacement<void, void>(_route(onSwitchDestination));
  }

  /// Opens [book]'s Fahras (Kitab list); picking a Kitab continues to its
  /// Baab list, or its hadith list when it has no Baabs.
  Future<void> _openBook(BuildContext context, HadithBook book) {
    return HadithTocScreen.show(
      context,
      book: book,
      onSwitchDestination: onSwitchDestination,
      onSelected: (chapter) => HadithBaabListScreen.openChapter(
        context,
        book: book,
        chapter: chapter,
        onSwitchDestination: onSwitchDestination,
      ),
    );
  }

  /// "Start from the beginning", after the reader confirms: forgets the
  /// last hadith read, so the tab opens on the Nine Books until another is.
  Future<void> _startOver(BuildContext context) async {
    final provider = context.read<HadithProvider>();
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.hadithStartOver),
        content: Text(l10n.hadithStartOverMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: const Key('hadith-start-over-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.hadithStartOverConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await provider.clearLastPosition();
    messenger?.showSnackBar(SnackBar(content: Text(l10n.hadithStartOverDone)));
  }

  @override
  Widget build(BuildContext context) {
    final books = context.watch<HadithProvider>().books;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.commonHadith),
        actions: [
          // The one way to reset where the tab reopens: everything else —
          // leaving, switching tabs, restarting — keeps the last hadith.
          IconButton(
            key: const Key('hadith-start-over'),
            icon: const Icon(FlutterRemix.restart_line),
            tooltip: context.l10n.hadithStartOver,
            onPressed: () => unawaited(_startOver(context)),
          ),
          IconButton(
            icon: const Icon(FlutterRemix.search_line),
            tooltip: context.l10n.commonSearch,
            onPressed: () => HadithSearchScreen.show(
              context,
              onSwitchDestination: onSwitchDestination,
            ),
          ),
        ],
      ),
      // Only the body is pinned right-to-left, for its Arabic text: the
      // app bar is localized chrome and reads in the interface language's
      // own direction, like every other screen's.
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: SheetBody(
          child: Stack(
            children: [
              ListView.separated(
                // Same rounded cards as the Fahras (HadithTocScreen).
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.sm,
                  AppSpacing.xl,
                  AppSpacing.sm + ReaderBottomNav.heightOf(context),
                ),
                itemCount: books.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.md),
                itemBuilder: (context, index) {
                  final book = books[index];
                  return HadithIndexCard(
                    title: book.nameAr,
                    onTap: () => unawaited(_openBook(context, book)),
                  );
                },
              ),
              Align(
                alignment: Alignment.bottomCenter,
                // ReaderBottomNav pins its own direction — see its doc comment.
                child: HadithSectionNav(
                  onSwitchDestination: onSwitchDestination,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
