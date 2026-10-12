import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../quran/presentation/widgets/reader_bottom_nav.dart';
import '../domain/hadith.dart';
import '../domain/hadith_baab.dart';
import '../domain/hadith_book.dart';
import '../domain/hadith_chapter.dart';
import 'hadith_list_screen.dart';
import 'hadith_provider.dart';
import 'hadith_takhrij.dart';
import 'widgets/hadith_index_card.dart';
import 'widgets/hadith_section_nav.dart';

/// [chapter]'s Baabs (أبواب) — the step between a Kitab and its hadith list
/// in Book → Chapter → Baab → Hadith List → Hadith Detail.
///
/// Only Kitabs sunnah.com gives Baab headings reach this screen; the rest go
/// straight to their hadith list — see [openChapter]. Baabs are listed
/// exactly as sunnah.com heads them, including al-Bukhari's heading-only
/// Baabs (a title and tarjama with no hadith under it), shown but not
/// tappable. Hadith sunnah.com places before a Kitab's first Baab heading
/// get a leading row of their own, so none is unreachable.
class HadithBaabListScreen extends StatelessWidget {
  final HadithBook book;
  final HadithChapter chapter;
  final List<HadithBaab> baabs;

  /// Threaded through from whichever screen opened this one — see
  /// `HadithScreen`.
  final ValueChanged<ReaderDestination> onSwitchDestination;

  const HadithBaabListScreen({
    super.key,
    required this.book,
    required this.chapter,
    required this.baabs,
    required this.onSwitchDestination,
  });

  /// Opens [chapter]: its Baab list when sunnah.com gives it Baabs,
  /// otherwise its hadith list directly (Malik, Ahmad, Darimi).
  static Future<void> openChapter(
    BuildContext context, {
    required HadithBook book,
    required HadithChapter chapter,
    required ValueChanged<ReaderDestination> onSwitchDestination,
  }) async {
    final baabs = await context.read<HadithProvider>().baabsFor(chapter);
    if (!context.mounted) return;
    if (baabs.isEmpty) {
      return HadithListScreen.show(
        context,
        book: book,
        chapter: chapter,
        onSwitchDestination: onSwitchDestination,
      );
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => HadithBaabListScreen(
          book: book,
          chapter: chapter,
          baabs: baabs,
          onSwitchDestination: onSwitchDestination,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          hadithChapterHeading(chapter),
          // Arabic content, so right-to-left whatever the app bar's own
          // direction.
          textDirection: TextDirection.rtl,
        ),
      ),
      // The app nav rides along here as on every Hadith screen short of
      // the reader — see `HadithScreen`.
      // Only the body is pinned right-to-left, for its Arabic text: the
      // app bar is localized chrome and reads in the interface language's
      // own direction, like every other screen's.
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: SheetBody(
          child: Stack(
            children: [
              FutureBuilder<List<Hadith>>(
                future: context.read<HadithProvider>().hadithsFor(chapter),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const LoadingView();
                  final counts = <int?, int>{};
                  for (final hadith in snapshot.data!) {
                    counts[hadith.baabId] = (counts[hadith.baabId] ?? 0) + 1;
                  }
                  final leadIn = counts[null] ?? 0;
                  final groups = groupRepeatedBaabs(baabs);
                  return ListView.separated(
                    // Same card layout as the Fahras (HadithTocScreen).
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.xl,
                      AppSpacing.sm,
                      AppSpacing.xl,
                      AppSpacing.sm + ReaderBottomNav.heightOf(context),
                    ),
                    itemCount: groups.length + (leadIn > 0 ? 1 : 0),
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.md),
                    itemBuilder: (context, index) {
                      if (leadIn > 0 && index == 0) {
                        return HadithIndexCard(
                          title: context.l10n.hadithBeforeFirstBaab,
                          onTap: () => HadithListScreen.show(
                            context,
                            book: book,
                            chapter: chapter,
                            beforeFirstBaab: true,
                            onSwitchDestination: onSwitchDestination,
                          ),
                        );
                      }
                      final group = groups[index - (leadIn > 0 ? 1 : 0)];
                      final baab = group.first;
                      final count = group.fold<int>(
                        0,
                        (sum, b) => sum + (counts[b.id] ?? 0),
                      );
                      return HadithIndexCard(
                        title: hadithBaabHeading(baab),
                        // A heading-only Baab (al-Bukhari's tarjama-only
                        // titles) is shown, muted, with nowhere to go.
                        subtitle: count == 0
                            ? context.l10n.hadithBaabHeadingOnly
                            : null,
                        onTap: count == 0
                            ? null
                            : () => HadithListScreen.show(
                                context,
                                book: book,
                                chapter: chapter,
                                baab: baab,
                                mergedBaabs: group.skip(1).toList(),
                                onSwitchDestination: onSwitchDestination,
                              ),
                      );
                    },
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

/// [baabs] (one Kitab's, in page order) folded so each Baab shows once:
/// an untitled Baab ([HadithBaab.isUntitled] — al-Bukhari's "باب بلا
/// ترجمة", the ones the reader shows as "تابع باب …") joins the titled Baab
/// before it, whatever its number; so does a back-to-back heading with the
/// same number and the same Arabic title.
///
/// sunnah.com splits some Baabs into several headings — Kitab 1 of Sahih
/// al-Bukhari has "باب 1: باب كَيْفَ كَانَ بَدْءُ الْوَحْيِ" followed by five
/// untitled Baabs continuing it — which as separate cards read as the same
/// Baab repeated. Grouped, the Baab shows once, under its titled heading,
/// and opens all its hadith. A title genuinely reused under another number
/// ("باب مِنْهُ") keeps its own card, and an untitled Baab before a Kitab's
/// first titled one has nothing to join, so it stays on its own. The data
/// itself is untouched: each group keeps its Baabs' own ids.
List<List<HadithBaab>> groupRepeatedBaabs(List<HadithBaab> baabs) {
  final groups = <List<HadithBaab>>[];
  for (final baab in baabs) {
    final last = groups.isEmpty ? null : groups.last.first;
    final continues =
        last != null &&
        (baab.isUntitled ||
            (last.baabNumber == baab.baabNumber &&
                last.titleAr?.trim() == baab.titleAr?.trim()));
    if (continues) {
      groups.last.add(baab);
    } else {
      groups.add([baab]);
    }
  }
  return groups;
}
