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
import 'hadith_provider.dart';
import 'hadith_search_screen.dart';
import 'hadith_toc_screen.dart';
import 'widgets/hadith_index_card.dart';
import 'widgets/hadith_section_nav.dart';

/// The Hadith destination's home screen — the Nine Books, the first step of
/// Nine Books → Chapters → Hadith Detail. Reached from the Mushaf reader's
/// own bottom nav's Hadith slot; see [ReaderDestination.hadith].
///
/// Structured like `ToolsScreen`/`FiqhScreen`: the Mushaf reader's own
/// [ReaderBottomNav] rides along here and on every screen further into the
/// Hadith feature, rather than living only on the Mushaf itself — see
/// [onSwitchDestination].
///
/// Every level opens as a list to choose from — a book opens its Fahras,
/// never a saved reading position: Book → Kitab list → Baab list (where
/// sunnah.com has Baabs) → hadith list → Hadith Detail. Resuming a saved
/// place is an explicit choice made from the reader's own Sessions slot.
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

  /// Opens the Hadith feature on the Nine Books.
  static Future<void> show(
    BuildContext context, {
    required ValueChanged<ReaderDestination> onSwitchDestination,
  }) {
    return Navigator.of(context).push<void>(
      FadeThroughPageRoute(
        settings: const RouteSettings(name: routeName),
        builder: (_) => HadithScreen(onSwitchDestination: onSwitchDestination),
      ),
    );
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

  @override
  Widget build(BuildContext context) {
    final books = context.watch<HadithProvider>().books;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.commonHadith),
        actions: [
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
