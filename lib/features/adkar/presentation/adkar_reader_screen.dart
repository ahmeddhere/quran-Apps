import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/mushaf_colors.dart';
import '../../../core/theme/reading_typography.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../activity/presentation/activity_provider.dart';
import '../../hadith/presentation/hadith_reader_colors.dart';
import '../../quran/presentation/widgets/immersive_quick_actions.dart';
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
    final top = MediaQuery.paddingOf(context).top + kToolbarHeight;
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

  @override
  void dispose() {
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
      await _audioPlayer.setAudioSources([
        for (final i in playlist)
          AudioSource.uri(
            AdkarAudioConfig.dev.urlFor(_items[i].audioFilename!),
          ),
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
          ],
        ),
        body: SheetBody(
          color: MushafColors.of(context).pageBackground,
          child: Stack(
            // Fills the page: with the bar closed, a short Dua alone would
            // shrink it and leave the navy frame showing below the paper.
            fit: StackFit.expand,
            children: [
              SingleChildScrollView(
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
                          color: colors.onSurfaceMuted.withValues(alpha: 0.2),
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
              // Idle, the round headphone button the Mushaf and Hadith
              // readers float at the bottom-left; a tap opens the player
              // bar and starts the recitation, and the bar's close button
              // stops it and puts the headphone back.
              if (hasAudio && !_barShown)
                Positioned(
                  left: AppSpacing.md,
                  bottom: AppSpacing.md + MediaQuery.paddingOf(context).bottom,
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
                Align(
                  alignment: Alignment.bottomCenter,
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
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
                ),
            ],
          ),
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
