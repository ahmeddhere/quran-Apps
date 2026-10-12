import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/mushaf_colors.dart';
import '../../../core/theme/reading_typography.dart';
import '../../../core/utils/keep_screen_awake.dart';
import '../../../core/widgets/app_menu_sheet.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../hadith/presentation/hadith_reader_colors.dart';
import '../data/adkar_audio_config.dart';
import '../domain/adkar.dart';
import 'adkar_provider.dart';
import 'widgets/adkar_audio_player_bar.dart';
import 'widgets/adkar_counter_bar.dart';

/// One Dua's dhikr, read, listened to, and counted one at a time — laid out
/// the way `HadithPage` reads a hadith: a full-bleed paper page in
/// [HadithReaderColors], right-to-left, swiped through with a [PageView]
/// (the next dhikr comes in from the left, as the next hadith and the next
/// Mushaf page do — a left-to-right swipe moves on), with
/// the Dua's name and the dhikr's position heading each page and the text
/// itself set large below it. No card around the text — the page *is* the
/// card, exactly as in the Hadith reader.
///
/// What Hadith has no need for floats at the foot instead of its nav: the
/// recitation transport (streamed from hisnmuslim.com — nothing plays
/// offline) and [AdkarCounterBar], the one control a reader touches dozens
/// of times per Dua. Tapping it counts; reaching a dhikr's target turns to
/// the next page after a short beat, but a swipe always overrides that.
///
/// Every opening is a fresh start: the Dua's first dhikr, every counter
/// back at zero. [initialDhikrId], set when opened from Search, jumps
/// straight to that dhikr instead (its counts are left as they are).
class AdkarReaderScreen extends StatefulWidget {
  final AdkarCategory category;
  final int? initialDhikrId;

  const AdkarReaderScreen({
    super.key,
    required this.category,
    this.initialDhikrId,
  });

  static Future<void> show(
    BuildContext context, {
    required AdkarCategory category,
    int? initialDhikrId,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AdkarReaderScreen(
          category: category,
          initialDhikrId: initialDhikrId,
        ),
      ),
    );
  }

  @override
  State<AdkarReaderScreen> createState() => _AdkarReaderScreenState();
}

class _AdkarReaderScreenState extends State<AdkarReaderScreen> {
  static const double _minFontScale = 0.75;
  static const double _maxFontScale = 1.75;
  static const double _fontScaleStep = 0.15;

  late int _index;
  late final PageController _controller;
  double _fontScale = 1;

  final AudioPlayer _audioPlayer = AudioPlayer();
  int? _loadedDhikrId;

  List<AdkarDhikr> get _items => widget.category.items;

