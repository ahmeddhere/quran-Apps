import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/reading_typography.dart';
import '../../hadith/presentation/hadith_reader_colors.dart';
import '../domain/fiqh_book.dart';
import '../domain/fiqh_text.dart';

/// One screenful of a book: where the entry sits, then its text. Always laid
/// out right-to-left, whatever the interface language. A long entry's
/// paragraphs are built as they scroll into view.
class FiqhTextPage extends StatelessWidget {
  /// The book's title, as the level screens list it.
  final String bookTitle;

  /// The "كتاب" [entry] sits under, or null for a book with none (Safinat).
  /// Equal to [entry]'s own title when [entry] is the "كتاب" itself.
  final String? kitab;

  final FiqhEntry entry;
  final List<FiqhBlock> blocks;

  /// Extra room under the last paragraph — the height of whatever floats
  /// over the foot of the page (the reader's bottom nav).
  final double bottomInset;

  const FiqhTextPage({
    super.key,
    required this.bookTitle,
    required this.kitab,
    required this.entry,
    required this.blocks,
    this.bottomInset = 0,
  });

  @override
  Widget build(BuildContext context) {
    final colors = HadithReaderColors.of(context);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: ListView.builder(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          // Clear of the top bar the page scrolls behind.
          AppSpacing.lg + MediaQuery.paddingOf(context).top,
          AppSpacing.xl,
          AppSpacing.xxxl + bottomInset,
        ),
        itemCount: blocks.length + 1,
        itemBuilder: (context, index) {
          if (index > 0) return _BlockText(blocks[index - 1], colors: colors);
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            child: FiqhLocation(
              bookTitle: bookTitle,
              kitab: kitab,
              part: kitab == entry.title
                  ? null
                  : entry.labelled
                  ? 'فصل: ${entry.title}'
                  : entry.title,
            ),
          );
        },
      ),
    );
  }
}

/// Where a page sits, at its top, in hierarchy order — book, "كتاب", then
/// the باب or فصل — one per line in one card, the way the Hadith reader's
/// own location card reads Book → Kitab → Baab → number.
class FiqhLocation extends StatelessWidget {
  final String bookTitle;
  final String? kitab;
  final String? part;

  const FiqhLocation({
    super.key,
    required this.bookTitle,
    required this.kitab,
    required this.part,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final kitab = this.kitab;
    final part = this.part;

    Widget line(String text, TextStyle? style) => Text(
      text,
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.right,
      style: style?.copyWith(color: colors.onChipFill),
    );

    return Semantics(
      header: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: colors.chipFill,
          borderRadius: AppRadius.large,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Book — without the level list's "— (author)" note.
            line(
              bookTitle.split(' — ').first,
              theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            // 2. Kitab
            if (kitab != null) ...[
              const SizedBox(height: AppSpacing.xs),
              line(
                kitab,
                theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            // 3. Baab / Fasl
            if (part != null) ...[
              const SizedBox(height: AppSpacing.xs),
              line(part, theme.textTheme.bodyMedium),
            ],
          ],
        ),
      ),
    );
  }
}

class _BlockText extends StatelessWidget {
  final FiqhBlock block;
  final HadithReaderColors colors;

  const _BlockText(this.block, {required this.colors});

  @override
  Widget build(BuildContext context) {
    final (style, align) = switch (block.kind) {
      FiqhBlockKind.quote => (
        ReadingType.arabic.copyWith(color: colors.onSurfaceMuted, fontSize: 18),
        TextAlign.center,
      ),
      FiqhBlockKind.basmala => (
        ReadingType.arabicTitle.copyWith(color: colors.onSurface),
        TextAlign.center,
      ),
      FiqhBlockKind.paragraph => (
        ReadingType.arabic.copyWith(color: colors.onSurface),
        TextAlign.start,
      ),
      FiqhBlockKind.footnote => (
        ReadingType.arabic.copyWith(
          color: colors.onSurfaceMuted,
          fontSize: 15,
          height: 1.8,
        ),
        TextAlign.center,
      ),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Text.rich(
        TextSpan(
          children: [
            for (final run in block.runs)
              TextSpan(
                text: run.text,
                style: run.bold
                    ? const TextStyle(fontWeight: FontWeight.w800)
                    : null,
              ),
          ],
        ),
        textAlign: align,
        style: style,
      ),
    );
  }
}
