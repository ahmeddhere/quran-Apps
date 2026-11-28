import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../../hadith/data/hadith_audio_controller.dart';
import '../../../quran/domain/quran_metadata_repository.dart';
import '../../../quran/presentation/quran_labels.dart';
import '../../data/playback_state_repository.dart';
import '../../data/tafsir_playback_controller.dart';
import '../../domain/playback_state.dart';
import '../../domain/reciter_names.dart';

/// Which screens are on the navigator, and which of them already show a
/// player of their own — what decides whether [NowPlayingFrame] puts its bar
/// up over the screen in front.
///
/// Only page routes count: a sheet or dialog opened over a screen leaves the
/// screen underneath it "in front", so opening the reader's index sheet does
/// not suddenly push the Mushaf down under a bar.
class NowPlayingRoutes extends NavigatorObserver with ChangeNotifier {
  NowPlayingRoutes._();

  static final NowPlayingRoutes instance = NowPlayingRoutes._();

  final List<Route<dynamic>> _pages = [];
  final Set<Route<dynamic>> _withOwnPlayer = {};

  /// Forgets every screen — for a test that builds a fresh navigator, which
  /// never reports the old one's screens as gone.
  @visibleForTesting
  void reset() {
    _pages.clear();
    _withOwnPlayer.clear();
  }

  bool _notifyScheduled = false;

  /// After the frame, once: the navigator reports a push while it is still
  /// building (its first screen, for one), when the bar may not rebuild.
  void _changed() {
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _notifyScheduled = false;
      notifyListeners();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  /// True when some screen is up and it does not draw a player of its own.
  bool get frontNeedsBar =>
      _pages.isNotEmpty && !_withOwnPlayer.contains(_pages.last);

  void _setOwnPlayer(Route<dynamic> route, bool shown) {
    final changed = shown
        ? _withOwnPlayer.add(route)
        : _withOwnPlayer.remove(route);
    if (changed) _changed();
  }

  void _forget(Route<dynamic>? route) {
    if (route == null) return;
    final removed = _pages.remove(route);
    _withOwnPlayer.remove(route);
    if (removed) _changed();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is! PageRoute) return;
    _pages.add(route);
    _changed();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _forget(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _forget(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = oldRoute == null ? -1 : _pages.indexOf(oldRoute);
    _withOwnPlayer.remove(oldRoute);
    if (newRoute is PageRoute) {
      if (index >= 0) {
        _pages[index] = newRoute;
      } else {
        _pages.add(newRoute);
      }
    } else if (index >= 0) {
      _pages.removeAt(index);
    }
    _changed();
  }
}

/// Marks the screen it sits in as one that draws its own player while
/// [shown] — the Mushaf reader's mini player, the Hadith reader's audio bar —
/// so [NowPlayingFrame] does not stack a second set of controls above it.
class OwnNowPlayingPlayer extends StatefulWidget {
  const OwnNowPlayingPlayer({
    super.key,
    required this.shown,
    required this.child,
  });

  final bool shown;
  final Widget child;

  @override
  State<OwnNowPlayingPlayer> createState() => _OwnNowPlayingPlayerState();
}

class _OwnNowPlayingPlayerState extends State<OwnNowPlayingPlayer> {
  Route<dynamic>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != _route) {
      _report(_route, false);
      _route = route;
    }
    _report(_route, widget.shown);
  }

