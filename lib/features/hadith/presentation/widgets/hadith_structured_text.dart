import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/reading_typography.dart';
import '../../domain/hadith_markup.dart';
import '../hadith_provider.dart';
import '../hadith_reader_colors.dart';

/// A hadith's text in the edition's own structure ([HadithMarkup]), as one
/// continuous paragraph the way the book prints it — no labels, no panels:
///
///  * the isnad in the reading face, each narrator in the narrator colour
///    (the Companion in theirs), tappable for their profile;
///  * the matn straight after it, a weight heavier so the saying stands out
///    within the same paragraph; Quran quotations inside ﴿ ﴾ in the accent,
///    rare words in purple (tap for the meaning), footnotes as a
///    small marker;
///  * whatever follows the matn (the narration's continuation, the
///    compiler's remark) on its own line, in the reading face.
class HadithStructuredText extends StatelessWidget {
  final HadithMarkup markup;
  final String bookSlug;
  final void Function(int narratorId, String name) onNarratorTap;

  const HadithStructuredText({
    super.key,
    required this.markup,
    required this.bookSlug,
    required this.onNarratorTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = HadithReaderColors.of(context);
    final regular = ReadingType.arabic.copyWith(color: colors.onSurface);
    final strong = ReadingType.arabicStrong.copyWith(
      color: colors.onSurface,
      fontWeight: FontWeight.w700,
    );

    return SelectionArea(
      child: Text.rich(
        TextSpan(
          style: regular,
          children: [
            if (markup.hasText(markup.isnad)) ...[
              TextSpan(children: _spans(context, markup.isnad, regular)),
              const TextSpan(text: ' '),
            ],
            TextSpan(
              style: strong,
              children: _spans(context, markup.matn, strong),
            ),
            if (markup.hasText(markup.tail)) ...[
              const TextSpan(text: '\n'),
              TextSpan(children: _spans(context, markup.tail, regular)),
            ],
          ],
        ),
        key: const Key('hadith-text'),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.justify,
      ),
    );
  }

  /// [range] of the text as spans, each styled for its kind.
  List<InlineSpan> _spans(
    BuildContext context,
    HadithTextRange range,
    TextStyle base,
  ) {
    final colors = HadithReaderColors.of(context);
    final text = markup.text;
    final children = <InlineSpan>[];
    var cursor = range.start;

    void plain(int end) {
      if (end <= cursor) return;
      var run = text.substring(cursor, end);
      // The run's outer whitespace, never any span's.
      if (children.isEmpty) run = run.trimLeft();
      if (end == range.end) run = run.trimRight();
      if (run.isNotEmpty) children.add(TextSpan(text: run));
    }

    for (final span in markup.spansIn(range)) {
      if (span.start < cursor) continue;
      plain(span.start);
      final words = text.substring(span.start, span.end);
      final id = span.refId;
      children.add(switch (span.kind) {
        HadithSpanKind.narrator || HadithSpanKind.companion => TextSpan(
          text: words,
          style: TextStyle(
            color: span.kind == HadithSpanKind.companion
                ? colors.companion
                : colors.narrator,
            fontWeight: FontWeight.w700,
          ),
          recognizer: id == null
              ? null
              : (TapGestureRecognizer()
                  ..onTap = () => onNarratorTap(id, words)),
        ),
        HadithSpanKind.quran => TextSpan(
          text: words,
          style: TextStyle(color: colors.accent, fontWeight: FontWeight.w700),
        ),
        HadithSpanKind.gharib => TextSpan(
          text: words,
          style: TextStyle(color: colors.gharib),
          recognizer: id == null
              ? null
              : (TapGestureRecognizer()
                  ..onTap = () => _showGloss(context, words, gharibId: id)),
        ),
        HadithSpanKind.footnote => TextSpan(
          text: ' *',
          style: TextStyle(
            color: colors.accent,
            fontWeight: FontWeight.w700,
            fontSize: (base.fontSize ?? 22) * 0.8,
          ),
          recognizer: id == null
              ? null
              : (TapGestureRecognizer()
                  ..onTap = () => _showGloss(context, null, footnoteId: id)),
        ),
      });
      cursor = span.end;
    }
    plain(range.end);
    return children;
  }

  /// A rare word's meaning, or one of the edition's footnotes, in a short
  /// sheet over the reader.
  static Future<void> _showGloss(
    BuildContext context,
    String? word, {
    int? gharibId,
    int? footnoteId,
  }) async {
    final provider = context.read<HadithProvider>();
    final meaning = gharibId != null
        ? await provider.gharibMeaning(gharibId)
        : await provider.footnote(footnoteId!);
    if (!context.mounted || meaning == null) return;
    final colors = HadithReaderColors.of(context);
    final theme = Theme.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: SingleChildScrollView(
            key: const Key('hadith-gloss'),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.xl,
              AppSpacing.xl,
              AppSpacing.xxl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  word == null ? 'حاشية' : 'غريب الحديث',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.onSurfaceMuted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (word != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    word,
                    style: ReadingType.arabicTitle.copyWith(
                      color: colors.accent,
                      height: 1.6,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                SelectableText(
                  meaning,
                  style: ReadingType.arabic.copyWith(
                    color: colors.onSurface,
                    fontSize: 19,
                    height: 1.9,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