  @override
  void initState() {
    super.initState();
    // A fresh start every time: the first dhikr, counters at zero — unless
    // a specific dhikr was asked for.
    final target = widget.initialDhikrId;
    if (target == null) {
      // After the first frame: the reset notifies the provider's
      // listeners, which can't happen while this screen is still building.
      final provider = context.read<AdkarProvider>();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) provider.resetCategory(widget.category);
      });
    }
    final found = target == null ? 0 : _items.indexWhere((d) => d.id == target);
    _index = found.clamp(0, _items.length - 1);
    _controller = PageController(initialPage: _index);
    unawaited(_loadAudioForCurrentDhikr());
  }

  @override
  void dispose() {
    _controller.dispose();
    unawaited(_audioPlayer.dispose());
    super.dispose();
  }

  /// Loads the current dhikr's recitation into the shared player, if it
  /// isn't there already — called on every page change rather than kept
  /// per-dhikr, so swiping through a Dua doesn't leave several players
  /// running behind it.
  Future<void> _loadAudioForCurrentDhikr() async {
    final dhikr = _items[_index];
    if (_loadedDhikrId == dhikr.id) return;
    _loadedDhikrId = dhikr.id;
    await _audioPlayer.stop();
    final filename = dhikr.audioFilename;
    if (filename == null) return;
    try {
      await _audioPlayer.setUrl(
        AdkarAudioConfig.dev.urlFor(filename).toString(),
      );
    } catch (_) {
      // Left idle: the transport disables its own scrubber/play affordance
      // once duration stays at zero, which is enough of a signal without a
      // separate error state.
    }
  }

  void _onPageChanged(int index) {
    HapticFeedback.selectionClick();
    setState(() => _index = index);
    unawaited(_loadAudioForCurrentDhikr());
  }

  /// Only a neighbour is animated to — the same rule as `HadithPage._jumpTo`:
  /// a restart from deep in a long Dua jumps rather than scrolling past
  /// every dhikr on the way back.
  void _goTo(int index) {
    if (index < 0 || index >= _items.length || index == _index) return;
    if ((index - _index).abs() > 1) {
      _controller.jumpToPage(index);
      return;
    }
    unawaited(
      _controller.animateToPage(
        index,
        duration: AppMotion.duration(context, AppMotion.slow),
        curve: AppMotion.enter,
      ),
    );
  }

  /// Counts one repeat of the dhikr on screen. Once it reaches its target,
  /// turns to the next dhikr after a short beat (so the completed count
  /// registers before the page moves) — unless the reader has already
  /// swiped elsewhere in that beat. On the Dua's last dhikr it stays put.
  void _count(AdkarProvider provider) {
    final dhikr = _items[_index];
    final key = AdkarProvider.keyFor(widget.category.id, dhikr.id);
    final target = dhikr.count;
    if (target != null && provider.getCount(key) >= target) return;
    final completed = provider.incrementDhikr(widget.category, dhikr);
    HapticFeedback.selectionClick();
    if (!completed) return;
    HapticFeedback.mediumImpact();
    final from = _index;
    if (from >= _items.length - 1) return;
    Future.delayed(const Duration(milliseconds: 380), () {
      if (!mounted || _index != from) return;
      _goTo(from + 1);
    });
  }

  void _setFontScale(double scale) =>
      setState(() => _fontScale = scale.clamp(_minFontScale, _maxFontScale));

  Future<void> _confirmRestart(AdkarProvider provider) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.adkarRestartDuaQuestion),
        content: Text(context.l10n.adkarRestartDuaBody(widget.category.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(context.l10n.commonRestart),
          ),
        ],
      ),
    );
    if (!mounted || !(confirmed ?? false)) return;
    provider.resetCategory(widget.category);
    _goTo(0);
  }

  void _share(AdkarDhikr dhikr) {
    unawaited(
      SharePlus.instance.share(
        ShareParams(text: '${dhikr.text}\n\n${widget.category.name}'),
      ),
    );
  }

  Future<void> _openMenu(AdkarProvider provider) {
    final dhikr = _items[_index];
    final favorited = provider.isFavoriteCategory(widget.category.id);
    return showAppMenu(
      context,
      sectionsBuilder: (context) => [
        AppMenuSection(
          entries: [
            AppMenuEntry(
              // Favoriting is at the Dua (category) level throughout this
              // feature — see AdkarProvider.isFavoriteCategory — so this
              // favorites the whole Dua currently open, not just the dhikr
              // on screen, matching the star on its row in "All Dhikr".
              icon: favorited
                  ? FlutterRemix.heart_3_fill
                  : FlutterRemix.heart_3_line,
              label: context.l10n.adkarFavoriteThisDua,
              toggled: favorited,
              onSelected: () =>
                  provider.toggleCategoryFavorite(widget.category.id),
            ),
            AppMenuEntry(
              icon: FlutterRemix.share_forward_line,
              label: context.l10n.adkarShareThisDhikr,
              onSelected: () => _share(dhikr),
            ),
            AppMenuEntry(
              icon: FlutterRemix.refresh_line,
              label: context.l10n.adkarRestartDua,
              onSelected: () => unawaited(_confirmRestart(provider)),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdkarProvider>();
    final colors = HadithReaderColors.of(context);
    final dhikr = _items[_index];
    final count = provider.getCount(
      AdkarProvider.keyFor(widget.category.id, dhikr.id),
    );
    final hasAudio = dhikr.audioFilename != null;
    final footerHeight =
        AdkarCounterBar.height +
        (hasAudio ? AdkarAudioPlayerBar.height + AppSpacing.md : 0) +
        AppSpacing.xl * 2 +
        MediaQuery.paddingOf(context).bottom;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: KeepScreenAwake(
        child: Scaffold(
          appBar: AppBar(
            actions: [
              IconButton(
                icon: const Icon(FlutterRemix.font_size_2),
                tooltip: context.l10n.commonIncreaseTextSize,
                onPressed: _fontScale < _maxFontScale
                    ? () => _setFontScale(_fontScale + _fontScaleStep)
                    : null,
              ),
              IconButton(
                icon: const Icon(FlutterRemix.font_size),
                tooltip: context.l10n.commonDecreaseTextSize,
                onPressed: _fontScale > _minFontScale
                    ? () => _setFontScale(_fontScale - _fontScaleStep)
                    : null,
              ),
              IconButton(
                icon: Icon(
                  provider.showTranslation
                      ? FlutterRemix.global_fill
                      : FlutterRemix.global_line,
                ),
                tooltip: provider.showTranslation
                    ? context.l10n.commonHideTranslation
                    : context.l10n.commonShowTranslation,
                onPressed: provider.toggleShowTranslation,
              ),
              IconButton(
                icon: const Icon(FlutterRemix.more_2_line),
                tooltip: context.l10n.commonMore,
                onPressed: () => _openMenu(provider),
              ),
            ],
          ),
          body: SheetBody(
            color: MushafColors.of(context).pageBackground,
            child: Stack(
              children: [
                PageView.builder(
                  key: const Key('adkar-reader-page-view'),
                  controller: _controller,
                  itemCount: _items.length,
                  onPageChanged: _onPageChanged,
                  itemBuilder: (context, index) => _DhikrPage(
                    categoryName: widget.category.name,
                    dhikr: _items[index],
                    position: index + 1,
                    total: _items.length,
                    fontScale: _fontScale,
                    showTranslation: provider.showTranslation,
                    bottomInset: footerHeight,
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: _Footer(
                    colors: colors,
                    children: [
                      if (hasAudio) ...[
                        // Media transport stays left-to-right even on this
                        // right-to-left page — time runs left to right and
                        // rewind points left in every player, Arabic ones
                        // included.
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: AdkarAudioPlayerBar(player: _audioPlayer),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      AdkarCounterBar(
                        count: count,
                        target: dhikr.count,
                        onCount: () => _count(provider),
                        onUndo: count > 0
                            ? () => provider.decrementDhikr(
                                widget.category,
                                dhikr,
                              )
                            : null,
                        onReset: count > 0
                            ? () => provider.resetDhikr(widget.category, dhikr)
                            : null,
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

/// The controls floating over the page's foot, on a short fade into the
/// paper colour so text scrolling beneath them dissolves rather than
/// colliding with the counter's edge.
class _Footer extends StatelessWidget {
  final HadithReaderColors colors;
  final List<Widget> children;

  const _Footer({required this.colors, required this.children});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.surface.withValues(alpha: 0), colors.surface],
          stops: const [0, 0.28],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.xl,
            AppSpacing.xl,
            AppSpacing.xl,
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: children),
        ),
      ),
    );
  }
}

/// One dhikr's page — the Adkar twin of `HadithPage`'s `_HadithCard`: the
/// Dua's name as the heading, its position beneath in the muted ink the
/// hadith number line uses, then the text itself.
class _DhikrPage extends StatelessWidget {
  final String categoryName;
  final AdkarDhikr dhikr;
  final int position;
  final int total;
  final double fontScale;
  final bool showTranslation;
  final double bottomInset;

  const _DhikrPage({
    required this.categoryName,
    required this.dhikr,
    required this.position,
    required this.total,
    required this.fontScale,
    required this.showTranslation,
    required this.bottomInset,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final translation = dhikr.translation;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.md,
        AppSpacing.xl,
        bottomInset,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            categoryName,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            style: theme.textTheme.titleLarge?.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            context.l10n.adkarDhikrPosition(position, total),
            // A localized label on the right-to-left page: "Dhikr 1 of 33"
            // still reads left-to-right in Somali and English.
            textDirection: context.interfaceDirection,
            textAlign: TextAlign.right,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceMuted,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          SelectionArea(
            child: Text(
              dhikr.text,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              style: ReadingType.arabicStrong.copyWith(
                color: colors.onSurface,
                fontSize: ReadingType.arabicStrong.fontSize! * fontScale,
              ),
            ),
          ),
          if (showTranslation && translation != null) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              translation,
              // Explicit: English with an embedded Arabic glyph (ﷺ) would
              // otherwise be reordered around it by the page's RTL base.
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colors.onSurface,
                height: 1.6,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
