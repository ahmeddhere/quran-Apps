import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/constants/mushaf.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/directional_icons.dart';
import '../../../../core/theme/mushaf_colors.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/ayah.dart';
import '../../domain/surah.dart';
import '../quran_labels.dart';

/// The Mushaf search's hits, in a [ReaderSearchPanel].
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
  Widget build(BuildContext context) => ReaderSearchPanel(
    isSearching: isSearching,
    isEmpty: results.isEmpty,
    emptyMessage: context.l10n.searchNoMatchingVerses,
    child: _ResultList(results: results, surahs: surahs, onSelect: onSelect),
  );
}

/// What the Mushaf search shows for a page number: one row that turns to
/// [page] — named with the Surah it opens on — or, outside the Mushaf's
/// pages, the valid range in place of a row to tap.
class QuranPageJumpResult extends StatelessWidget {
  final int page;

  /// The Surah [page] opens on; null for a page outside the Mushaf.
  final String? surahName;

  final ValueChanged<int> onSelect;

  const QuranPageJumpResult({
    super.key,
    required this.page,
    required this.surahName,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final valid = Mushaf.containsPage(page);
    return ReaderSearchPanel(
      isSearching: false,
      isEmpty: false,
      emptyMessage: '',
      child: ListTile(
        key: const Key('quran-page-jump'),
        dense: true,
        enabled: valid,
        onTap: valid ? () => onSelect(page) : null,
        leading: Icon(
          valid
              ? FlutterRemix.file_list_3_line
              : FlutterRemix.error_warning_line,
          color: valid ? scheme.onSurface : scheme.error,
        ),
        title: Text(
          valid
              ? localizeDigits(l10n.commonPageNumber(page), l10n)
              : localizeDigits(
                  l10n.goToPageRange(Mushaf.firstPage, Mushaf.lastPage),
                  l10n,
                ),
          style: theme.textTheme.bodyLarge?.copyWith(
            color: valid ? scheme.onSurface : scheme.error,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: valid && surahName != null
            ? Text(
                surahName!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              )
            : null,
        trailing: valid
            ? Icon(
                DirectionalIcons.forwardChevron,
                color: scheme.onSurfaceVariant,
              )
            : null,
      ),
    );
  }

  /// The page number [query] names — digits alone, Western or Arabic-Indic —
  /// or null for any other search.
  static int? pageIn(String query) {
    final buffer = StringBuffer();
    for (final rune in query.trim().runes) {
      if (rune >= 0x30 && rune <= 0x39) {
        buffer.writeCharCode(rune);
      } else if (rune >= 0x660 && rune <= 0x669) {
        buffer.writeCharCode(rune - 0x660 + 0x30);
      } else if (rune >= 0x6F0 && rune <= 0x6F9) {
        buffer.writeCharCode(rune - 0x6F0 + 0x30);
      } else {
        return null;
      }
    }
    // Four digits at most: past that it is no page, just a long number.
    if (buffer.isEmpty || buffer.length > 4) return null;
    return int.parse(buffer.toString());
  }
}

/// Compact results panel that drops down beneath a reader's search bar.
///
/// It sizes itself to its content (capped by the caller) so the Mushaf page
/// stays visible underneath — searching never replaces the reader.
///
/// It is painted in the reader bar's own colour and rounded only at the
/// bottom, so it reads as the bar itself extending downward — the same
/// reasoning as the ⋮ menu, which drops out of the same edge.
class ReaderSearchPanel extends StatelessWidget {
  final bool isSearching;
  final bool isEmpty;
  final String emptyMessage;

  /// The list of hits — shrink-wrapped.
  final Widget child;

  const ReaderSearchPanel({
    super.key,
    required this.isSearching,
    required this.isEmpty,
    required this.emptyMessage,
    required this.child,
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
      child: switch ((isSearching, isEmpty)) {
        (true, _) => const _Centered(child: CircularProgressIndicator()),
        (false, true) => _NoMatches(message: emptyMessage),
        (false, false) => child,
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
  final String message;

  const _NoMatches({required this.message});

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
              message,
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
