import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/reader_chrome_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../../quran/domain/quran_metadata_repository.dart';
import '../../../quran/domain/surah.dart';
import '../../../quran/presentation/quran_labels.dart';
import '../../data/audio_download_controller.dart';
import '../../data/playback_state_repository.dart';
import '../../data/tafsir_playback_controller.dart';
import '../../domain/audio_download_cancelled_exception.dart';
import '../../domain/audio_download_progress.dart';
import '../../domain/ayah_position.dart';
import '../../domain/playback_speed.dart';
import '../../domain/playback_state.dart';
import '../../domain/playback_status.dart';
import '../../domain/reciter_names.dart';
import '../audio_download_error_message.dart';
import 'ayah_range_sheet.dart';
import 'play_pause_button.dart';
import 'reciter_picker_sheet.dart';
import 'tafsir_reciter_picker_sheet.dart';

/// The reader's "Now Playing" mini player — what the headphone quick action
/// toggles: a compact reciter selector pinned to the leading edge, the Surah
/// currently sounding beside it, and transport — stop, previous/next ayah,
/// play/pause, a Repeat button, and a speed button. [ReciterPickerSheet]
/// opens both from that selector and, while no reciter is chosen yet, from
/// Play itself.
///
/// Reads [PlaybackStateRepository] and [AudioDownloadController] rather than
/// `AudioPlaybackService` directly, the same façade every other reader-side
/// playback widget goes through (see `ReaderReciterBar`), so this stays
/// decoupled from how playback and downloading are actually driven.
///
/// Drawn on the same frosted glass as the top bar and bottom nav — the same
/// [ReaderChromeColors] tokens `ReaderGlassCapsule` builds those from —
/// rather than a solid panel of its own, so a reader looking at recitation
/// controls sees one family of chrome, not a bar that reads as a different
/// surface from the rest. Its own panel, not `ReaderGlassCapsule` itself:
/// that widget forces a fixed pill height, and this bar's two-row content
/// needs to size itself and take a card's corner radius, not a stadium's.
///
/// Shown in an idle state — "Quran" in place of a reciter name, every
/// transport button but Play disabled — until a reciter has been picked and
/// [PlaybackStatus.reciter] is non-null.
///
/// A piece of the reader's chrome like the top bar and bottom nav, not a
/// standalone overlay: [visible] rides the same [_isTopBarVisible]-style flag
/// those bars do, faded and slid out of the way by the same tap or scroll
/// that dismisses the rest of them, and back with it — see
/// `ImmersiveQuickActions`, which this mirrors. Opening/closing the player
/// itself (the headphone quick action, Stop) is a separate, longer-lived
/// decision the reader screen tracks on its own; this only answers whether
/// the chrome as a whole is in frame right now.
class AudioMiniPlayerBar extends StatelessWidget {
  const AudioMiniPlayerBar({
    super.key,
    required this.visible,
    required this.pageNumber,
    required this.onClose,
  });

  /// Show the bar when `true` (menu/bars visible); hide it when `false` —
  /// the same contract as `ImmersiveQuickActions.visible`.
  final bool visible;

  /// The page whose first ayah play/pause jumps to when starting fresh —
  /// the same contract as `ReaderReciterBar.pageNumber`.
  final int pageNumber;

  /// Called when Stop is tapped — see [_stop] — to collapse the player back
  /// to the headphone/auto-scroll quick actions it replaced. Stop is the
  /// bar's only way to close itself: there is no separate ✕, so hiding the
  /// player and stopping playback are never two different taps for the
  /// reader to reconcile.
  final VoidCallback onClose;

  static const double height = 92;
  static Duration _animationDuration(BuildContext context) =>
      AppMotion.duration(context, AppMotion.standard);

  void _openReciterPicker(BuildContext context) {
    // Tafsiir has its own Sheikhs; the Qur'an reciter list never stands in.
    if (_activeTafsir(context) != null) {
      unawaited(TafsirReciterPickerSheet.show(context));
      return;
    }
    unawaited(ReciterPickerSheet.show(context, pageNumber: pageNumber));
  }

  /// Stops playback and collapses the bar in one tap — the mini player's
  /// only close control, so stopping and hiding are always the same act.
  Future<void> _stop(BuildContext context) async {
    // Through the tafsir session while one is running, so a Stop pressed
    // mid-download also cancels the playback that download would have started.
    final tafsir = _activeTafsir(context);
    if (tafsir != null) {
      await tafsir.stop();
    } else {
      // A download Play started is part of what Stop stops: otherwise it runs
      // on to the end, and starts the audio after the bar has closed.
      context.read<AudioDownloadController?>()?.cancelDownload();
      await context.read<PlaybackStateRepository>().stop();
    }
    if (!context.mounted) return;
    onClose();
  }

