import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/mushaf_colors.dart';
import '../../../../core/theme/reading_typography.dart';
import '../../../../l10n/l10n.dart';
import '../../../quran/domain/surah.dart';
import '../../../quran/presentation/quran_labels.dart';

/// Whether a row's translation text is available yet.
///
/// [unavailable] means no translation is coming — none is selected, or the
/// edition list itself could not be reached — so the card shows the Arabic
/// alone rather than an endless shimmer.
enum TranslationRowStatus { ready, loading, failed, unavailable }

/// One edition's block under an ayah: its text (or loading/failed state) and
/// an optional heading naming the edition, shown when several are selected.
class TranslationEntry {
  /// Heading naming the edition; null for a lone edition, which needs none.
  final String? label;
  final bool labelRtl;
  final TranslationRowStatus status;
  final String? text;
  final String? footnotes;
  final bool isRtl;
  final VoidCallback? onRetry;

  const TranslationEntry({
    required this.label,
    required this.labelRtl,
    required this.status,
    required this.text,
    required this.footnotes,
    required this.isRtl,
    required this.onRetry,
  });
}

/// The gilt tone Mushaf verse markers carry — the app's own gold
/// ([ColorScheme.secondary]), the same ornament the reader chrome and the
/// Hadith pages wear. It used to be a private `#B58A34` that measured under
/// 3:1 on the paper, too faint for the ayah numerals set in it.
Color _gold(BuildContext context) => Theme.of(context).colorScheme.secondary;

/// بِسْمِ ٱللَّٰهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ — shown at the head of every surah
/// except al-Fātiḥah (where it is verse 1) and at-Tawbah (which has none).
const String _basmala = 'بِسْمِ ٱللَّٰهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';

/// One verse in Translation Mode: a card carrying the ayah's gilt marker, the
/// Arabic, a rule, then the translation and any footnotes. A pure reading
/// card — nothing here is wired to audio.
class TranslatedAyahTile extends StatelessWidget {
  final int surah;
  final int ayah;
  final String arabic;

  /// One block per selected edition, in the order the reader chose them.
  /// Empty means no translation is coming, so the card shows the Arabic alone.
  final List<TranslationEntry> entries;

  /// When non-null, a surah header is drawn above this card.
  final Surah? surahHeader;

  const TranslatedAyahTile({
    super.key,
    required this.surah,
    required this.ayah,
    required this.arabic,
    required this.entries,
    required this.surahHeader,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mushaf = MushafColors.of(context);
    final gold = _gold(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (surahHeader != null) _SurahHeader(surah: surahHeader!, gold: gold),
        Container(
          margin: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: AppRadius.medium,
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _AyahMarker(ayah: ayah, gold: gold),
                    const Spacer(),
                    Text(
                      '$surah : $ayah',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  arabic,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.right,
                  style: ReadingType.arabic.copyWith(color: mushaf.pageInk),
                ),
                // No rule or translation block on an Arabic-only card.
                for (final entry in entries) ...[
                  const SizedBox(height: AppSpacing.lg),
                  _Rule(color: gold.withValues(alpha: 0.35)),
                  const SizedBox(height: AppSpacing.lg),
                  _translationBlock(context, theme, scheme, gold, entry),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _translationBlock(
    BuildContext context,
    ThemeData theme,
    ColorScheme scheme,
    Color gold,
    TranslationEntry entry,
  ) {
    final label = entry.label == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              entry.label!,
              textDirection: entry.labelRtl
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.primary,
              ),
            ),
          );
    final Widget body = _entryBody(context, theme, scheme, gold, entry);
    if (label == null) return body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: label,
        ),
        body,
      ],
    );
  }

  Widget _entryBody(
    BuildContext context,
    ThemeData theme,
    ColorScheme scheme,
    Color gold,
    TranslationEntry entry,
  ) {
    final onRetry = entry.onRetry;
    switch (entry.status) {
      case TranslationRowStatus.unavailable:
        return const SizedBox.shrink();
      case TranslationRowStatus.loading:
        return _ShimmerLines(color: scheme.outlineVariant);
      case TranslationRowStatus.failed:
        return Row(
          children: [
            Expanded(
              child: Text(
                context.l10n.translationNotSavedOffline,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            if (onRetry != null)
              TextButton(
                onPressed: onRetry,
                child: Text(context.l10n.commonTryAgain),
              ),
          ],
        );
      case TranslationRowStatus.ready:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Directionality(
              textDirection: entry.isRtl ? TextDirection.rtl : TextDirection.ltr,
              child: Text(
                entry.text ?? '',
                style: ReadingType.translation.copyWith(
                  color: scheme.onSurface,
                ),
              ),
            ),
            if (entry.footnotes != null && entry.footnotes!.trim().isNotEmpty)
              _Footnote(text: entry.footnotes!.trim(), gold: gold),
          ],
        );
    }
  }
}

