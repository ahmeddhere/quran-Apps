import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/mushaf_colors.dart';
import '../../../quran/domain/surah.dart';

/// Whether a row's translation text is available yet.
///
/// [unavailable] means no translation is coming — none is selected, or the
/// edition list itself could not be reached — so the card shows the Arabic
/// alone rather than an endless shimmer.
enum TranslationRowStatus { ready, loading, failed, unavailable }

/// The gilt tone Mushaf verse markers carry, kept close to the paper in each
/// theme so it reads as ink on the page rather than a UI accent.
const Color _goldLight = Color(0xFFB58A34);
const Color _goldDark = Color(0xFFCBA75A);

Color _gold(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? _goldDark : _goldLight;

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

  /// The translation text, when [status] is [TranslationRowStatus.ready].
  final String? translation;
  final String? footnotes;

  final TranslationRowStatus status;

  /// Right-to-left script (Urdu, Persian, …) — sets the translation block's
  /// [Directionality].
  final bool isRtlTranslation;

  /// Retry loading this surah's translation, shown when [status] is failed.
  final VoidCallback? onRetry;

  /// When non-null, a surah header is drawn above this card.
  final Surah? surahHeader;

  const TranslatedAyahTile({
    super.key,
    required this.surah,
    required this.ayah,
    required this.arabic,
    required this.translation,
    required this.footnotes,
    required this.status,
    required this.isRtlTranslation,
    required this.onRetry,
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
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: 21,
                    height: 2,
                    fontWeight: FontWeight.w500,
                    color: mushaf.pageInk,
                  ),
                ),
                // No rule or translation block on an Arabic-only card.
                if (status != TranslationRowStatus.unavailable) ...[
                  const SizedBox(height: AppSpacing.lg),
                  _Rule(color: gold.withValues(alpha: 0.35)),
                  const SizedBox(height: AppSpacing.lg),
                  _translationBlock(theme, scheme, gold),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _translationBlock(ThemeData theme, ColorScheme scheme, Color gold) {
    switch (status) {
      case TranslationRowStatus.unavailable:
        return const SizedBox.shrink();
      case TranslationRowStatus.loading:
        return _ShimmerLines(color: scheme.outlineVariant);
      case TranslationRowStatus.failed:
        return Row(
          children: [
            Expanded(
              child: Text(
                "This translation isn't saved for offline reading yet.",
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            if (onRetry != null)
              TextButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        );
      case TranslationRowStatus.ready:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Directionality(
              textDirection: isRtlTranslation
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: Text(
                translation ?? '',
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontSize: 15.5,
                  height: 1.6,
                  color: scheme.onSurface,
                ),
              ),
            ),
            if (footnotes != null && footnotes!.trim().isNotEmpty)
              _Footnote(text: footnotes!.trim(), gold: gold),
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
      child: Text(
        '$ayah',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: gold,
        ),
      ),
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
        border: Border(
          left: BorderSide(color: gold.withValues(alpha: 0.5), width: 2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'NOTE',
            style: theme.textTheme.labelLarge?.copyWith(
              fontSize: 10,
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
    final revelation = surah.revelationType == RevelationType.medinan
        ? 'Madani'
        : 'Makki';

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
              Text('﴾', style: TextStyle(fontSize: 26, color: gold)),
              const SizedBox(width: AppSpacing.md),
              Flexible(
                child: Text(
                  surah.arabicName,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: 24,
                    color: mushaf.pageInk,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Text('﴿', style: TextStyle(fontSize: 26, color: gold)),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            surah.transliteration.toUpperCase(),
            style: theme.textTheme.labelLarge?.copyWith(
              fontSize: 12,
              letterSpacing: 2.5,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${surah.meaning}  ·  $revelation  ·  ${surah.ayahCount} verses',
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
              style: theme.textTheme.titleMedium?.copyWith(
                fontSize: 17,
                height: 1.8,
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
