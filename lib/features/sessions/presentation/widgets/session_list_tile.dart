import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/accent_tile.dart';
import '../../../../core/widgets/status_pill.dart';
import '../../../../l10n/l10n.dart';
import '../../../quran/domain/surah.dart';
import '../../../settings/presentation/settings_labels.dart';
import '../../domain/reading_session.dart';

/// One row in the Sessions list: title, where it last left off, when, and
/// its reading-mode badge. Swipe or long-press to delete, tap to
/// resume — the same gestures `BookmarkListTile` and the tag rows use.
///
/// A Hadith session ([ReadingSession.isHadith]) swaps the Mushaf details for
/// its own: [hadithLabel] as where it left off, and a "Hadith" badge in place of the reading mode's.
/// A Fiqh session ([ReadingSession.isFiqh]) likewise shows its book and
/// section, and a "Fiqh" badge.
class SessionListTile extends StatelessWidget {
  final ReadingSession session;

  /// The Surah the session's [ReadingSession.lastSurah] resolves to, for its
  /// display name — null shows the bare number instead.
  final Surah? surah;

  /// Where a Hadith session left off, e.g. "Hadith 12" — ignored for a
  /// Mushaf session. Null while it is still being looked up.
  final String? hadithLabel;

  final VoidCallback onTap;
  final VoidCallback onDelete;

  const SessionListTile({
    super.key,
    required this.session,
    required this.surah,
    this.hadithLabel,
    required this.onTap,
    required this.onDelete,
  });

  /// Holding a session asks before deleting it, the same outcome as the swipe.
  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(session.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(context.l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed == true) onDelete();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isActive = session.isActive;
    final surahLabel = surah?.transliteration;
    final fiqh = session.fiqh;
    final location = switch (session.kind) {
      SessionKind.hadith => hadithLabel ?? '',
      SessionKind.fiqh => [
        fiqh!.bookTitle,
        if (fiqh.entryTitle case final entry? when entry.isNotEmpty) entry,
      ].join(' · '),
      SessionKind.mushaf =>
        '${surahLabel != null ? '$surahLabel ' : ''}'
            '${session.lastSurah}:${session.lastAyah}',
    };

    return Dismissible(
      key: ValueKey('session_${session.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        color: scheme.errorContainer,
        child: Icon(
          FlutterRemix.delete_bin_line,
          color: scheme.onErrorContainer,
        ),
      ),
      onDismissed: (_) => onDelete(),
      child: Material(
        color: isActive
            ? scheme.primary.withValues(alpha: 0.08)
            : scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: AppRadius.medium,
        child: InkWell(
          onTap: onTap,
          onLongPress: () => _confirmDelete(context),
          borderRadius: AppRadius.medium,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: [
                AccentTile(
                  child: Icon(
                    FlutterRemix.book_mark_line,
                    size: AppIconSize.listInline,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              session.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: isActive
                                    ? scheme.primary
                                    : scheme.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (isActive) ...[
                            const SizedBox(width: AppSpacing.sm),
                            StatusPill(
                              label: context.l10n.sessionsActive,
                              tone: StatusTone.primary,
                              filled: true,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '${location.isEmpty ? '' : '$location • '}'
                        '${relativeTime(context.l10n, session.lastReadAt)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      StatusPill(
                        label: switch (session.kind) {
                          SessionKind.hadith => context.l10n.commonHadith,
                          SessionKind.fiqh => context.l10n.fiqhNavLabel,
                          SessionKind.mushaf => session.readingMode.label(
                            context.l10n,
                          ),
                        },
                      ),
                    ],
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

/// "2h ago" / "3d ago" style, coarse enough that this never needs a ticker to
/// stay accurate while the list sits on screen.
String relativeTime(AppLocalizations l10n, DateTime time) {
  final diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) return l10n.commonJustNowCapital;
  if (diff.inMinutes < 60) return l10n.commonMinutesAgo(diff.inMinutes);
  if (diff.inHours < 24) return l10n.commonHoursAgo(diff.inHours);
  if (diff.inDays < 7) return l10n.commonDaysAgo(diff.inDays);
  if (diff.inDays < 30) return l10n.commonWeeksAgo(diff.inDays ~/ 7);
  return l10n.commonMonthsAgo(diff.inDays ~/ 30);
}