  /// The tafsir session, while one is what the player is driving — null during
  /// ordinary recitation, and in a build with no tafsir at all.
  ///
  /// Play, Next, Previous and Stop all check this first: the recitation paths
  /// they otherwise take would replace an ayah's tafsir with the recitation
  /// reciter reading the page, not pause or step through the tafsir.
  static TafsirPlaybackController? _activeTafsir(BuildContext context) {
    final tafsir = context.read<TafsirPlaybackController?>();
    return tafsir != null && tafsir.isActive ? tafsir : null;
  }

  /// Opens the From → To picker; Play applies the range to Tafsiir and
  /// recitation alike and starts at its first ayah, Reset drops it.
  ///
  /// From opens on the ayah being heard, not the last range's start: picking
  /// a range after moving on must start from where the reader is now. To
  /// keeps the last range's end while that still lies at or after From.
  Future<void> _openRangePicker(BuildContext context) async {
    final repo = context.read<PlaybackStateRepository>();
    final first = repo.value.currentAyah ?? repo.queuePosition;
    final last = repo.rangeLast;
    final choice = await AyahRangeSheet.show(
      context,
      first: first,
      last: last != null && !_isBefore(last, first) ? last : null,
      setRepeat: repo.rangeRepeat,
      eachRepeat: repo.value.ayahRepeatCount,
      speed: repo.value.speed,
    );
    if (choice == null) return;
    repo.setAyahRepeatCount(choice.eachRepeat);
    unawaited(repo.setSpeed(choice.speed));
    final range = choice.range;
    if (range == null) {
      repo.clearRange();
      return;
    }
    if (choice.onlyRange) {
      repo.setRange(range.$1, range.$2, setRepeat: choice.setRepeat);
    } else {
      // Start at From and carry on past To like ordinary playback.
      repo.clearRange();
    }
    if (!context.mounted) return;
    await _playRangeStart(context, range.$1);
  }

