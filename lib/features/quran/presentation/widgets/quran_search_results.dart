import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/mushaf_colors.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/ayah.dart';
import '../../domain/surah.dart';

/// Compact results panel that drops down beneath the reader's search bar.
///
/// It sizes itself to its content (capped by the caller) so the Mushaf page
/// stays visible underneath — searching never replaces the reader.
///
/// It is painted in the reader bar's own colour and rounded only at the
/// bottom, so it reads as the bar itself extending downward — the same
/// reasoning as the ⋮ menu, which drops out of the same edge.
class QuranSearchResults extends StatelessWidget {
  final List<Ayah> results;
  final bool isSearching;

  /// Used to label each hit with the Surah it comes from.
  final List<Surah> surahs;

  final ValueChanged<Ayah> onSelect;

  const QuranSearchResults({
    super.key,
    required this.results,
    required this.isSearching,
    required this.surahs,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: MushafColors.of(context).readerBar,
      elevation: 6,
      // Material 3 tints an elevated surface toward the primary; over the
      // reader's neutral grey that shows up as a green cast.
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.black.withValues(alpha: 0.28),
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(AppRadius.md),
        ),
      ),
      child: switch ((isSearching, results.isEmpty)) {
        (true, _) => const _Centered(child: CircularProgressIndicator()),
        (false, true) => const _NoMatches(),
        (false, false) => _ResultList(
          results: results,
          surahs: surahs,
          onSelect: onSelect,
        ),
      },
    );
  }
}

class _ResultList extends StatelessWidget {
  final List<Ayah> results;
  final List<Surah> surahs;
  final ValueChanged<Ayah> onSelect;

  const _ResultList({
    required this.results,
    required this.surahs,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Built once per list rather than scanned per row: a query can return
    // hundreds of hits, and each was walking all 114 Surahs to find its name.
    final names = {for (final surah in surahs) surah.number: surah};

    return ListView.separated(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      itemCount: results.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final ayah = results[index];
        final surah = names[ayah.surahId];
        return ListTile(
          dense: true,
          onTap: () => onSelect(ayah),
          title: Text(
            ayah.text,
            textDirection: TextDirection.rtl,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            // Arabic sits optically smaller than Latin at the same point size
            // and its diacritics need room above and below the baseline, so
            // the verse is set a step up with generous leading.
            style: theme.textTheme.bodyLarge?.copyWith(
              color: scheme.onSurface,
              height: 1.9,
            ),
          ),
          subtitle: Text(
            '${surah?.transliteration ?? context.l10n.commonSurahTitle('${ayah.surahId}')}'
            ' · ${ayah.surahId}:${ayah.ayahNumber}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        );
      },
    );
  }
}

class _NoMatches extends StatelessWidget {
  const _NoMatches();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.xl,
        horizontal: AppSpacing.xxl,
      ),
      child: Row(
        children: [
          Icon(FlutterRemix.search_eye_line, color: muted),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              context.l10n.searchNoMatchingVerses,
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _Centered extends StatelessWidget {
  final Widget child;

  const _Centered({required this.child});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
    child: Center(child: child),
  );
}
