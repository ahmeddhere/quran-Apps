import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../domain/hadith.dart';
import '../domain/hadith_baab.dart';
import '../domain/hadith_chapter.dart';
import 'hadith_baab_list_screen.dart' show groupRepeatedBaabs;

/// One page of the Hadith reader, which reads a book the way it is printed:
/// a Baab's heading on a page of its own, then its hadith one per page.
@immutable
sealed class HadithReaderPage {
  const HadithReaderPage();
}

/// The hadith at [hadithIndex] in the book's reading-order list.
final class HadithReaderHadithPage extends HadithReaderPage {
  final int hadithIndex;

  const HadithReaderHadithPage(this.hadithIndex);
}

/// A title page, one of two kinds that never share a page: a Kitab's
/// ([opensKitab], [baabs] empty), where a new كتاب starts; or a Baab's —
/// its heading and tarjama ([baabs]: one Baab, or a titled one with the
/// untitled ones that continue it; see [groupRepeatedBaabs]).
final class HadithReaderSectionPage extends HadithReaderPage {
  final HadithChapter chapter;
  final bool opensKitab;
  final List<HadithBaab> baabs;

  /// A Baab the edition heads but places no hadith under (al-Bukhari's
  /// tarjama-only Baabs) — still given its page, as the printed book does.
  final bool headingOnly;

  /// The hadith this page leads into — the one swiping on reaches next.
  /// What the reader treats as "current" for its position while this page
  /// is up.
  final int nextHadithIndex;

  const HadithReaderSectionPage({
    required this.chapter,
    required this.opensKitab,
    required this.baabs,
    required this.headingOnly,
    required this.nextHadithIndex,
  });
}

/// A book laid out as reader pages — see [HadithReaderPages.build].
@immutable
class HadithReaderPages {
  final List<HadithReaderPage> pages;

  /// For each hadith index, the page it is on.
  final List<int> pageOfHadith;

  const HadithReaderPages._(this.pages, this.pageOfHadith);

  /// The hadith [page] shows, or — for a title page — leads into.
  int hadithIndexAt(int page) => switch (pages[page]) {
    HadithReaderHadithPage(:final hadithIndex) => hadithIndex,
    HadithReaderSectionPage(:final nextHadithIndex) => nextHadithIndex,
  };

  /// Where opening the section [hadithIndex] begins lands: the Kitab's page
  /// when this is the Kitab's first section (Kitab page → Baab page →
  /// hadith), else the section's own Baab page; a hadith that opens no
  /// section lands on its own page.
  int sectionStartPage(int hadithIndex) {
    final page = pageOfHadith[hadithIndex];
    var start = page;
    // Back over the title pages leading straight into this hadith.
    for (var p = page - 1; p >= 0; p--) {
      final entry = pages[p];
      if (entry is! HadithReaderSectionPage ||
          entry.nextHadithIndex != hadithIndex) {
        break;
      }
      if (entry.opensKitab) return p;
      if (!entry.headingOnly && start == page) start = p;
    }
    return start;
  }

  /// [hadiths] (one book, in reading order) with a title page before each
  /// new section: a Kitab's page where each Kitab starts, then a page for
  /// every Baab group (see [groupRepeatedBaabs]) before its first hadith —
  /// so a Kitab's first Baab reads Kitab page, Baab page, hadith.
  /// Heading-only Baabs get a page in
  /// their place among the others. [baabsByChapter] holds each chapter's
  /// Baabs in page order; a chapter missing from it is read as having none.
  static HadithReaderPages build({
    required List<Hadith> hadiths,
    required Map<int, HadithChapter> chaptersById,
    required Map<int, List<HadithBaab>> baabsByChapter,
  }) {
    final groupsByChapter = {
      for (final MapEntry(:key, :value) in baabsByChapter.entries)
        key: groupRepeatedBaabs(value),
    };
    final groupOfBaab = <int, int>{
      for (final groups in groupsByChapter.values)
        for (final (i, group) in groups.indexed)
          for (final baab in group) baab.id: i,
    };
    final filledGroups = <(int, int)>{
      for (final hadith in hadiths)
        if (groupOfBaab[hadith.baabId] case final group?)
          (hadith.chapterId, group),
    };

    final pages = <HadithReaderPage>[];
    final pageOfHadith = List<int>.filled(hadiths.length, 0);

    int? chapterId;
    Object? sectionKey;
    var nextGroup = 0;
    var kitabOpened = false;

    // The Kitab's own page, once, before anything else of [chapter].
    void openKitab(HadithChapter chapter, int nextHadith) {
      if (kitabOpened) return;
      kitabOpened = true;
      pages.add(
        HadithReaderSectionPage(
          chapter: chapter,
          opensKitab: true,
          baabs: const [],
          headingOnly: false,
          nextHadithIndex: nextHadith,
        ),
      );
    }

    // Pages for the current chapter's heading-only Baab groups from
    // `nextGroup` up to (not including) [upTo].
    void headingOnlyUpTo(int upTo, int nextHadith) {
      final id = chapterId;
      final chapter = chaptersById[id];
      final groups = groupsByChapter[id] ?? const <List<HadithBaab>>[];
      if (id == null || chapter == null) return;
      final end = math.min(upTo, groups.length);
      for (var g = nextGroup; g < end; g++) {
        if (filledGroups.contains((id, g))) continue;
        openKitab(chapter, nextHadith);
        pages.add(
          HadithReaderSectionPage(
            chapter: chapter,
            opensKitab: false,
            baabs: groups[g],
            headingOnly: true,
            nextHadithIndex: nextHadith,
          ),
        );
      }
      nextGroup = math.max(nextGroup, end);
    }

    for (final (i, hadith) in hadiths.indexed) {
      if (hadith.chapterId != chapterId) {
        if (chapterId != null) headingOnlyUpTo(1 << 30, i);
        chapterId = hadith.chapterId;
        nextGroup = 0;
        kitabOpened = false;
        sectionKey = null;
      }
      final group = groupOfBaab[hadith.baabId];
      final key = (group, group == null ? hadith.baabId : null);
      if (key != sectionKey) {
        sectionKey = key;
        if (group != null) headingOnlyUpTo(group, i);
        final chapter = chaptersById[hadith.chapterId];
        final baabs = group == null
            ? const <HadithBaab>[]
            : groupsByChapter[hadith.chapterId]![group];
        if (chapter != null) {
          openKitab(chapter, i);
          // Mid-Kitab with no Baab to name, there is nothing to head a
          // page with: no Baab page.
          if (baabs.isNotEmpty) {
            pages.add(
              HadithReaderSectionPage(
                chapter: chapter,
                opensKitab: false,
                baabs: baabs,
                headingOnly: false,
                nextHadithIndex: i,
              ),
            );
          }
        }
        if (group != null) nextGroup = math.max(nextGroup, group + 1);
      }
      pageOfHadith[i] = pages.length;
      pages.add(HadithReaderHadithPage(i));
    }
    if (chapterId != null) headingOnlyUpTo(1 << 30, hadiths.length - 1);

    return HadithReaderPages._(
      List.unmodifiable(pages),
      List.unmodifiable(pageOfHadith),
    );
  }
}