/// The gilt circle that opens each verse card — the reading-list echo of the
/// Mushaf's own end-of-ayah roundel.
class _AyahMarker extends StatelessWidget {
  final int ayah;
  final Color gold;

  const _AyahMarker({required this.ayah, required this.gold});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: gold.withValues(alpha: 0.10),
        border: Border.all(color: gold.withValues(alpha: 0.55), width: 1.5),
      ),
      child: Text('$ayah', style: ReadingType.marker.copyWith(color: gold)),
    );
  }
}

class _Rule extends StatelessWidget {
  final Color color;

  const _Rule({required this.color});

  @override
  Widget build(BuildContext context) => Container(height: 1, color: color);
}

class _Footnote extends StatelessWidget {
  final String text;
  final Color gold;

  const _Footnote({required this.text, required this.gold});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: AppSpacing.md),
      padding: const EdgeInsets.only(left: AppSpacing.md),
      decoration: BoxDecoration(
        // The reading-order start edge, so the rule sits before the note in
        // an Arabic interface as it does in Somali and English.
        border: BorderDirectional(
          start: BorderSide(color: gold.withValues(alpha: 0.5), width: 2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.translationNoteLabel,
            style: theme.textTheme.labelSmall?.copyWith(
              letterSpacing: 1.5,
              color: gold,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

/// The band that opens each surah in the list — the surah's name framed in the
/// Mushaf's ornamental brackets, its meaning and length below, and the
/// Basmala where one belongs.
class _SurahHeader extends StatelessWidget {
  final Surah surah;
  final Color gold;

  const _SurahHeader({required this.surah, required this.gold});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mushaf = MushafColors.of(context);
    final showBasmala = surah.number != 1 && surah.number != 9;
    final revelation = surah.revelationType.label(context.l10n);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xxxl,
        AppSpacing.xl,
        AppSpacing.md,
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('﴾', style: ReadingType.ornament.copyWith(color: gold)),
              const SizedBox(width: AppSpacing.md),
              Flexible(
                child: Text(
                  surah.arabicName,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.center,
                  style: ReadingType.arabicTitle.copyWith(
                    color: mushaf.pageInk,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Text('﴿', style: ReadingType.ornament.copyWith(color: gold)),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            surah.transliteration.toUpperCase(),
            style: theme.textTheme.labelMedium?.copyWith(
              letterSpacing: 2.5,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            context.l10n.translationSurahHeader(
              surah.meaning,
              revelation,
              surah.ayahCount,
            ),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (showBasmala) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              _basmala,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.center,
              style: ReadingType.basmala.copyWith(
                color: mushaf.pageInk.withValues(alpha: 0.85),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Container(height: 1, width: 120, color: gold.withValues(alpha: 0.4)),
        ],
      ),
    );
  }
}

class _ShimmerLines extends StatelessWidget {
  final Color color;

  const _ShimmerLines({required this.color});

  @override
  Widget build(BuildContext context) {
    Widget bar(double widthFactor) => FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: widthFactor,
      child: Container(
        height: 11,
        margin: const EdgeInsets.only(bottom: 9),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [bar(0.98), bar(0.92), bar(0.55)],
    );
  }
}
