import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/reading_typography.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../../core/widgets/status_pill.dart';
import '../../domain/hadith.dart';
import '../../domain/hadith_baab.dart';
import '../../domain/hadith_book.dart';
import '../../domain/hadith_chapter.dart';
import '../../domain/hadith_grade_record.dart';
import '../../domain/hadith_metadata.dart';
import '../../domain/hadith_note.dart';
import '../../domain/hadith_note_repository.dart';
import '../../domain/hadith_scholarly.dart';
import '../hadith_provider.dart';
import '../hadith_reader_colors.dart';
import '../hadith_takhrij.dart';
import '../isnad_parser.dart';
import 'narrator_span.dart';
import 'narrator_verdict.dart';

/// What every study-tool sheet reads from: the hadith on screen and its
/// place in the book. Each sheet body is keyed by [hadith]'s id by its
/// caller, so a different hadith always gets fresh state, never the last
/// one's.
class HadithToolTarget {
  final HadithBook book;
  final Hadith hadith;
  final HadithChapter? chapter;

  const HadithToolTarget({
    required this.book,
    required this.hadith,
    required this.chapter,
  });
}

// ---------------------------------------------------------------------------
// Shared bits
// ---------------------------------------------------------------------------

/// The muted line a sheet shows when the data has nothing for it — never a
/// made-up value.
class HadithToolEmpty extends StatelessWidget {
  final String message;

  const HadithToolEmpty(this.message, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxxl),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: colors.onSurfaceMuted,
        ),
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: AppSpacing.xxxl),
    child: Center(child: InlineSpinner()),
  );
}

/// A tinted panel inside a sheet.
class _Panel extends StatelessWidget {
  final Widget child;

  const _Panel({required this.child});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.lg),
    decoration: BoxDecoration(
      color: HadithReaderColors.of(context).chipFill,
      borderRadius: AppRadius.large,
    ),
    child: child,
  );
}

/// LEFT-TO-RIGHT ISOLATE / POP DIRECTIONAL ISOLATE, so a Latin value keeps
/// its own order inside an RTL line.
const _lri = '\u{2066}';
const _pdi = '\u{2069}';

/// A muted "label: value" line.
class _LabelledLine extends StatelessWidget {
  final String label;
  final String value;
  final bool latinValue;

  const _LabelledLine({
    required this.label,
    required this.value,
    this.latinValue = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodyMedium?.copyWith(
      color: HadithReaderColors.of(context).onSurfaceMuted,
    );
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label: ',
            style: style?.copyWith(fontWeight: FontWeight.w700),
          ),
          TextSpan(text: latinValue ? '$_lri$value$_pdi' : value),
        ],
      ),
      style: style,
    );
  }
}

// ---------------------------------------------------------------------------
// تخريج
// ---------------------------------------------------------------------------

/// The hadith's own citation — book, كتاب, باب, number, reference — read
/// straight off its row; a level the data doesn't have is left out.
class HadithCitation extends StatelessWidget {
  final HadithToolTarget target;

  const HadithCitation({super.key, required this.target});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final hadith = target.hadith;
    final chapter = target.chapter;
    final numberLine = hadithNumberLine(hadith);
    final strong = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onChipFill,
      fontWeight: FontWeight.w700,
    );
    final plain = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onChipFill,
    );

    return _Panel(
      child: Column(
        key: const Key('hadith-citation'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text([target.book.nameAr, ?numberLine].join(' · '), style: strong),
          if (chapter != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(hadithChapterHeading(chapter), style: plain),
            if (hadith.baabId case final baabId?)
              FutureBuilder<List<HadithBaab>>(
                future: context.read<HadithProvider>().baabsFor(chapter),
                builder: (context, snapshot) {
                  final baab = snapshot.data
                      ?.where((b) => b.id == baabId)
                      .firstOrNull;
                  if (baab == null) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Text(hadithBaabHeading(baab), style: plain),
                  );
                },
              ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Text(
            hadith.reference,
            key: const Key('hadith-citation-reference'),
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.right,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceMuted,
            ),
          ),
          if (hadith.inBookReference case final inBook?
              when inBook.trim().isNotEmpty)
            Text(
              inBook,
              key: const Key('hadith-citation-in-book'),
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.right,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceMuted,
              ),
            ),
        ],
      ),
    );
  }
}

/// المتابعات: the other narrations sunnah.com itself numbers as this
/// hadith's lettered variants (Sahih Muslim 8a/8b/…) — see
/// `HadithRepository.getRelatedNarrations`. Each opens that exact hadith by
/// its id.
class HadithMutabaat extends StatefulWidget {
  final HadithToolTarget target;
  final ValueChanged<Hadith> onOpenHadith;

