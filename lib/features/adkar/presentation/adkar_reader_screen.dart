import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';

import '../../../core/audio/audio_format_policy.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/mushaf_colors.dart';
import '../../../core/theme/reader_chrome_tokens.dart';
import '../../../core/theme/reading_typography.dart';
import '../../../core/widgets/draggable_player.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../activity/presentation/activity_provider.dart';
import '../../hadith/presentation/hadith_reader_colors.dart';
import '../../quran/presentation/widgets/glass_app_bar.dart';
import '../../quran/presentation/widgets/immersive_quick_actions.dart';
import '../../settings/presentation/widgets/app_bar_theme_toggle.dart';
import '../data/adkar_audio_config.dart';
import '../domain/adhkar_routine.dart';
import '../domain/adkar.dart';
import 'adkar_provider.dart';
import 'widgets/adkar_audio_player_bar.dart';

/// One Dua, read top to bottom on a single continuous page — laid out the
/// way `HadithPage` reads a hadith: a full-bleed paper page in
/// [HadithReaderColors], right-to-left, the Dua's name heading it and every
/// dhikr below in order, each with its position (and how many times it is
/// said) above the text itself set large. No card around the text — the
/// page *is* the card, exactly as in the Hadith reader.
///
/// Nothing on the page asks to be tapped: there is no counter and no
/// tap-to-advance — the reader just scrolls. The one floating control is
/// the round headphone button at the bottom-left, which opens
/// [AdkarAudioPlayerBar] at the page's foot. Play recites the whole Dua from
/// its first dhikr to its last (streamed from hisnmuslim.com — nothing plays
/// offline), the page following along.
///
/// [initialDhikrId], set when opened from Search, scrolls straight to that
/// dhikr.
///
/// [dailyAdhkar] is the Morning/Evening Adhkar page (see `AdhkarRoutine`):
/// the Arabic alone, one dhikr after another with only a line between them
/// — no translation toggle and no recitation — and the book it comes from
/// under the heading.
class AdkarReaderScreen extends StatefulWidget {
  final AdkarCategory category;
  final int? initialDhikrId;
  final bool dailyAdhkar;

  const AdkarReaderScreen({
    super.key,
    required this.category,
    this.initialDhikrId,
    this.dailyAdhkar = false,
  });