  Future<void> _playRangeStart(BuildContext context, AyahPosition first) async {
    final tafsir = _activeTafsir(context);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    // Not on the phone yet: pick the Sheikh first, then download only his.
    if (tafsir != null) {
      if (await tafsir.needsDownloadAt(first.surah, first.ayah)) {
        if (!context.mounted) return;
        final chosen = await TafsirReciterPickerSheet.pickBeforeDownload(
          context,
        );
        if (chosen == null) return;
      }
    } else if (context.read<AudioDownloadController>().needsDownloadAt(
      first.surah,
      first.ayah,
    )) {
      if (!await ReciterPickerSheet.pickBeforeDownload(context)) return;
    }
    if (!context.mounted) return;
    try {
      if (tafsir != null) {
        await tafsir.playAyah(first.surah, first.ayah);
      } else {
        await context.read<AudioDownloadController>().playAyah(
          first.surah,
          first.ayah,
        );
      }
    } on AudioDownloadCancelledException {
      // Stop was pressed while it downloaded: nothing went wrong to report.
    } on TafsirUnavailableException catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            tafsirUnavailableMessage(
              l10n,
              error,
              surah: first.surah,
              ayah: first.ayah,
            ),
          ),
        ),
      );
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(audioDownloadErrorMessage(l10n, error))),
      );
    }
  }

  static bool _isBefore(AyahPosition a, AyahPosition b) =>
      a.surah < b.surah || (a.surah == b.surah && a.ayah < b.ayah);

  Future<void> _togglePlayPause(BuildContext context) async {
    final tafsir = _activeTafsir(context);
    final repo = context.read<PlaybackStateRepository>();
    final first = repo.rangeFirst;
    final last = repo.rangeLast;
    final stopped = repo.value.state == PlaybackState.stopped;
    // A range is set, nothing is paused mid-way, and the reader is still on
    // its pages: start it at its first ayah. Turned elsewhere, Play is for
    // the page in front of them — never a jump back to the old range.
    if (first != null && last != null && stopped) {
      final metadata = context.read<QuranMetadataRepository>();
      final onRange =
          pageNumber >= metadata.pageForAyah(first.surah, first.ayah) &&
          pageNumber <= metadata.pageForAyah(last.surah, last.ayah);
      if (onRange) {
        await _playRangeStart(context, first);
        return;
      }
    }
    if (tafsir != null) {
      await tafsir.togglePlayPause();
      return;
    }
    // Not on the phone yet: pick the reciter first, then download only his.
    if (context.read<AudioDownloadController>().needsDownloadForPage(
      pageNumber,
    )) {
      if (!await ReciterPickerSheet.pickBeforeDownload(context)) return;
      if (!context.mounted) return;
    }
    try {
      await context.read<AudioDownloadController>().playCurrentPage(pageNumber);
    } on AudioDownloadCancelledException {
      // Stopped mid-download, on purpose.
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(audioDownloadErrorMessage(context.l10n, error))),
      );
    }
  }

  /// Steps to the next entry in `supportedPlaybackSpeeds`, wrapping back to
  /// the first past the last — what a tap on [MiniPlayerSpeedButton] does, in place
  /// of dragging a slider to one of the same stops.
  void _cycleSpeed(BuildContext context, double current) {
    final index = supportedPlaybackSpeeds.indexOf(current);
    final next =
        supportedPlaybackSpeeds[(index + 1) % supportedPlaybackSpeeds.length];
    unawaited(context.read<PlaybackStateRepository>().setSpeed(next));
  }

  void _selectRepeatCount(BuildContext context, int count) {
    context.read<PlaybackStateRepository>().setAyahRepeatCount(count);
  }

  /// The scheme's full-strength ink — the same maximum-contrast ink the top
  /// bar draws its own glyphs in (see `_iconInk` in `reader_top_bar.dart`),
  /// so this bar's text and icons read as the same family of chrome.
  static Color _ink(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface;

  @override
  Widget build(BuildContext context) {
    final chrome = ReaderChromeColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final onBar = _ink(context);
    final status = context.watch<PlaybackStateRepository>().value;
    final tafsir = context.watch<TafsirPlaybackController?>();
    final tafsirActive = tafsir != null && tafsir.isActive;
    // While tafsir runs, its own file download is the one the ring shows —
    // the same ring, drawn the same way, as a recitation download.
    final progress = tafsirActive
        ? tafsir.downloadProgress
        : context.watch<AudioDownloadController>().progress;
    final hasReciter = status.reciter != null;
    final isPlaying = status.state == PlaybackState.playing;

    final ayah = status.currentAyah;
    final surah = ayah == null
        ? null
        : _surahByNumber(context.read<QuranMetadataRepository>(), ayah.surah);

    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        duration: _animationDuration(context),
        curve: Curves.easeOut,
        offset: visible ? Offset.zero : const Offset(0, 0.15),
        child: AnimatedOpacity(
          duration: _animationDuration(context),
          curve: Curves.easeOut,
          opacity: visible ? 1 : 0,
          child: _content(
            context,
            chrome,
            scheme,
            onBar,
            status,
            progress,
            hasReciter,
            isPlaying,
            surah,
            ayah?.ayah,
            // From the Tafsiir tap on, including while its file downloads —
            // the published status only names the reciter once audio starts.
            tafsirActive ? tafsir.reciterName : status.tafsirReciterName,
          ),
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    ReaderChromeColors chrome,
    ColorScheme scheme,
    Color onBar,
    PlaybackStatus status,
    AudioDownloadProgress? progress,
    bool hasReciter,
    bool isPlaying,
    Surah? surah,
    int? ayahNumber,
    String? tafsirReciterName,
  ) {
    return MiniPlayerCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The reciter selector: a compact element pinned to the
          // bar's leading edge rather than stretched across it. No
          // arrow or other affordance marking it tappable — the
          // reader learns this the same way as every other chrome
          // control here, by tapping it — and it opens the same
          // [ReciterPickerSheet] on tap, never on its own.
          InkWell(
            borderRadius: AppRadius.small,
            onTap: () => _openReciterPicker(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    // Tafsir first: while one is playing it is the
                    // voice being heard, and the chosen recitation
                    // reciter is not sounding at all.
                    tafsirReciterName != null
                        ? reciterDisplayName(tafsirReciterName, context.l10n)
                        : (hasReciter
                              ? reciterDisplayName(
                                  status.reciter!.name,
                                  context.l10n,
                                )
                              : context.l10n.appTitle),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: onBar,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (hasReciter && surah != null)
                    Text(
                      // The ayah being heard, for recitation and
                      // tafsir alike — it follows the queue as the
                      // player moves on.
                      ayahNumber == null
                          ? surah.localizedName(context.l10n)
                          : '${surah.localizedName(context.l10n)} · '
                                '${localizeDigits(context.l10n.commonAyahNumber(ayahNumber), context.l10n)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: onBar.withValues(alpha: 0.6),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              MiniPlayerTransportButton(
                icon: FlutterRemix.stop_fill,
                color: scheme.error,
                size: AppIconSize.player,
                tooltip: context.l10n.commonStop,
                onTap: hasReciter ? () => _stop(context) : null,
              ),
              MiniPlayerTransportButton(
                icon: FlutterRemix.skip_back_fill,
                color: onBar,
                size: AppIconSize.player,
                tooltip: context.l10n.audioPreviousAyah,
                onTap: hasReciter
                    ? () =>
                          _activeTafsir(context)?.previous() ??
                          context.read<PlaybackStateRepository>().previous()
                    : null,
              ),
              PlayPauseButton(
                isPlaying: isPlaying,
                progress: progress,
                size: AppIconSize.playerPrimary,
                iconSize: AppIconSize.small,
                iconColor: AppColors.of(context).onActionFill,
                fillColor: AppColors.of(context).actionFill,
                ringColor: AppColors.of(context).actionFill,
                tooltip: isPlaying
                    ? context.l10n.commonPause
                    : context.l10n.commonPlay,
                onTap: hasReciter
                    ? () => _togglePlayPause(context)
                    : () => _openReciterPicker(context),
              ),
              MiniPlayerTransportButton(
                icon: FlutterRemix.skip_forward_fill,
                color: onBar,
                size: AppIconSize.player,
                tooltip: context.l10n.audioNextAyah,
                onTap: hasReciter
                    ? () =>
                          _activeTafsir(context)?.next() ??
                          context.read<PlaybackStateRepository>().next()
                    : null,
              ),
              MiniPlayerRepeatButton(
                count: status.ayahRepeatCount,
                color: onBar,
                badgeColor: AppColors.of(context).accent,
                onBadge: AppColors.of(context).onAccent,
                onTap: hasReciter
                    ? (count) => _selectRepeatCount(context, count)
                    : null,
              ),
              MiniPlayerTransportButton(
                icon: FlutterRemix.arrow_left_right_line,
                color: onBar,
                size: AppIconSize.player,
                tooltip: context.l10n.audioAyahRange,
                onTap: hasReciter ? () => _openRangePicker(context) : null,
              ),
              MiniPlayerSpeedButton(
                speed: status.speed,
                color: onBar,
                onSurface: scheme.onSurface,
                onTap: hasReciter
                    ? () => _cycleSpeed(context, status.speed)
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  static Surah? _surahByNumber(QuranMetadataRepository metadata, int number) {
    for (final surah in metadata.getSurahs()) {
      if (surah.number == number) return surah;
    }
    return null;
  }
}

/// The mini player's frosted card, shared by every player drawn in its image
/// — this bar and the Hadith reader's — so the two stay one surface.
///
/// Rounded on all four corners and lifted off the page on every edge — the
/// player floats a clear gap above the bottom nav (see the reader screen's
/// Positioned stack) rather than sitting flush on it, so it has to read as
/// its own card on all sides rather than a panel with one squared edge
/// merging into the nav below it.
///
/// The same three layers `ReaderGlassCapsule` builds the bars from — shadow
/// outside the clip (a shadow drawn inside its own clip is never seen), a
/// blur reading whatever the page put on screen, and the translucent chrome
/// surface over that — just at a card's radius instead of a pill's, and
/// sized to its own content rather than forced to a fixed height. A fuller
/// drop shadow than a one-edge "lift" (blur 16, offset (0, 4), 12% black),
/// so the card reads as floating above the page and the nav both.
class MiniPlayerCard extends StatelessWidget {
  const MiniPlayerCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final chrome = ReaderChromeColors.of(context);
    final radius = BorderRadius.circular(AppRadius.lg);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: ReaderChromeSizes.capsuleBlur,
            sigmaY: ReaderChromeSizes.capsuleBlur,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              // The elevated surface every sheet uses (white by day, the
              // raised navy at night) — the audio controller sits one step
              // above the page's cards.
              color:
                  (Theme.of(context).bottomSheetTheme.backgroundColor ??
                          chrome.surface)
                      .withValues(alpha: ReaderChromeSizes.capsuleOpacity),
              borderRadius: radius,
              border: Border.all(color: chrome.capsuleBorder),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// One transport control. [size] sizes the glyph itself (not just the tap
/// target Material still gives it underneath) — the mini player runs
/// noticeably smaller than a Material default 24 so the whole bar can sit
/// shorter.
class MiniPlayerTransportButton extends StatelessWidget {
  const MiniPlayerTransportButton({
    super.key,
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
    this.size = 24,
  });

  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    final tint = disabled ? color.withValues(alpha: 0.35) : color;
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      iconSize: size,
      padding: const EdgeInsets.all(AppSpacing.xs),
      constraints: const BoxConstraints(),
      icon: Icon(icon, color: tint, size: size),
    );
  }
}

/// The "1×" / "1.5×" pill cycling through `supportedPlaybackSpeeds` on tap —
/// a plain button rather than a draggable [SpeedDial], since the mini
/// player's row has no room to spare for a slider's own track, and stepping
/// through a handful of stops one tap at a time needs no dragging to begin
/// with.
class MiniPlayerSpeedButton extends StatelessWidget {
  const MiniPlayerSpeedButton({
    super.key,
    required this.speed,
    required this.color,
    required this.onSurface,
    this.onTap,
  });

  final double speed;
  final Color color;

  /// The label's colour: always [onSurface] on a clearly visible background,
  /// rather than a faint tint of [color] — a low-contrast label here would be
  /// unreadable against whatever chrome the button sits on.
  final Color onSurface;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    final textColor = disabled ? onSurface.withValues(alpha: 0.4) : onSurface;
    return InkWell(
      borderRadius: AppRadius.pill,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.9),
          borderRadius: AppRadius.pill,
          border: Border.all(
            color: color.withValues(alpha: disabled ? 0.15 : 0.35),
          ),
        ),
        child: Text(
          localizeDigits('${_formatSpeed(speed)}×', context.l10n),
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: textColor,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  static String _formatSpeed(double speed) => speed == speed.roundToDouble()
      ? speed.toStringAsFixed(0)
      : speed.toString();
}

/// The Repeat button: a plain tap, like every other control in this row,
/// that steps [count] to the next stop in [_choices] — 1 through 5, then
/// infinite, wrapping back to 1 — the same order and cycling rule the ayah
/// action toolbar's own Repeat button uses (see `_repeatButton` in
/// `ayah_highlight_layer.dart`), so the two controls always mean the same
/// thing by "repeat" wherever a reader meets one. The current count shows as
/// a small badge in the icon's corner, hidden at the default of 1 — nothing
/// to call out about "don't repeat".
class MiniPlayerRepeatButton extends StatelessWidget {
  const MiniPlayerRepeatButton({
    super.key,
    required this.count,
    required this.color,
    required this.badgeColor,
    required this.onBadge,
    required this.onTap,
    this.tooltipFor,
  });

  /// The tooltip for [count] (with the count a tap moves to, as "3×" or
  /// "∞"), in place of the ayah wording — the Hadith player's "Repeat
  /// hadith".
  final String Function(int count, String next)? tooltipFor;

  final int count;
  final Color color;
  final Color badgeColor;
  final Color onBadge;
  final ValueChanged<int>? onTap;

  static const List<int> _choices = [1, 2, 3, 4, 5];

  static int _next(int current) {
    if (current == PlaybackStateRepository.infiniteAyahRepeat) {
      return _choices.first;
    }
    final index = _choices.indexOf(current);
    if (index == -1 || index == _choices.length - 1) {
      return PlaybackStateRepository.infiniteAyahRepeat;
    }
    return _choices[index + 1];
  }

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    final tint = disabled ? color.withValues(alpha: 0.35) : color;
    final isInfinite = count == PlaybackStateRepository.infiniteAyahRepeat;
    final l10n = context.l10n;
    final badgeText = isInfinite
        ? '∞'
        : (count > 1 ? localizeDigits('$count', l10n) : null);
    final nextCount = _next(count);
    final nextLabel = nextCount == PlaybackStateRepository.infiniteAyahRepeat
        ? '∞'
        : localizeDigits('$nextCount×', l10n);
    final tooltip = tooltipFor != null
        ? tooltipFor!(count, nextLabel)
        : isInfinite
        ? l10n.audioRepeatInfinite
        : count > 1
        ? l10n.audioRepeatCount(
            count,
            _next(count) == PlaybackStateRepository.infiniteAyahRepeat
                ? '∞'
                : nextLabel,
          )
        : l10n.audioRepeatOff;

    return SizedBox(
      width: AppIconSize.player + 2 * AppSpacing.xs,
      height: AppIconSize.player + 2 * AppSpacing.xs,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          IconButton(
            tooltip: tooltip,
            onPressed: disabled ? null : () => onTap!(_next(count)),
            iconSize: AppIconSize.player,
            padding: const EdgeInsets.all(AppSpacing.xs),
            constraints: const BoxConstraints(),
            icon: Icon(FlutterRemix.repeat_line, color: tint),
          ),
          if (badgeText != null)
            Positioned(
              right: 0,
              top: 0,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                  ),
                  constraints: const BoxConstraints(minWidth: 16),
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: AppRadius.pill,
                  ),
                  child: Text(
                    badgeText,
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: Theme.of(
                      context,
                    ).textTheme.labelSmall?.copyWith(color: onBadge),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
