import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/constants/mushaf.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/arabic_text.dart';
import '../../domain/surah.dart';
import 'surah_row.dart';

/// Compact results panel that drops down beneath the index's inline search
/// bar — the same "results float over the content, not replace it" pattern
/// the reader's own search uses.
///
/// Matching runs synchronously on every keystroke: filtering 114 Surahs is
/// cheap enough that there is nothing to defer to a debounce.
class SurahSearchResults extends StatelessWidget {
  final String query;
  final List<Surah> surahs;

  /// A direct "go to page N" jump — plain page navigation.
  final ValueChanged<int> onSelectPage;

  /// A matched Surah row — a whole-Surah selection, the same as tapping it in
  /// the Surahs tab, so Subac begins at its ayah 1.
  final ValueChanged<Surah> onSelectSurah;

  const SurahSearchResults({
    super.key,
    required this.query,
    required this.surahs,
    required this.onSelectPage,
    required this.onSelectSurah,
  });

  /// Arabic is compared through [ArabicText.normalize], the same folding
  /// verse search uses, so "الرحمن" matches the vocalised "ٱلرَّحْمَٰن".
  List<Surah> _matching(String trimmed) {
    final lower = trimmed.toLowerCase();
    final normalized = ArabicText.normalize(trimmed);
    return surahs
        .where(
          (surah) =>
              surah.transliteration.toLowerCase().contains(lower) ||
              surah.meaning.toLowerCase().contains(lower) ||
              ArabicText.normalize(surah.arabicName).contains(normalized) ||
              surah.number.toString() == trimmed,
        )
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final trimmed = query.trim();
    final pageNumber = int.tryParse(trimmed);
    final matches = _matching(trimmed);
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: scheme.surface,
      elevation: 6,
      // Material 3 tints an elevated surface toward the primary; a flat
      // surface colour reads truer against the index's own list below it.
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.black.withValues(alpha: 0.28),
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(AppRadius.md),
        ),
      ),
      child: ListView(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        children: [
          if (pageNumber != null && Mushaf.containsPage(pageNumber)) ...[
            ListTile(
              // The same glyph the reader's "Go To Page" carries, so the
              // direct jump is recognisable wherever it is offered.
              leading: const Icon(FlutterRemix.book_2_line),
              title: Text('Go to page $pageNumber'),
              onTap: () => onSelectPage(pageNumber),
            ),
            if (matches.isNotEmpty) const Divider(height: 1),
          ],
          if (matches.isEmpty && pageNumber == null) const _NoMatches(),
          for (final surah in matches) ...[
            SurahRow(surah: surah, onTap: () => onSelectSurah(surah)),
            if (surah != matches.last) const Divider(height: 1),
          ],
        ],
      ),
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
              'No matching surah',
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
          ),
        ],
      ),
    );
  }
}