  static Future<void> show(
    BuildContext context, {
    required AdkarCategory category,
    int? initialDhikrId,
    bool dailyAdhkar = false,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AdkarReaderScreen(
          category: category,
          initialDhikrId: initialDhikrId,
          dailyAdhkar: dailyAdhkar,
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

  late final List<GlobalKey> _itemKeys;
  double _fontScale = 1;

  // `handleInterruptions: false`: left on, just_audio pauses for a call and
  // then resumes itself when it ends. A call pauses this recitation and it
  // stays paused until the reader presses play — see [_listenForCalls].
  final AudioPlayer _audioPlayer = AudioPlayer(handleInterruptions: false);
  StreamSubscription<AudioInterruptionEvent>? _callSub;
  StreamSubscription<int?>? _currentIndexSub;
  StreamSubscription<PlayerState>? _playerStateSub;

  /// Index into [_items] of each entry of the loaded playlist — which skips
  /// any dhikr with no recorded audio.
  List<int> _playlist = const [];
  int? _playlistIndex;
  bool _stopped = true;

  /// Whether the player bar is open in place of the headphone button.
  bool _barShown = false;

  List<AdkarDhikr> get _items => widget.category.items;

  /// The dhikr being recited, if any — marked on the page.
  int? get _playingIndex {
    final index = _playlistIndex;
    if (_stopped || index == null || index >= _playlist.length) return null;
    return _playlist[index];
  }

  @override
  void initState() {
    super.initState();
    _itemKeys = List.generate(_items.length, (_) => GlobalKey());
    final target = widget.initialDhikrId;
    final found = target == null
        ? -1
        : _items.indexWhere((d) => d.id == target);
    if (found > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final itemContext = _itemKeys[found].currentContext;
        if (mounted && itemContext != null) {
          unawaited(Scrollable.ensureVisible(itemContext));
        }
      });
    }
    _currentIndexSub = _audioPlayer.currentIndexStream.listen((index) {
      if (!mounted) return;
      setState(() => _playlistIndex = index);
      if (!_stopped) _followPlayback(index);
    });
    _playerStateSub = _audioPlayer.playerStateStream.listen((state) {
      final stopped =
          state.processingState == ProcessingState.idle ||
          state.processingState == ProcessingState.completed;
      if (mounted && stopped != _stopped) setState(() => _stopped = stopped);
    });
    unawaited(_listenForCalls());
    _restartChromeAutoHide();
    _activity = ActivityProvider.maybeOf(context);
    if (_activity != null && _items.isNotEmpty) {
      _dwellTicker = Timer.periodic(const Duration(seconds: 1), (_) {
        _tickDwell();
      });
    }
  }

  // ── Activity Report ──────────────────────────────────────────────────
  //
  // The page has no counter, so a dhikr counts as said once it has been on
  // screen — app in front, nothing covering the page — for
  // [ActivityProvider.adkarDwellSeconds]. Scrolling past one doesn't.

  ActivityProvider? _activity;
  Timer? _dwellTicker;
  final Map<int, int> _seenSeconds = {};
  final Set<int> _credited = {};

  void _tickDwell() {
    final activity = _activity;
    if (activity == null || !mounted) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final top = GlassAppBar.heightOf(context);
    final bottom = MediaQuery.sizeOf(context).height;
    for (var i = 0; i < _items.length; i++) {
      if (_credited.contains(i)) continue;
      final box = _itemKeys[i].currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final y = box.localToGlobal(Offset.zero).dy;
      if (y + box.size.height <= top || y >= bottom) continue;
      final seen = (_seenSeconds[i] ?? 0) + 1;
      _seenSeconds[i] = seen;
      if (seen < ActivityProvider.adkarDwellSeconds) continue;
      _credited.add(i);
      activity.adkarRead(widget.category, _items[i]);
    }
    if (_credited.length == _items.length) {
      _dwellTicker?.cancel();
      _dwellTicker = null;
    }
  }

  /// An incoming or outgoing call (or any other app taking audio) pauses the
  /// recitation at once, in the background too; nothing resumes it afterwards.
  Future<void> _listenForCalls() async {
    try {
      final session = await AudioSession.instance;
      if (!mounted) return;
      _callSub = session.interruptionEventStream.listen((event) {
        if (event.begin && event.type != AudioInterruptionType.duck) {
          unawaited(_audioPlayer.pause());
        }
      });
    } catch (_) {
      // No audio session on this platform: nothing to interrupt.
    }
  }

  // ── Top bar auto-hide ────────────────────────────────────────────────
  //
  // Same rule as the Mushaf and Hadith readers: the bar slides away after
  // [_chromeIdleDelay] with no touch; a plain tap on the page brings it back
  // (or puts it away), and a finger held down anywhere keeps it up.

  static const Duration _chromeIdleDelay = Duration(seconds: 5);
  bool _chromeVisible = true;
  Timer? _chromeAutoHideTimer;
  int _chromePointersDown = 0;

  void _restartChromeAutoHide() {
    _chromeAutoHideTimer?.cancel();
    _chromeAutoHideTimer = null;
    if (_chromePointersDown > 0 || !_chromeVisible) return;
    _chromeAutoHideTimer = Timer(_chromeIdleDelay, () {
      _chromeAutoHideTimer = null;
      if (!mounted || _chromePointersDown > 0 || !_chromeVisible) return;
      setState(() => _chromeVisible = false);
    });
  }

  void _toggleChrome() {
    setState(() => _chromeVisible = !_chromeVisible);
    _restartChromeAutoHide();
  }

  void _onScreenPointerDown(PointerDownEvent _) {
    _chromePointersDown++;
    _chromeAutoHideTimer?.cancel();
    _chromeAutoHideTimer = null;
  }

  void _onScreenPointerUp(PointerEvent _) {
    if (_chromePointersDown > 0) _chromePointersDown--;
    if (_chromePointersDown == 0) _restartChromeAutoHide();
  }

  /// The tap in progress on the page, read from raw pointer events: the
  /// text's [SelectionArea] claims taps for itself, so a [GestureDetector]
  /// would never hear one. Null once the pointer moved too far or lifted.
  ({Offset position, Duration time, int pointer})? _tapDown;

  /// Longer than this is a long press, which selects text.
  static const Duration _tapTimeout = Duration(milliseconds: 400);

  void _onPagePointerDown(PointerDownEvent event) {
    _tapDown = _tapDown == null
        ? (
            position: event.position,
            time: event.timeStamp,
            pointer: event.pointer,
          )
        // A second finger: a pinch or the like, not a tap.
        : null;
  }

  void _onPagePointerMove(PointerMoveEvent event) {
    final down = _tapDown;
    if (down == null || down.pointer != event.pointer) return;
    if ((event.position - down.position).distance > kTouchSlop) {
      _tapDown = null;
    }
  }

  void _onPagePointerUp(PointerUpEvent event) {
    final down = _tapDown;
    _tapDown = null;
    if (down == null || down.pointer != event.pointer) return;
    if (event.timeStamp - down.time > _tapTimeout) return;
    _toggleChrome();
  }

  @override
  void dispose() {
    _chromeAutoHideTimer?.cancel();
    _dwellTicker?.cancel();
    unawaited(_callSub?.cancel());
    unawaited(_currentIndexSub?.cancel());
    unawaited(_playerStateSub?.cancel());
    unawaited(_audioPlayer.dispose());
    super.dispose();
  }

  /// Brings the dhikr being recited into view, so the page follows the voice
  /// down the Dua.
  void _followPlayback(int? playlistIndex) {
    if (playlistIndex == null || playlistIndex >= _playlist.length) return;
    final itemContext = _itemKeys[_playlist[playlistIndex]].currentContext;
    if (itemContext == null) return;
    unawaited(
      Scrollable.ensureVisible(
        itemContext,
        alignment: 0.1,
        duration: AppMotion.duration(context, AppMotion.slow),
        curve: Curves.easeInOut,
      ),
    );
  }

  /// Play resumes a paused recitation; after a stop it loads the whole Dua
  /// afresh and recites it from the first dhikr, at the top, through to the
  /// last.
  Future<void> _play() async {
    if (!_stopped) {
      await _audioPlayer.play();
      return;
    }
    final playlist = [
      for (var i = 0; i < _items.length; i++)
        if (_items[i].audioFilename != null) i,
    ];
    if (playlist.isEmpty) return;
    _playlist = playlist;
    try {
      // Opus when the server has it, else the archive's MP3 — one file each,
      // chosen by the app-wide [AudioFormatPolicy].
      final urls = await Future.wait([
        for (final i in playlist)
          AudioFormatPolicy.resolveStream(
            AdkarAudioConfig.dev.urlFor(_items[i].audioFilename!),
          ),
      ]);
      if (!mounted) return;
      await _audioPlayer.setAudioSources([
        for (final url in urls) AudioSource.uri(url),
      ]);
      await _audioPlayer.play();
    } catch (_) {
      // Left idle: the controller simply offers play again, which is enough
      // of a signal without a separate error state.
    }
  }

  void _setFontScale(double scale) =>
      setState(() => _fontScale = scale.clamp(_minFontScale, _maxFontScale));

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdkarProvider>();
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    // The Morning/Evening page is read, not recited: no headphone or player.
    final hasAudio =
        !widget.dailyAdhkar && _items.any((d) => d.audioFilename != null);
    final bottomInset =
        (hasAudio ? AdkarAudioPlayerBar.height + AppSpacing.xl : 0) +
        AppSpacing.xl * 2 +
        MediaQuery.paddingOf(context).bottom;
    final playingIndex = _playingIndex;

    return Directionality(
      textDirection: TextDirection.rtl,
      // Every finger on the screen, the bar's own buttons included, holds the
      // bar up and restarts its idle countdown when it lifts.
      child: Listener(
        onPointerDown: _onScreenPointerDown,
        onPointerUp: _onScreenPointerUp,
        onPointerCancel: _onScreenPointerUp,
        child: Scaffold(
          extendBodyBehindAppBar: true,
          appBar: _AutoHideAppBar(
            visible: _chromeVisible,
            bar: GlassAppBar(
              actions: [
                _FontSizeButton(
                  key: const Key('adkar-font-increase'),
                  label: 'A+',
                  tooltip: context.l10n.commonIncreaseTextSize,
                  onPressed: _fontScale < _maxFontScale
                      ? () => _setFontScale(_fontScale + _fontScaleStep)
                      : null,
                ),
                _FontSizeButton(
                  key: const Key('adkar-font-decrease'),
                  label: 'A−',
                  tooltip: context.l10n.commonDecreaseTextSize,
                  onPressed: _fontScale > _minFontScale
                      ? () => _setFontScale(_fontScale - _fontScaleStep)
                      : null,
                ),
                if (!widget.dailyAdhkar)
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
                if (!widget.dailyAdhkar)
                  Builder(
                    builder: (context) {
                      final saved = provider.isFavoriteCategory(
                        widget.category.id,
                      );
                      return IconButton(
                        icon: Icon(
                          saved
                              ? FlutterRemix.bookmark_fill
                              : FlutterRemix.bookmark_line,
                        ),
                        tooltip: saved
                            ? context.l10n.adkarUnfavorite
                            : context.l10n.adkarFavorite,
                        onPressed: () =>
                            provider.toggleCategoryFavorite(widget.category.id),
                      );
                    },
                  ),
                const AppBarThemeToggle(),
              ],
            ),
          ),
          body: SheetBody(
            behindAppBar: true,
            color: MushafColors.of(context).pageBackground,
            child: Stack(
              // Fills the page: with the bar closed, a short Dua alone would
              // shrink it and leave the navy frame showing below the paper.
              fit: StackFit.expand,
              children: [
                // A plain tap on the page shows or hides the bar; the player
                // and headphone button below sit outside this, so their taps
                // leave the bar alone.
                Listener(
                  onPointerDown: _onPagePointerDown,
                  onPointerMove: _onPagePointerMove,
                  onPointerUp: _onPagePointerUp,
                  onPointerCancel: (_) => _tapDown = null,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.xl,
                      AppSpacing.md + GlassAppBar.heightOf(context),
                      AppSpacing.xl,
                      bottomInset,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          widget.category.name,
                          textDirection: TextDirection.rtl,
                          textAlign: TextAlign.right,
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: colors.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (widget.dailyAdhkar)
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpacing.xs),
                            child: Text(
                              context.l10n.adhkarSource,
                              textDirection: context.interfaceDirection,
                              textAlign: TextAlign.right,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceMuted,
                              ),
                            ),
                          ),
                        const SizedBox(height: AppSpacing.lg),
                        for (var i = 0; i < _items.length; i++) ...[
                          if (i > 0)
                            Divider(
                              height: AppSpacing.xxl * 2,
                              color: colors.onSurfaceMuted.withValues(
                                alpha: 0.2,
                              ),
                            ),
                          _DhikrSection(
                            key: _itemKeys[i],
                            dhikr: _items[i],
                            position: i + 1,
                            total: _items.length,
                            fontScale: _fontScale,
                            showTranslation:
                                provider.showTranslation && !widget.dailyAdhkar,
                            playing: playingIndex == i,
                            dailyAdhkar: widget.dailyAdhkar,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                // Idle, the round headphone button the Mushaf and Hadith
                // readers float at the bottom-left; a tap opens the player
                // bar and starts the recitation, and the bar's close button
                // stops it and puts the headphone back.
                if (hasAudio && !_barShown)
                  Positioned(
                    left: AppSpacing.md,
                    bottom:
                        AppSpacing.md + MediaQuery.paddingOf(context).bottom,
                    child: ImmersiveQuickActions(
                      visible: true,
                      audioButtonKey: const Key('adkar-audio-controller'),
                      audioTooltip: context.l10n.commonPlay,
                      onAudioTap: () {
                        setState(() => _barShown = true);
                        unawaited(_play());
                      },
                      onAutoScrollTap: null,
                    ),
                  )
                else if (hasAudio)
                  // Draggable up off the dhikr it rests on, never under the
                  // app bar.
                  Positioned.fill(
                    left: AppSpacing.md + MediaQuery.paddingOf(context).left,
                    right: AppSpacing.md + MediaQuery.paddingOf(context).right,
                    child: DraggablePlayer(
                      positionKey: 'adkar',
                      restBottom:
                          AppSpacing.md + MediaQuery.paddingOf(context).bottom,
                      minTop: GlassAppBar.heightOf(context),
                      // Media transport stays left-to-right even on this
                      // right-to-left page, as in every player.
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: AdkarAudioPlayerBar(
                          player: _audioPlayer,
                          onPlay: () => unawaited(_play()),
                          onClose: () {
                            unawaited(_audioPlayer.stop());
                            setState(() => _barShown = false);
                          },
                        ),
                      ),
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

/// The reader's [GlassAppBar], slid up off the top of the screen while
/// [visible] is false — the Mushaf top bar's motion — and deaf to taps there.
class _AutoHideAppBar extends StatelessWidget implements PreferredSizeWidget {
  final bool visible;
  final GlassAppBar bar;

  const _AutoHideAppBar({required this.visible, required this.bar});

  @override
  Size get preferredSize => bar.preferredSize;

  @override
  Widget build(BuildContext context) {
    return AnimatedSlide(
      offset: visible ? ReaderChromeMotion.shown : ReaderChromeMotion.hiddenUp,
      duration: AppMotion.duration(context, ReaderChromeMotion.slide),
      curve: ReaderChromeMotion.slideCurve,
      child: IgnorePointer(ignoring: !visible, child: bar),
    );
  }
}

/// "A+" / "A−" in the top bar: the text itself is the icon. Always set
/// left-to-right, else the right-to-left page would print "+A".
class _FontSizeButton extends StatelessWidget {
  final String label;
  final String tooltip;
  final VoidCallback? onPressed;

  const _FontSizeButton({
    super.key,
    required this.label,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Text(
        label,
        textDirection: TextDirection.ltr,
        style: TextStyle(
          color: onPressed == null ? ink.withValues(alpha: 0.38) : ink,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
    );
  }
}

/// One dhikr on the page — the Adkar twin of `HadithPage`'s `_HadithCard`,
/// less the heading the whole page shares: its position (and repeat count)
/// in the muted ink the hadith number line uses, then the text itself. A
/// small headphone marks the dhikr being recited.
class _DhikrSection extends StatelessWidget {
  final AdkarDhikr dhikr;
  final int position;
  final int total;
  final double fontScale;
  final bool showTranslation;
  final bool playing;

  const _DhikrSection({
    super.key,
    required this.dhikr,
    required this.position,
    required this.total,
    required this.fontScale,
    required this.showTranslation,
    required this.playing,
    required this.dailyAdhkar,
  });

  /// Whether this is the Morning/Evening Adhkar page, the only one with red.
  final bool dailyAdhkar;

  /// The dua's Arabic, with the parts the Morning/Evening page marks red (see
  /// [AdhkarRoutine.redDuas]) in red — colour only, the style otherwise the
  /// text's own. Nothing is red anywhere but that page.
  InlineSpan _arabic(HadithReaderColors colors) {
    final text = dhikr.text;
    if (!dailyAdhkar) return TextSpan(text: text);
    // The page's own red, readable on a dark page too.
    final red =
        ThemeData.estimateBrightnessForColor(colors.surface) == Brightness.dark
        ? AppPalette.errorNight
        : AppPalette.error;
    if (AdhkarRoutine.redDuas.contains(dhikr.id)) {
      return TextSpan(
        text: text,
        style: TextStyle(color: red),
      );
    }
    final phrase = AdhkarRoutine.redPhrases[dhikr.id];
    final at = phrase == null ? -1 : text.indexOf(phrase);
    if (at < 0) return TextSpan(text: text);
    return TextSpan(
      children: [
        TextSpan(text: text.substring(0, at)),
        TextSpan(
          text: phrase,
          style: TextStyle(color: red),
        ),
        TextSpan(text: text.substring(at + phrase!.length)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final translation = dhikr.translation;
    final repeat = dhikr.count;
    final label = context.l10n.adkarDhikrPosition(position, total);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                repeat == null || repeat < 2
                    ? label
                    : '$label · ${context.l10n.adkarRepeatTimes(repeat)}',
                // A localized label on the right-to-left page: "Dhikr 1 of
                // 33" still reads left-to-right in Somali and English.
                textDirection: context.interfaceDirection,
                textAlign: TextAlign.right,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceMuted,
                ),
              ),
            ),
            if (playing) ...[
              const SizedBox(width: AppSpacing.sm),
              Icon(
                FlutterRemix.headphone_fill,
                size: AppIconSize.small,
                color: colors.buttonFill,
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        SelectionArea(
          child: Text.rich(
            _arabic(colors),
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
    );
  }
}