  @override
  void didUpdateWidget(OwnNowPlayingPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shown != widget.shown) _report(_route, widget.shown);
  }

  @override
  void dispose() {
    _report(_route, false);
    super.dispose();
  }

  /// Safe mid-build and mid-unmount: [NowPlayingRoutes] tells its listeners
  /// after the frame.
  static void _report(Route<dynamic>? route, bool shown) {
    if (route == null) return;
    NowPlayingRoutes.instance._setOwnPlayer(route, shown);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The app-wide "now playing" bar: pinned under the status bar, above every
/// screen, for as long as recitation or Tafsiir is playing or paused. Not a
/// hadith's: that plays on in the background, controlled from the Hadith
/// reader and the system media notification.
/// Stopping clears it; leaving the app and coming back does not, since the
/// sessions it reads live for the app's whole life (see `QuranAudioHandler`).
///
/// Not a player. It reads the same controllers the reader's own players do
/// and calls the same play, pause and stop they call.
///
/// Laid out above the navigator rather than over it: the screen below is
/// handed a top inset of zero, so its app bar sits under this bar instead of
/// behind it.
class NowPlayingFrame extends StatelessWidget {
  const NowPlayingFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NowPlayingRoutes.instance,
      builder: (context, _) {
        final session = NowPlayingRoutes.instance.frontNeedsBar
            ? _NowPlayingSession.of(context)
            : null;
        // The same shape with or without the bar, so the navigator below is
        // never remounted (and every screen's state lost) as it comes and goes.
        return Column(
          children: [
            if (session != null)
              _NowPlayingTopBar(session: session)
            else
              const SizedBox.shrink(),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: session != null,
                child: child,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// What the bar shows and what its buttons do, resolved the way
/// `QuranAudioHandler` resolves the notification: a hadith while one holds
/// the player, otherwise Tafsiir while it runs, otherwise recitation.
class _NowPlayingSession {
  const _NowPlayingSession({
    required this.title,
    required this.subtitle,
    required this.isPlaying,
    required this.isLoading,
    required this.togglePlayPause,
    required this.stop,
  });

  final String title;
  final String? subtitle;
  final bool isPlaying;

  /// A hadith's file still arriving — the one wait long enough to show.
  final bool isLoading;
  final Future<void> Function() togglePlayPause;
  final Future<void> Function() stop;

  /// Null while nothing is playing or paused — stopped, or never started.
  static _NowPlayingSession? of(BuildContext context) {
    final l10n = context.l10n;

    // A hadith plays on in the background with no bar over other screens:
    // its controls are the Hadith reader's own player and the system media
    // notification. While one holds the player, nothing shows here.
    final hadith = context.watch<HadithAudioController?>();
    if (hadith != null && hadith.isActive) return null;

    final repo = context.watch<PlaybackStateRepository>();
    final status = repo.value;
    final tafsir = context.watch<TafsirPlaybackController?>();
    final tafsirActive = tafsir != null && tafsir.isActive;
    // Between two ayahs' Tafsiir the service reads stopped for a moment; the
    // session is still on.
    if (status.state == PlaybackState.stopped && !tafsirActive) return null;

    final tafsirName = tafsirActive
        ? tafsir.reciterName
        : status.tafsirReciterName;
    final ayah = status.currentAyah ?? repo.queuePosition;
    final metadata = context.read<QuranMetadataRepository>();
    final surah = metadata.getSurahs().where((s) => s.number == ayah.surah);
    final surahName = surah.isEmpty
        ? '${ayah.surah}'
        : surah.first.localizedName(l10n);
    // Preparing is the hop from one ayah's file to the next, and a stopped
    // Tafsiir session the gap between two ayahs: both still read as playing,
    // or the button would flicker at every verse.
    final isPlaying = status.state != PlaybackState.paused;

    return _NowPlayingSession(
      title:
          '$surahName, ${localizeDigits(l10n.commonAyahNumber(ayah.ayah), l10n)}',
      subtitle: tafsirName != null
          ? '${reciterDisplayName(tafsirName, l10n)} (${l10n.ayahActionTafsir})'
          : status.reciter == null
          ? null
          : reciterDisplayName(status.reciter!.name, l10n),
      isPlaying: isPlaying,
      isLoading: false,
      togglePlayPause: () async {
        if (tafsirActive) return tafsir.togglePlayPause();
        if (isPlaying) return repo.pause();
        // From the exact position it paused at, not the ayah's beginning.
        await repo.resume();
      },
      stop: () async {
        if (tafsirActive) return tafsir.stop();
        await repo.stop();
      },
    );
  }
}

class _NowPlayingTopBar extends StatelessWidget {
  const _NowPlayingTopBar({required this.session});

  final _NowPlayingSession session;

  static const double height = 56;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final subtitle = session.subtitle;

    // Sits where the status bar is, in the frame's navy, so the system icons
    // over it are the light ones whatever the screen below asked for.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: colors.frame,
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.lg,
                end: AppSpacing.xs,
              ),
              child: Row(
                children: [
                  Icon(
                    FlutterRemix.headphone_line,
                    size: 20,
                    color: colors.onFrameMuted,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall?.copyWith(
                            color: colors.onFrame,
                          ),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.onFrameMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox.square(
                    dimension: 48,
                    child: session.isLoading
                        ? Center(
                            child: SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colors.onFrame,
                              ),
                            ),
                          )
                        : Semantics(
                            button: true,
                            label: session.isPlaying
                                ? l10n.commonPause
                                : l10n.commonPlay,
                            child: IconButton(
                              onPressed: () =>
                                  unawaited(session.togglePlayPause()),
                              color: colors.onFrame,
                              icon: Icon(
                                session.isPlaying
                                    ? FlutterRemix.pause_fill
                                    : FlutterRemix.play_fill,
                              ),
                            ),
                          ),
                  ),
                  Semantics(
                    button: true,
                    label: l10n.commonStop,
                    child: IconButton(
                      onPressed: () => unawaited(session.stop()),
                      color: colors.onFrame,
                      icon: const Icon(FlutterRemix.close_line),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