  const HadithMutabaat({
    super.key,
    required this.target,
    required this.onOpenHadith,
  });

  @override
  State<HadithMutabaat> createState() => _HadithMutabaatState();
}

class _HadithMutabaatState extends State<HadithMutabaat> {
  late final Future<List<Hadith>> _related;

  @override
  void initState() {
    super.initState();
    final hadith = widget.target.hadith;
    _related = context.read<HadithProvider>().relatedNarrations(hadith).then((
      related,
    ) {
      final seen = <int>{hadith.id};
      return [
        for (final h in related)
          if (seen.add(h.id)) h,
      ];
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    return FutureBuilder<List<Hadith>>(
      future: _related,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _Loading();
        }
        final booksById = {
          for (final b in context.read<HadithProvider>().books) b.id: b,
        };
        final related = [
          for (final h in snapshot.data ?? const <Hadith>[])
            if (booksById[h.bookId] case final book?) (h, book),
        ];
        if (related.isEmpty) {
          return const HadithToolEmpty('لا توجد متابعات لهذا الحديث');
        }
        return Column(
          key: const Key('hadith-mutabaat'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: AppSpacing.lg),
            Text(
              'روايات هذا الحديث الأخرى في الكتاب نفسه',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceMuted,
              ),
            ),
            for (final (h, book) in related) ...[
              const SizedBox(height: AppSpacing.md),
              _NarrationCard(
                hadith: h,
                book: book,
                onTap: () => widget.onOpenHadith(h),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// One tab of تخريج: [related]'s narrations of [kind] — المتابعات (same
/// Companion) or الشواهد (another Companion), see [RelatedNarrationKind] —
/// then, under their own heading, the related narrations the data can't
/// class either way: a Companion missing or uncertain on one side, or a
/// collection this app doesn't hold.
///
/// Laid out as a takhrij reads — by book, in the Nine Books' own order, each
/// with how many narrations it holds. Ones in this database open that exact
/// hadith; the others show sunnah.com's reference only.
class HadithRelatedNarrations extends StatelessWidget {
  final List<RelatedNarration> related;
  final RelatedNarrationKind kind;
  final ValueChanged<Hadith> onOpenHadith;

  /// The compiler's own "وفي الباب عن …" — at-Tirmidhi naming the other
  /// Companions who narrate it ([fiAlBabSentence]). Shown, quoted, at the
  /// head of الشواهد.
  final String? compilerShawahid;

  /// The book whose compiler said [compilerShawahid].
  final String? compilerBook;

  const HadithRelatedNarrations({
    super.key,
    required this.related,
    required this.kind,
    required this.onOpenHadith,
    this.compilerShawahid,
    this.compilerBook,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final books = context.read<HadithProvider>().books;
    final classified = [
      for (final r in related)
        if (r.kind == kind) r,
    ];
    final caption = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceMuted,
    );

    final fiAlBab = kind == RelatedNarrationKind.shahid
        ? compilerShawahid
        : null;
    return Column(
      key: Key('hadith-related-${kind.name}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (fiAlBab != null) ...[
          const SizedBox(height: AppSpacing.lg),
          Text(
            'قال المصنف',
            style: theme.textTheme.titleMedium?.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _Panel(
            child: SelectableText(
              fiAlBab,
              key: const Key('hadith-compiler-shawahid'),
              style: ReadingType.arabic.copyWith(
                color: colors.onChipFill,
                height: 1.9,
              ),
            ),
          ),
          if (compilerBook case final book?) ...[
            const SizedBox(height: AppSpacing.sm),
            _LabelledLine(label: 'المصدر', value: book),
          ],
        ],
        if (classified.isEmpty && fiAlBab == null)
          HadithToolEmpty(
            kind == RelatedNarrationKind.mutabaah
                ? 'لا توجد متابعات لهذا الحديث'
                : 'لا توجد شواهد لهذا الحديث',
          )
        else ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            kind == RelatedNarrationKind.mutabaah
                ? 'روايات عن الصحابي نفسه بأسانيد أخرى'
                : 'روايات للحديث نفسه عن صحابي آخر',
            style: caption,
          ),
          ..._grouped(classified, books, onOpenHadith),
        ],
      ],
    );
  }

  /// [items] by book: the Nine Books in their own order first, then other
  /// collections by the name sunnah.com's reference gives them.
  static List<Widget> _grouped(
    List<RelatedNarration> items,
    List<HadithBook> books,
    ValueChanged<Hadith> onOpenHadith,
  ) {
    final byBook = <int, List<RelatedNarration>>{};
    final byCollection = <String, List<RelatedNarration>>{};
    final booksById = {for (final b in books) b.id: b};
    for (final r in items) {
      final hadith = r.hadith;
      if (hadith != null && booksById.containsKey(hadith.bookId)) {
        byBook.putIfAbsent(hadith.bookId, () => []).add(r);
      } else {
        byCollection.putIfAbsent(_collectionOf(r.reference), () => []).add(r);
      }
    }
    final ordered = [...books]..sort((a, b) => a.sortOrder - b.sortOrder);
    return [
      for (final book in ordered)
        if (byBook[book.id] case final group?) ...[
          _BookHeader(title: book.nameAr, count: group.length),
          for (final r in group) ...[
            _NarrationCard(
              hadith: r.hadith!,
              book: book,
              onTap: () => onOpenHadith(r.hadith!),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
      for (final MapEntry(key: name, value: group) in byCollection.entries) ...[
        _BookHeader(title: name, count: group.length, latin: true),
        for (final r in group) ...[
          _ReferenceRow(reference: r.reference),
          const SizedBox(height: AppSpacing.xs),
        ],
      ],
    ];
  }

  /// "Sahih Ibn Hibban" from "Sahih Ibn Hibban Book 8, Hadith 1084".
  static String _collectionOf(String reference) {
    final match = RegExp(r'^(.*?)(?:\s+Book\b|\s+\d)').firstMatch(reference);
    final name = match?.group(1)?.trim();
    return name == null || name.isEmpty ? reference : name;
  }
}

/// A book's heading in تخريج: its name and how many narrations it holds.
class _BookHeader extends StatelessWidget {
  final String title;
  final int count;
  final bool latin;

  const _BookHeader({
    required this.title,
    required this.count,
    this.latin = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.sm),
      child: Row(
        children: [
          Flexible(
            child: Text(
              latin ? '$_lri$title$_pdi' : title,
              style: theme.textTheme.titleMedium?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          StatusPill(label: '$count'),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Divider(
              color: colors.onSurfaceMuted.withValues(alpha: 0.25),
            ),
          ),
        ],
      ),
    );
  }
}

/// A narration in a collection this app doesn't hold: its reference only.
class _ReferenceRow extends StatelessWidget {
  final String reference;

  const _ReferenceRow({required this.reference});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    return Container(
      key: const Key('related-reference'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        borderRadius: AppRadius.medium,
        border: Border.all(
          color: colors.onSurfaceMuted.withValues(alpha: 0.25),
        ),
      ),
      child: Text(
        reference,
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.right,
        style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurface),
      ),
    );
  }
}

/// A related narration in this database: its number and Kitab, the start
/// of its wording, and a way into it.
class _NarrationCard extends StatelessWidget {
  final Hadith hadith;
  final HadithBook book;
  final VoidCallback onTap;

  const _NarrationCard({
    required this.hadith,
    required this.book,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    return Material(
      color: colors.chipFill,
      borderRadius: AppRadius.large,
      child: InkWell(
        key: ValueKey('related-hadith-${hadith.id}'),
        borderRadius: AppRadius.large,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      hadithNumberLine(hadith) ?? hadith.reference,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colors.onChipFill,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    _ChapterLine(book: book, chapterId: hadith.chapterId),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      matnTextOf(hadith),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ReadingType.arabic.copyWith(
                        fontSize: 18,
                        height: 1.7,
                        color: colors.onChipFill,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                FlutterRemix.arrow_left_s_line,
                color: colors.onSurfaceMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "كتاب N: …" for [chapterId], read from its own book's chapters.
class _ChapterLine extends StatelessWidget {
  final HadithBook book;
  final int chapterId;

  const _ChapterLine({required this.book, required this.chapterId});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    return FutureBuilder<List<HadithChapter>>(
      future: context.read<HadithProvider>().chaptersFor(book),
      builder: (context, snapshot) {
        final chapter = snapshot.data
            ?.where((c) => c.id == chapterId)
            .firstOrNull;
        if (chapter == null) return const SizedBox.shrink();
        return Text(
          hadithChapterHeading(chapter),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceMuted,
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// حكم
// ---------------------------------------------------------------------------

/// حكم الحديث: every grading the data records for this hadith, one card per
/// grader — verdict, grader and source exactly as stored in `hadith_grades`
/// (see `tool/hadith_keys.py`), with any remark the grader added, and the
/// Arabic verdict sunnah.com prints for that same grader
/// (`sunnah_hadith_grades`). A sunnah.com grading `hadith_grades` lacks — al-
/// Albani's Arabic-only verdicts, a second grader — gets a card of its own.
/// A hadith of الصحيحان (see [isSahihayn]) opens with its collection's own
/// verdict, صحيح, credited to the collection rather than a grader. Nothing
/// is inferred for any other hadith or collection that carries no grade.
class HadithHukm extends StatefulWidget {
  final HadithToolTarget target;

  const HadithHukm({super.key, required this.target});

  @override
  State<HadithHukm> createState() => _HadithHukmState();
}

/// One card of [HadithHukm]: a `hadith_grades` row, a sunnah.com grading,
/// or both for the same grader — or, with [sahihayn] set, الصحيحان's own
/// verdict for a hadith of [HadithBook] (neither of the others).
typedef _GradeCard = ({
  HadithGradeRecord? stored,
  SunnahGrade? sunnah,
  HadithBook? sahihayn,
});

class _HadithHukmState extends State<HadithHukm> {
  late final Future<List<_GradeCard>> _cards = _load();

  Future<List<_GradeCard>> _load() async {
    final provider = context.read<HadithProvider>();
    final hadith = widget.target.hadith;
    final stored = [
      for (final g in await provider.gradesFor(hadith))
        if (g.hadithId == hadith.id) g,
    ];
    final sunnah = [...await provider.sunnahGradesFor(hadith)];
    final book = widget.target.book;
    final cards = <_GradeCard>[
      if (isSahihayn(book.slug)) (stored: null, sunnah: null, sahihayn: book),
    ];
    for (final g in stored) {
      // The sunnah.com grading by the same grader, used once.
      final match = sunnah
          .where((s) => s.gradedByEn != null && s.gradedByEn == g.grader)
          .firstOrNull;
      if (match != null) sunnah.remove(match);
      cards.add((stored: g, sunnah: match, sahihayn: null));
    }
    for (final s in sunnah) {
      if ((s.gradeEn ?? s.gradeAr) != null) {
        cards.add((stored: null, sunnah: s, sahihayn: null));
      }
    }
    return cards;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<_GradeCard>>(
      future: _cards,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _Loading();
        }
        final cards = snapshot.data ?? const <_GradeCard>[];
        if (cards.isEmpty) {
          return const HadithToolEmpty('لا يوجد حكم مسجّل لهذا الحديث');
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, card) in cards.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpacing.md),
              _GradeHero(card: card),
            ],
          ],
        );
      },
    );
  }
}

/// How a verdict reads at a glance — the colour of the bar beside it. Read
/// off the verdict's own words: weak first where the verdict opens with it,
/// then sahih/hasan, then weak anywhere ("Sahih in chain" is still sahih;
/// "Da'if" is weak however it continues). Never a verdict of its own: the
/// words themselves always show.
StatusTone gradeTone(String verdict) {
  final v = verdict.toLowerCase();
  const weak = [
    'ضعيف',
    'منكر',
    'موضوع',
    'شاذ',
    'باطل',
    'مكذوب',
    "da'if",
    'da’if',
    'daif',
    'munkar',
    "maudu'",
    "mawdu'",
    'fabricated',
    'shadh',
  ];
  const sound = ['صحيح', 'حسن', 'sahih', 'hasan', 'qawi'];
  if (weak.any(v.startsWith)) return StatusTone.error;
  if (sound.any(v.contains)) return StatusTone.success;
  if (weak.any(v.contains)) return StatusTone.error;
  return StatusTone.neutral;
}

/// One grading, verdict first: the Arabic verdict large in the reading
/// face, the English beneath it, a bar in the verdict's tone along its
/// start edge, and who graded it.
class _GradeHero extends StatelessWidget {
  final _GradeCard card;

  const _GradeHero({required this.card});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final status = AppColors.of(context);
    final sahihayn = card.sahihayn;
    final gradeAr = sahihayn != null ? 'صحيح' : card.sunnah?.gradeAr;
    final gradeEn = sahihayn != null
        ? null
        : card.stored?.grade ?? card.sunnah?.gradeEn;
    final tone = gradeTone(gradeAr ?? gradeEn ?? '');
    final bar = switch (tone) {
      StatusTone.success => status.success,
      StatusTone.error => theme.colorScheme.error,
      _ => colors.onSurfaceMuted,
    };
    final graderEn = card.stored?.grader ?? card.sunnah?.gradedByEn;
    final graderAr = card.sunnah?.gradedByAr;

    return Container(
      decoration: BoxDecoration(
        color: colors.chipFill,
        borderRadius: AppRadius.large,
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5, color: bar),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (gradeAr != null)
                      Text(
                        gradeAr,
                        key: const Key('hadith-grade-ar'),
                        style: ReadingType.arabicTitle.copyWith(
                          color: colors.onChipFill,
                          height: 1.5,
                        ),
                      ),
                    // Graders' verdicts are English ("Hasan Sahih"), as
                    // stored.
                    if (gradeEn != null)
                      Text(
                        gradeEn,
                        key: const Key('hadith-grade'),
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.right,
                        style:
                            (gradeAr == null
                                    ? theme.textTheme.headlineSmall
                                    : theme.textTheme.titleMedium)
                                ?.copyWith(
                                  color: gradeAr == null
                                      ? colors.onChipFill
                                      : colors.onSurfaceMuted,
                                  fontWeight: FontWeight.w700,
                                ),
                      ),
                    if (card.stored?.detail case final detail?) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        detail,
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.right,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: colors.onChipFill,
                        ),
                      ),
                    ],
                    if (sahihayn != null)
                      // The collection's verdict, not a grader's.
                      Text(
                        'في الصحيحين',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.onSurfaceMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    else ...[
                      const SizedBox(height: AppSpacing.md),
                      Divider(
                        height: 1,
                        color: colors.onSurfaceMuted.withValues(alpha: 0.2),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      // The grader as stored, else as sunnah.com names them
                      // (Arabic for an Arabic-only verdict: "الألباني").
                      _LabelledLine(
                        label: 'المُحكِّم',
                        value: graderEn ?? graderAr ?? '—',
                        latinValue: graderEn != null,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      _LabelledLine(
                        label: 'المصدر',
                        value: card.stored?.source ?? 'sunnah.com',
                        latinValue: true,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// رواة
// ---------------------------------------------------------------------------

/// سلسلة الرواة: [target]'s chain from `sunnah_narrator_ahadith`, link by
/// link in its own order, each narrator with what `sunnah_narrators`
/// records (verdict, طبقة, death year, kunya); tapping one opens their
/// profile. A hadith the data has no such chain for (Muwatta Malik, Musnad
/// Ahmad) falls back to [HadithRawah], the chain as its text gives it.
class HadithChain extends StatefulWidget {
  final HadithToolTarget target;
  final ValueChanged<int> onNarratorSelected;
  final ValueChanged<String> onNarratorTap;

  const HadithChain({
    super.key,
    required this.target,
    required this.onNarratorSelected,
    required this.onNarratorTap,
  });

  @override
  State<HadithChain> createState() => _HadithChainState();
}

class _HadithChainState extends State<HadithChain> {
  late final Future<List<HadithChainLink>> _chain = context
      .read<HadithProvider>()
      .chainFor(widget.target.hadith);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    return FutureBuilder<List<HadithChainLink>>(
      future: _chain,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _Loading();
        }
        final chain = snapshot.data ?? const <HadithChainLink>[];
        if (chain.isEmpty) {
          return HadithRawah(
            target: widget.target,
            onNarratorTap: widget.onNarratorTap,
          );
        }
        return Column(
          key: const Key('hadith-chain'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'الإسناد من شيخ المصنف إلى الصحابي — ${chain.length} رواة',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceMuted,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            for (final (i, link) in chain.indexed)
              _ChainLinkCard(
                link: link,
                isLast: i == chain.length - 1,
                onTap: () => widget.onNarratorSelected(link.narratorId),
              ),
          ],
        );
      },
    );
  }
}

/// One link of the chain timeline: its numbered node — blue for a
/// narrator, red for the Companion, the hadith text's own colours — joined
/// to the next by a line, and a card with the name, the verdict and what
/// `sunnah_narrators` records.
class _ChainLinkCard extends StatelessWidget {
  final HadithChainLink link;
  final bool isLast;
  final VoidCallback onTap;

  const _ChainLinkCard({
    required this.link,
    required this.isLast,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final profile = link.profile;
    final companion = profile?.isCompanion ?? false;
    final node = companion ? colors.companion : colors.narrator;
    final facts = [
      if (profile?.generation case final g?) 'الطبقة $g',
      if (profile?.deathYear case final d?) 'ت. $d هـ',
      ?profile?.residence,
    ];
    final written = link.nameAsWritten;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 36,
            child: Column(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: node,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${link.position}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: colors.onSurfaceMuted.withValues(alpha: 0.35),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.md),
              child: Material(
                color: colors.chipFill,
                borderRadius: AppRadius.large,
                child: InkWell(
                  key: ValueKey('chain-link-${link.position}'),
                  borderRadius: AppRadius.large,
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                link.displayName,
                                style: ReadingType.arabicStrong.copyWith(
                                  fontSize: 21,
                                  height: 1.5,
                                  color: companion
                                      ? colors.companion
                                      : colors.onChipFill,
                                ),
                              ),
                              if (written != null &&
                                  written != link.displayName)
                                Text(
                                  'في السند: $written',
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    color: colors.onSurfaceMuted,
                                  ),
                                ),
                              if (profile?.kunya case final kunya?)
                                Text(
                                  kunya,
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    color: colors.onSurfaceMuted,
                                  ),
                                ),
                              if (profile != null &&
                                  profile.reliabilityLabel != null) ...[
                                const SizedBox(height: AppSpacing.sm),
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: NarratorVerdictBadge(profile: profile),
                                ),
                              ],
                              if (facts.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.sm),
                                Wrap(
                                  spacing: AppSpacing.xs,
                                  runSpacing: AppSpacing.xs,
                                  children: [
                                    for (final fact in facts) _FactChip(fact),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        Icon(
                          FlutterRemix.arrow_left_s_line,
                          color: colors.onSurfaceMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One short fact about a narrator — "الطبقة 3", "ت. 117 هـ", a city.
class _FactChip extends StatelessWidget {
  final String text;

  const _FactChip(this.text);

  @override
  Widget build(BuildContext context) {
    final colors = HadithReaderColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.pill,
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: colors.onChipFill,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// سلسلة الرواة: the chain exactly as the data split it off the text
/// ([Hadith.sanadText]) — not reordered or rebuilt. Names are tappable as
/// in the hadith text.
class HadithRawah extends StatelessWidget {
  final HadithToolTarget target;
  final ValueChanged<String> onNarratorTap;

  const HadithRawah({
    super.key,
    required this.target,
    required this.onNarratorTap,
  });

  @override
  Widget build(BuildContext context) {
    final sanad = target.hadith.sanadText?.trim();
    final narrator = target.hadith.narrator?.trim();
    final hasSanad = sanad != null && sanad.isNotEmpty;
    final hasNarrator = narrator != null && narrator.isNotEmpty;
    if (!hasSanad && !hasNarrator) {
      return const HadithToolEmpty('لا توجد سلسلة رواة مسجّلة لهذا الحديث');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasSanad)
          _Panel(
            child: SelectionArea(
              child: NarratorSpan(
                key: const Key('hadith-sanad'),
                segments: parseIsnad(sanad),
                onNarratorTap: onNarratorTap,
                style: ReadingType.arabic,
              ),
            ),
          ),
        if (hasNarrator) ...[
          const SizedBox(height: AppSpacing.md),
          _LabelledLine(label: 'الراوي', value: narrator, latinValue: true),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// شرح
// ---------------------------------------------------------------------------

/// شرح: the explanatory text `assets/hadith.db` really holds for this
/// hadith — the compiler's own remark on it ([compilerNoteOf], "Abu Dawud
/// said: …") and the ترجمة of its باب (the compiler's heading text and the
/// verses/athar he gives under it, `hadith_baabs.intro_ar`), each labelled
/// with what it is. The database carries no separate sharh (Fath al-Bari
/// and the like): nothing is written in its place, and a hadith with
/// neither says so.
class HadithSharh extends StatefulWidget {
  final HadithToolTarget target;

  const HadithSharh({super.key, required this.target});

  @override
  State<HadithSharh> createState() => _HadithSharhState();
}

class _HadithSharhState extends State<HadithSharh> {
  late final Future<(HadithBaab?, HadithFullText)> _data = _load();

  Future<(HadithBaab?, HadithFullText)> _load() async {
    final provider = context.read<HadithProvider>();
    final text = await provider.hadithText(widget.target.hadith);
    final chapter = widget.target.chapter;
    final baabId = widget.target.hadith.baabId;
    if (chapter == null || baabId == null) return (null, text);
    final baabs = await provider.baabsFor(chapter);
    return (baabs.where((b) => b.id == baabId).firstOrNull, text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final note = compilerNoteOf(widget.target.hadith, widget.target.book.slug);

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(
        text,
        style: theme.textTheme.titleMedium?.copyWith(
          color: colors.onSurface,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    return FutureBuilder<(HadithBaab?, HadithFullText)>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _Loading();
        }
        final baab = snapshot.data?.$1;
        // The narration's closing words stay together under تتمة; a remark
        // confirmed to be the compiler's own goes under تعليق المصنف, once
        // (see `splitCompilerRemark`). The reader shows only the narration.
        final tail = splitCompilerRemark(
          snapshot.data?.$2.arabicAfter,
          widget.target.book.slug,
        );
        final after = tail.narration;
        final remark = tail.compilerRemark;
        final hasAfter = after != null;
        final hasNote = note != null || remark != null;
        final introAr = baab?.introAr?.trim();
        final introEn = baab?.introEn?.trim();
        final hasIntro =
            (introAr != null && introAr.isNotEmpty) ||
            (introEn != null && introEn.isNotEmpty);
        if (!hasNote && !hasIntro && !hasAfter) {
          return const HadithToolEmpty(
            'لا يوجد شرح لهذا الحديث في قاعدة البيانات',
          );
        }
        return Column(
          key: const Key('hadith-sharh'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The rest of the narration as sunnah.com prints it, which the
            // stored text cut off: the hadith's own closing words ("فسكت"),
            // other narrators' wordings.
            if (hasAfter) ...[
              heading('تتمة نص الحديث'),
              _Panel(
                child: SelectableText(
                  after,
                  key: const Key('hadith-sharh-after'),
                  style: ReadingType.arabic.copyWith(
                    color: colors.onChipFill,
                    height: 1.9,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              _LabelledLine(label: 'المصدر', value: widget.target.book.nameAr),
              if (hasIntro || hasNote) const SizedBox(height: AppSpacing.xl),
            ],
            if (hasIntro) ...[
              heading('ترجمة الباب'),
              _Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      hadithBaabHeading(baab!),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colors.onChipFill,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (introAr != null && introAr.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      SelectableText(
                        introAr,
                        key: const Key('hadith-sharh-baab-intro'),
                        style: ReadingType.arabic.copyWith(
                          color: colors.onChipFill,
                        ),
                      ),
                    ],
                    if (introEn != null && introEn.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      SelectableText(
                        introEn,
                        textDirection: TextDirection.ltr,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: colors.onSurfaceMuted,
                          height: 1.6,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              _LabelledLine(label: 'المصدر', value: widget.target.book.nameAr),
            ],
            if (hasNote) ...[
              if (hasIntro) const SizedBox(height: AppSpacing.xl),
              heading('تعليق المصنف'),
              // His own words after the hadith, as sunnah.com prints them:
              // "قال أبو عيسى …" — his grading, the other Companions in the
              // Baab, the scholars' practice.
              if (remark != null)
                _Panel(
                  child: SelectableText(
                    remark,
                    key: const Key('hadith-sharh-compiler-remark'),
                    style: ReadingType.arabic.copyWith(
                      color: colors.onChipFill,
                      height: 1.9,
                    ),
                  ),
                ),
              if (remark != null && note != null)
                const SizedBox(height: AppSpacing.sm),
              if (note != null)
                _Panel(
                  child: SelectableText(
                    note,
                    key: const Key('hadith-sharh-compiler-note'),
                    textDirection: TextDirection.ltr,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: colors.onChipFill,
                      height: 1.6,
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
              _LabelledLine(label: 'المصدر', value: widget.target.book.nameAr),
            ],
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// تعليق المصنف
// ---------------------------------------------------------------------------

/// The collection's compiler's own remark ("Abu Dawud said: …", see
/// [compilerNoteOf]) — part of the book, not a sharh and not the reader's
/// note, so it is shown on its own, labelled with its source. Nothing when
/// the hadith carries none.
class HadithCompilerNote extends StatelessWidget {
  final HadithToolTarget target;

  const HadithCompilerNote({super.key, required this.target});

  @override
  Widget build(BuildContext context) {
    final note = compilerNoteOf(target.hadith, target.book.slug);
    if (note == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'تعليق المصنف',
          style: theme.textTheme.titleSmall?.copyWith(
            color: colors.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        _Panel(
          child: SelectableText(
            note,
            key: const Key('hadith-compiler-note'),
            textDirection: TextDirection.ltr,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onChipFill,
              height: 1.6,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        _LabelledLine(label: 'المصدر', value: target.book.nameAr),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// ملاحظات
// ---------------------------------------------------------------------------

/// ملاحظات: the compiler's own remark, if the hadith has one
/// ([HadithCompilerNote]), kept apart from the reader's own notes below it —
/// matched on [Hadith.id], saved with its `hadith_key` — with adding,
/// editing and deleting.
class HadithNotes extends StatefulWidget {
  final HadithToolTarget target;

  const HadithNotes({super.key, required this.target});

  @override
  State<HadithNotes> createState() => _HadithNotesState();
}

class _HadithNotesState extends State<HadithNotes> {
  final TextEditingController _input = TextEditingController();

  /// Null only where the app wasn't given a notes store (some tests).
  HadithNoteRepository? _repository;
  List<HadithNote>? _notes;

  /// The note being rewritten in [_input], or null when adding a new one.
  HadithNote? _editing;
  bool _saving = false;

  int get _hadithId => widget.target.hadith.id;

  @override
  void initState() {
    super.initState();
    try {
      _repository = context.read<HadithNoteRepository>();
    } on ProviderNotFoundException {
      _repository = null;
    }
    _input.addListener(() => setState(() {}));
    unawaited(_load());
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final repository = _repository;
    var notes = const <HadithNote>[];
    if (repository != null) {
      try {
        notes = await repository.getNotesForHadith(_hadithId);
      } on AppDatabaseException {
        notes = const [];
      }
    }
    if (!mounted) return;
    // Only this hadith's own notes, whatever the store answers.
    setState(
      () => _notes = [
        for (final n in notes)
          if (n.hadithId == _hadithId) n,
      ],
    );
  }

  Future<void> _save() async {
    final repository = _repository;
    final text = _input.text.trim();
    if (repository == null || text.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      final editing = _editing;
      if (editing?.id case final id?) {
        await repository.updateNote(id: id, text: text);
      } else {
        await repository.addNote(
          hadithId: _hadithId,
          text: text,
          hadithKey: widget.target.hadith.hadithKey,
        );
      }
      _input.clear();
      _editing = null;
      await _load();
    } on AppDatabaseException {
      _showError();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _startEditing(HadithNote note) {
    setState(() => _editing = note);
    _input
      ..text = note.text
      ..selection = TextSelection.collapsed(offset: note.text.length);
  }

  void _cancelEditing() {
    setState(() => _editing = null);
    _input.clear();
  }

  Future<void> _delete(HadithNote note) async {
    final repository = _repository;
    final id = note.id;
    if (repository == null || id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('حذف الملاحظة؟'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('إلغاء'),
            ),
            TextButton(
              key: const Key('hadith-note-confirm-delete'),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('حذف'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await repository.deleteNote(id);
      if (_editing?.id == id) _cancelEditing();
      await _load();
    } on AppDatabaseException {
      _showError();
    }
  }

  void _showError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تعذّر حفظ الملاحظة', textDirection: TextDirection.rtl),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final notes = _notes;
    if (notes == null) return const _Loading();
    final compilerNote = HadithCompilerNote(target: widget.target);
    // No notes store (only some tests): the compiler's remark alone.
    if (_repository == null) return compilerNote;
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final editing = _editing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        compilerNote,
        Text(
          'ملاحظاتي',
          key: const Key('hadith-my-notes'),
          style: theme.textTheme.titleSmall?.copyWith(
            color: colors.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final note in notes) ...[
          _Panel(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: SelectableText(
                    note.text,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onChipFill,
                      height: 1.6,
                    ),
                  ),
                ),
                IconButton(
                  key: ValueKey('hadith-note-edit-${note.id}'),
                  tooltip: 'تعديل',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    FlutterRemix.edit_line,
                    size: 20,
                    color: colors.onSurfaceMuted,
                  ),
                  onPressed: () => _startEditing(note),
                ),
                IconButton(
                  key: ValueKey('hadith-note-delete-${note.id}'),
                  tooltip: 'حذف',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    FlutterRemix.delete_bin_line,
                    size: 20,
                    color: colors.onSurfaceMuted,
                  ),
                  onPressed: () => _delete(note),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        const SizedBox(height: AppSpacing.sm),
        TextField(
          key: const Key('hadith-note-input'),
          controller: _input,
          minLines: 2,
          maxLines: 5,
          textDirection: TextDirection.rtl,
          decoration: InputDecoration(
            hintText: editing == null ? 'اكتب ملاحظة…' : 'عدّل الملاحظة…',
            border: const OutlineInputBorder(borderRadius: AppRadius.medium),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                key: const Key('hadith-note-save'),
                onPressed: _input.text.trim().isEmpty || _saving ? null : _save,
                child: Text(editing == null ? 'إضافة ملاحظة' : 'حفظ التعديل'),
              ),
            ),
            if (editing != null) ...[
              const SizedBox(width: AppSpacing.sm),
              TextButton(onPressed: _cancelEditing, child: const Text('إلغاء')),
            ],
          ],
        ),
      ],
    );
  }
}
