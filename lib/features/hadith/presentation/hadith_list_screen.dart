import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../quran/presentation/widgets/reader_bottom_nav.dart';
import '../domain/hadith.dart';
import '../domain/hadith_baab.dart';
import '../domain/hadith_book.dart';
import '../domain/hadith_chapter.dart';
import 'hadith_page.dart';
import 'hadith_provider.dart';
import 'hadith_takhrij.dart';
import 'widgets/hadith_index_card.dart';
import 'widgets/hadith_section_nav.dart';

/// One chapter's hadiths — or, with [baab], one Baab's — the step before
/// Hadith Detail in Nine Books → Chapters → (Baabs →) Hadith List. Tapping a hadith opens the swipeable reader
/// (`HadithPage`) at that hadith; the reader itself still spans the whole
/// book, so swiping past the chapter's last hadith continues into the next
/// chapter exactly as it always has (see `HadithPage`'s own doc).
///
/// Always opens as the list, even on the chapter last read — the reader is
/// only ever opened by tapping a hadith here.
class HadithListScreen extends StatefulWidget {
  final HadithBook book;
  final HadithChapter chapter;

  /// Narrows the list to this Baab's hadiths (see `HadithBaabListScreen`);
  /// null lists the whole chapter.
  final HadithBaab? baab;

  /// Further Baabs listed together with [baab] — the ones the Baab list
  /// shows as a single card (see `groupRepeatedBaabs`). Their hadith follow
  /// [baab]'s, in page order; [baab] alone titles the screen.
  final List<HadithBaab> mergedBaabs;

  /// Narrows the list to the hadiths sunnah.com places before [chapter]'s
  /// first Baab heading — the Baab list's leading row. Ignored with [baab].
  final bool beforeFirstBaab;

  /// What this screen's own [ReaderBottomNav] fires, and threaded through to
  /// `HadithPage` — see `HadithScreen`.
  final ValueChanged<ReaderDestination> onSwitchDestination;

  const HadithListScreen({
    super.key,
    required this.book,
    required this.chapter,
    required this.onSwitchDestination,
    this.baab,
    this.mergedBaabs = const [],
    this.beforeFirstBaab = false,
  });

  static Future<void> show(
    BuildContext context, {
    required HadithBook book,
    required HadithChapter chapter,
    required ValueChanged<ReaderDestination> onSwitchDestination,
    HadithBaab? baab,
    List<HadithBaab> mergedBaabs = const [],
    bool beforeFirstBaab = false,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HadithListScreen(
          book: book,
          chapter: chapter,
          onSwitchDestination: onSwitchDestination,
          baab: baab,
          mergedBaabs: mergedBaabs,
          beforeFirstBaab: beforeFirstBaab,
        ),
      ),
    );
  }

  @override
  State<HadithListScreen> createState() => _HadithListScreenState();
}

class _HadithListScreenState extends State<HadithListScreen> {
  /// Held in the State rather than created in `build`, so a rebuild doesn't
  /// re-query the chapter.
  late final Future<List<Hadith>> _hadiths;

  @override
  void initState() {
    super.initState();
    final chapterHadiths = context.read<HadithProvider>().hadithsFor(
      widget.chapter,
    );
    final baab = widget.baab;
    final baabIds = {?baab?.id, for (final b in widget.mergedBaabs) b.id};
    _hadiths = baab != null
        ? chapterHadiths.then(
            (all) => all.where((h) => baabIds.contains(h.baabId)).toList(),
          )
        : widget.beforeFirstBaab
        ? chapterHadiths.then(
            (all) => all.where((h) => h.baabId == null).toList(),
          )
        : chapterHadiths;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.baab != null
              ? hadithBaabHeading(widget.baab!)
              : hadithChapterHeading(widget.chapter),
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
                future: _hadiths,
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const LoadingView();
                  }
                  final hadiths = snapshot.data!;
                  if (hadiths.isEmpty) {
                    // The bundled dataset doesn't cover every chapter yet (see
                    // the README's Hadith data pipeline section) — an honest
                    // empty state rather than a silent blank list.
                    return InterfaceDirectionality(
                      child: EmptyState(
                        icon: Icons.menu_book_outlined,
                        title: context.l10n.hadithEmptyChapterTitle,
                        subtitle: context.l10n.hadithEmptyChapterBody,
                      ),
                    );
                  }
                  return ListView.separated(
                    // Same card layout as the Fahras (HadithTocScreen).
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.xl,
                      AppSpacing.sm,
                      AppSpacing.xl,
                      AppSpacing.sm + ReaderBottomNav.heightOf(context),
                    ),
                    itemCount: hadiths.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.md),
                    itemBuilder: (context, index) {
                      final hadith = hadiths[index];
                      return HadithIndexCard(
                        title: hadithNumberLine(hadith) ?? hadith.reference,
                        subtitle: hadith.arabicText,
                        onTap: () => HadithPage.show(
                          context,
                          book: widget.book,
                          initialHadithId: hadith.id,
                          onSwitchDestination: widget.onSwitchDestination,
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
                  onSwitchDestination: widget.onSwitchDestination,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
