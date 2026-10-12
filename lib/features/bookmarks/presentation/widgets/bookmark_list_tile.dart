import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/relative_time.dart';
import '../../../../core/widgets/accent_tile.dart';
import '../../../../l10n/l10n.dart';
import '../../../quran/domain/surah.dart';
import '../../domain/bookmark.dart';

/// A saved bookmark: tap to open the page, swipe or tap ✕ to delete it.
///
/// Laid out as the two balanced columns the Surah index already uses, so a
/// bookmark reads as another entry in the same family of lists rather than as a
/// screen of its own invention. Latin name and position read left-to-right; the
/// Arabic name and the page read right-to-left, mirroring `SurahRow`.
///
/// The leading tile carries a bookmark glyph rather than a numeral: the number
/// that matters here is the page, and the page is already named on the right —
/// a numeral in the chip would state it twice and leave the row unlabelled as
/// to what kind of thing it is.
class BookmarkListTile extends StatelessWidget {
  final Bookmark bookmark;

  /// Resolved from the metadata cache by the list. Null when the database has
  /// no row for the bookmark's Surah, in which case the stored label carries
  /// the row on its own.
  final Surah? surah;

  final VoidCallback onTap;
  final VoidCallback onRemove;

  /// Fades and lifts the row in on its first build. Set only for a bookmark
  /// that was just saved — a row the list is merely re-rendering, or one
  /// scrolled back into view, must not re-animate.
  final bool animateIn;

  const BookmarkListTile({
    super.key,
    required this.bookmark,
    required this.surah,
    required this.onTap,
    required this.onRemove,
    this.animateIn = false,
  });

  /// The Latin title of the row: the Surah's transliteration, falling back to
  /// the label stored with the bookmark and then to the page itself, so a row
  /// is never blank whatever the lookup returns.
  String _title(AppLocalizations l10n) =>
      surah?.transliteration.isNotEmpty == true
      ? surah!.transliteration
      : (bookmark.label?.isNotEmpty == true
            ? bookmark.label!
            : l10n.commonPageNumber(bookmark.pageNumber));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final title = theme.textTheme.titleMedium;

    return Dismissible(
      key: ValueKey('bookmark_${bookmark.pageNumber}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onRemove(),
      background: _DismissBackground(scheme: scheme),
      child: _EnterTransition(
        enabled: animateIn,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSizes.indexRowHeight,
              ),
              child: Padding(
                // Directional so the row keeps its start edge under an RTL
                // locale; end is trimmed because the ✕ button carries its own
                // padding to the 48dp target.
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.xl,
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                ),
                child: Row(
                  children: [
                    AccentTile(
                      child: Icon(
                        FlutterRemix.bookmark_fill,
                        size: AppIconSize.listInline,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(
                      child: MergeSemantics(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _title(context.l10n),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: title?.copyWith(color: scheme.onSurface),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              context.l10n.bookmarkAyahJuzAge(
                                bookmark.ayahNumber,
                                bookmark.juzNumber,
                                RelativeTime.format(
                                  context.l10n,
                                  bookmark.createdAt,
                                ),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    MergeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (surah != null)
                            Text(
                              surah!.arabicName,
                              // The name is Arabic; its own direction keeps the
                              // glyphs ordered correctly however the row around
                              // it is laid out.
                              textDirection: TextDirection.rtl,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: title?.copyWith(color: scheme.onSurface),
                            ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            context.l10n.commonPageNumber(bookmark.pageNumber),
                            style: muted,
                          ),
                        ],
                      ),
                    ),
                    // The whole row opens the page, so the ✕ needs to be
                    // unmistakably its own target: a full 48dp square, not an
                    // icon sitting in the row's ink.
                    IconButton(
                      icon: const Icon(FlutterRemix.close_line),
                      iconSize: AppIconSize.listInline,
                      tooltip: context.l10n.bookmarkRemove,
                      color: scheme.onSurfaceVariant,
                      onPressed: onRemove,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The red ground revealed by swiping a row away.
///
/// Both the word and the glyph are set in `onErrorContainer`: the list's own
/// ink all but disappears against the container colour.
class _DismissBackground extends StatelessWidget {
  final ColorScheme scheme;

  const _DismissBackground({required this.scheme});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.xl,
        ),
        child: Row(
          // The label rides the edge the row is travelling toward, in either
          // reading direction.
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              context.l10n.commonDelete,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: scheme.onErrorContainer),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(FlutterRemix.delete_bin_line, color: scheme.onErrorContainer),
          ],
        ),
      ),
    );
  }
}

/// Fades a newly saved row in and settles it down into place.
///
/// A row that simply exists on the next frame reads as a redraw; the short lift
/// says a thing arrived, and where from. It runs once, on mount, and never
/// again — the parent only enables it for a bookmark it has not shown before.
class _EnterTransition extends StatefulWidget {
  final bool enabled;
  final Widget child;

  const _EnterTransition({required this.enabled, required this.child});

  @override
  State<_EnterTransition> createState() => _EnterTransitionState();
}

class _EnterTransitionState extends State<_EnterTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.standard,
    // Already finished when there is nothing to animate, so the row is simply
    // painted at rest.
    value: widget.enabled ? 0 : 1,
  );

  late final CurvedAnimation _curve = CurvedAnimation(
    parent: _controller,
    curve: AppMotion.enter,
  );

  @override
  void initState() {
    super.initState();
    if (widget.enabled) _controller.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduced motion means no movement, not a missing row: the controller is
    // driven straight to its end state instead.
    if (AppMotion.duration(context, AppMotion.standard) == Duration.zero) {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _curve,
      child: SizeTransition(
        sizeFactor: _curve,
        // Grows downward from the top edge, so the rows below are pushed away
        // rather than the new row expanding from its own middle.
        alignment: Alignment.topCenter,
        child: widget.child,
      ),
    );
  }
}
