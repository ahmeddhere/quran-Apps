import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'app_tokens.dart';

/// Every screen-to-screen transition in the app.
///
/// Two motions, each with one meaning:
///
/// * **Forward** ([AppTransitions.pageTransitionsTheme], used by every plain
///   [MaterialPageRoute]) — going *deeper*: a list into its detail, Settings
///   into a sub-page. The new screen fades in while travelling a short way in
///   from the reading-order end, and the screen it covers drifts a little the
///   other way. In Arabic both directions mirror, so "deeper" always moves
///   with the text rather than against it — Flutter's stock FadeForwards
///   slides from the right in every language, which is backwards in RTL.
/// * **Tab** ([FadeThroughPageRoute], coordinated by [TabSwitcher]) — moving
///   *sideways* between peers: the bottom nav's Quran / Fiqh / Tools /
///   Sessions / Hadith. No travel at all, because none of those is "deeper"
///   than another: the destination fades in over the screen the reader was
///   on, which holds perfectly still underneath it. Leaving for the Mushaf is
///   the same fade run the other way. One curve, one duration, wherever the
///   switch starts from — see [TabSwitcher] for how a switch from a screen
///   several levels deep still reads as this one motion.
///
/// Both respect the platform's reduce-motion setting: the route still
/// pushes and pops, it just arrives at once.
class AppTransitions {
  const AppTransitions._();

  /// iOS and macOS keep the platform's own back-swipe transition, which is
  /// already direction-aware; everything else gets [_ForwardPageTransitionsBuilder].
  static const PageTransitionsTheme pageTransitionsTheme = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: _ForwardPageTransitionsBuilder(),
      TargetPlatform.fuchsia: _ForwardPageTransitionsBuilder(),
      TargetPlatform.linux: _ForwardPageTransitionsBuilder(),
      TargetPlatform.windows: _ForwardPageTransitionsBuilder(),
      TargetPlatform.iOS: _ReducedMotionAware(
        CupertinoPageTransitionsBuilder(),
      ),
      TargetPlatform.macOS: _ReducedMotionAware(
        CupertinoPageTransitionsBuilder(),
      ),
    },
  );

  /// How far an entering screen travels, as a fraction of the width. Short
  /// on purpose: the fade does most of the work, the travel only says which
  /// way "deeper" is.
  static const double _enterTravel = 0.08;

  /// How far a covered screen drifts the other way.
  static const double _coveredTravel = 0.04;

  static final Animatable<double> _enterFade = CurveTween(
    curve: const Interval(0, 0.7, curve: Curves.easeOut),
  );

  static final Animatable<Offset> _enterSlide = Tween<Offset>(
    begin: const Offset(_enterTravel, 0),
    end: Offset.zero,
  ).chain(CurveTween(curve: AppMotion.emphasized));

  static final Animatable<Offset> _coveredSlide = Tween<Offset>(
    begin: Offset.zero,
    end: const Offset(-_coveredTravel, 0),
  ).chain(CurveTween(curve: AppMotion.emphasized));

  /// The tab fade's shape: an ease-out, so the destination is already on its
  /// way on the frame after the tap — but a gentler one than
  /// [AppMotion.enter], which finishes nine-tenths of a fade in its first
  /// third and made the switch read as a cut rather than a fade.
  static const Curve _tabCurve = Curves.easeOutCubic;

  /// The tab fade arriving.
  static final Animatable<double> _tabIn = CurveTween(curve: _tabCurve);

  /// The tab fade leaving. A route leaves by running its animation from 1
  /// back to 0, so the *flipped* ease-out is what makes the exit start fast
  /// too — the plain one, run backwards, would linger and then drop, which
  /// reads as an ease-in.
  static final Animatable<double> _tabOut = CurveTween(
    curve: _tabCurve.flipped,
  );

  /// Screens that are making a tab switch while not being a
  /// [FadeThroughPageRoute] themselves — a detail screen the reader left for
  /// the Mushaf from (leaving), or one pushed in the same beat as a tab to
  /// resume where the reader was in it (arriving). See [TabSwitcher].
  static final Expando<_TabMotion> _tabMotion = Expando<_TabMotion>();

  /// Screens held still while a tab fades away over them, even though the
  /// route on top would normally make them drift (see [_coveredSlide]).
  static final Expando<bool> _heldStill = Expando<bool>();

  /// The forward transition, for both the entering route ([animation]) and
  /// the one it covers ([secondaryAnimation]). Shared by the theme builder
  /// and [FadeThroughPageRoute]'s own covered state, so a peer destination
  /// that pushes a detail screen moves exactly as any other screen does.
  static Widget forward(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return _forward(
      context,
      enterSlide: _enterSlide.animate(animation),
      enterFade: _enterFade.animate(animation),
      coveredSlide: _coveredSlide.animate(secondaryAnimation),
      child: child,
    );
  }

  /// [forward], unless [route] is part of a tab switch right now. Same
  /// widget structure either way, only different animations driving it:
  /// swapping the structure would remount the page beneath it and lose its
  /// state — exactly what a tab switch must never do to the Mushaf.
  static Widget _forRoute(
    PageRoute<dynamic> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final covered = _heldStill[route] == true
        ? kAlwaysDismissedAnimation
        : secondaryAnimation;
    final motion = _tabMotion[route];
    if (motion == null) {
      return _forward(
        context,
        enterSlide: _enterSlide.animate(animation),
        enterFade: _enterFade.animate(animation),
        coveredSlide: _coveredSlide.animate(covered),
        child: child,
      );
    }
    return _forward(
      context,
      enterSlide: const AlwaysStoppedAnimation(Offset.zero),
      enterFade: (motion == _TabMotion.arriving ? _tabIn : _tabOut).animate(
        animation,
      ),
      coveredSlide: _coveredSlide.animate(covered),
      child: child,
    );
  }

  static Widget _forward(
    BuildContext context, {
    required Animation<Offset> enterSlide,
    required Animation<double> enterFade,
    required Animation<Offset> coveredSlide,
    required Widget child,
  }) {
    final direction = Directionality.of(context);
    return SlideTransition(
      position: coveredSlide,
      textDirection: direction,
      transformHitTests: false,
      child: SlideTransition(
        position: enterSlide,
        textDirection: direction,
        child: FadeTransition(opacity: enterFade, child: child),
      ),
    );
  }
}

enum _TabMotion { arriving, leaving }

class _ForwardPageTransitionsBuilder extends PageTransitionsBuilder {
  const _ForwardPageTransitionsBuilder();

  @override
  Duration get transitionDuration => AppMotion.route;

  @override
  Duration get reverseTransitionDuration => AppMotion.routeReverse;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => AppTransitions._forRoute(
    route,
    context,
    animation,
    secondaryAnimation,
    child,
  );
}

/// [inner], or no transition at all when the platform asks for reduced
/// motion. Also honours a tab switch (see [TabSwitcher]) the same way
/// [AppTransitions._forRoute] does, with the same rule: the structure never
/// changes, only what drives it.
class _ReducedMotionAware extends PageTransitionsBuilder {
  final PageTransitionsBuilder inner;

  const _ReducedMotionAware(this.inner);

  @override
  Duration get transitionDuration => inner.transitionDuration;

  @override
  Duration get reverseTransitionDuration => inner.reverseTransitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      inner.delegatedTransition;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final motion = AppTransitions._tabMotion[route];
    return FadeTransition(
      opacity: switch (motion) {
        null => kAlwaysCompleteAnimation,
        _TabMotion.arriving => AppTransitions._tabIn.animate(animation),
        _TabMotion.leaving => AppTransitions._tabOut.animate(animation),
      },
      child: inner.buildTransitions(
        route,
        context,
        motion == null ? animation : kAlwaysCompleteAnimation,
        AppTransitions._heldStill[route] == true
            ? kAlwaysDismissedAnimation
            : secondaryAnimation,
        child,
      ),
    );
  }
}

/// A route between peers — the bottom nav's destinations. See
/// [AppTransitions] for why these fade rather than travel.
///
/// Deliberately not a [MaterialRouteTransitionMixin]: the screen beneath
/// only animates toward a route that is one, so the Mushaf stays perfectly
/// still while a destination fades in over it, instead of drifting sideways
/// as if the reader had gone "deeper". The same goes the other way — see
/// [canTransitionTo].
///
/// ### Revealing the screen beneath
/// While this route is fully in, the screen under it is not painted at all
/// (that is what [opaque] buys). Painting it again is not free: the Mushaf's
/// first frame back has to draw a multi-megabyte page bitmap, which can hold
/// a frame up for most of a second. A fade started on that frame would have
/// its clock run out during the stall and jump straight to the end. So on
/// [didPop] this route first lets the screen beneath paint *underneath
/// itself*, still fully covering it, waits for that paint to land
/// ([TabSwitcher.afterPaint]), and only then fades — the reader sees a still
/// screen and then a smooth fade, never a freeze followed by a snap.
class FadeThroughPageRoute<T> extends PageRoute<T> {
  final WidgetBuilder builder;

  FadeThroughPageRoute({required this.builder, super.settings});

  @override
  Duration get transitionDuration => AppMotion.route;

  /// Shorter than the way in: leaving is a request to be somewhere already
  /// known, and should get there sooner.
  @override
  Duration get reverseTransitionDuration => AppMotion.routeReverse;

  @override
  bool get maintainState => true;

  @override
  bool get opaque => true;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  /// A peer arriving over this one leaves it exactly where it is — one tab
  /// replacing another is not "deeper".
  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) =>
      nextRoute is! FadeThroughPageRoute && super.canTransitionTo(nextRoute);

  /// [animation] with the tab curve each way — [AppTransitions._tabIn] going
  /// in, its flipped twin coming out. Built once and kept, because a
  /// [CurvedAnimation] listens to its parent until it is disposed.
  CurvedAnimation? _opacity;

  /// Between [didPop] and the fade actually starting — see the class doc.
  bool _holding = false;

  /// While a screen pushed in the same beat as this one is arriving over it
  /// (see [didChangeNext]).
  bool _eclipsed = false;

  bool _completed = false;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => builder(context);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final opacity = _opacity ??= CurvedAnimation(
      parent: animation,
      curve: AppTransitions._tabCurve,
      reverseCurve: AppTransitions._tabCurve.flipped,
    );
    // When this destination itself pushes a detail screen, it is covered the
    // same way any other screen is.
    final covered = AppTransitions.forward(
      context,
      kAlwaysCompleteAnimation,
      secondaryAnimation,
      child,
    );
    // The same four widgets whatever state this route is in — only their
    // values change — so the page underneath is never remounted.
    return Opacity(
      opacity: _eclipsed ? 0 : 1,
      child: IgnorePointer(
        ignoring: _holding,
        child: FadeTransition(opacity: opacity, child: covered),
      ),
    );
  }

  @override
  bool didPop(T? result) {
    final navigator = this.navigator;
    final mayHold =
        navigator != null &&
        !_holding &&
        overlayEntries.isNotEmpty &&
        // Already letting the screen beneath paint — nothing to warm.
        overlayEntries.first.opaque &&
        !(MediaQuery.maybeDisableAnimationsOf(navigator.context) ?? false);
    if (!mayHold) return super.didPop(result);

    // Hand the result over now rather than after the hold, so whoever
    // awaited this route (Sessions resuming a page, Tools jumping to one)
    // gets to move the screen beneath *before* it is painted.
    didComplete(result);
    overlayEntries.first.opaque = false;
    _holding = true;
    changedInternalState();
    unawaited(
      TabSwitcher.afterPaint().then((_) {
        if (!_holding || this.navigator == null) return;
        _holding = false;
        changedInternalState();
        super.didPop(result);
      }),
    );
    return true;
  }

  /// [didPop] may hand the result over early (see there); the route's own
  /// pop still calls this once more when the fade finally starts.
  @override
  void didComplete(T? result) {
    if (_completed) return;
    _completed = true;
    super.didComplete(result);
  }

  /// A detail screen pushed in the same beat as this one — the Hadith tab
  /// resuming the hadith the reader was last on — arrives as part of the
  /// *same* tab fade rather than sliding in over a destination that is still
  /// fading in itself; this route stays hidden underneath it until it has.
  /// Otherwise the two would cross-fade into each other on the way in.
  @override
  void didChangeNext(Route<dynamic>? nextRoute) {
    super.didChangeNext(nextRoute);
    final entering = animation?.status == AnimationStatus.forward;
    if (!entering ||
        nextRoute is! PageRoute ||
        nextRoute is FadeThroughPageRoute) {
      return;
    }
    final rider = nextRoute;
    final riderAnimation = rider.animation;
    if (riderAnimation == null || !riderAnimation.isAnimating) return;

    AppTransitions._tabMotion[rider] = _TabMotion.arriving;
    _eclipsed = true;
    changedInternalState();

    void settle(AnimationStatus status) {
      if (status.isAnimating) return;
      riderAnimation.removeStatusListener(settle);
      AppTransitions._tabMotion[rider] = null;
      if (rider.isActive) rider.changedInternalState();
      _eclipsed = false;
      if (isActive) changedInternalState();
    }

    riderAnimation.addStatusListener(settle);
  }

  @override
  void dispose() {
    _opacity?.dispose();
    super.dispose();
  }
}

/// Makes switching between the bottom nav's destinations one motion,
/// wherever the switch starts from.
///
/// A navigator observer only so it can see the route stack, which
/// [NavigatorState] keeps to itself; attach [instance] to the app's root
/// navigator. Without it every method falls back to plain pops and pushes,
/// so a screen tested on its own still works.
///
/// * [switchTo] — one peer to another (Fiqh → Hadith, or from a chapter
///   three levels into Hadith → Tools). The destination fades in over
///   whatever is on screen, which stays exactly as it is underneath; once it
///   is fully in, everything it replaced is removed without animation, out of
///   sight. The Mushaf at the root is never revealed on the way through.
/// * [returnTo] — back to the Mushaf from anywhere. The Mushaf is painted
///   under the current screen first ([afterPaint]), the screens in between
///   are dropped out of sight, and the current screen fades away over a
///   Mushaf that is already on screen and holds still.
class TabSwitcher extends NavigatorObserver {
  TabSwitcher._();

  static final TabSwitcher instance = TabSwitcher._();

  final List<Route<dynamic>> _stack = [];

  /// The screens a [switchTo] is replacing, waiting for its destination to
  /// be pushed.
  ({List<Route<dynamic>> outgoing, DateTime at})? _pending;

  bool _returning = false;

  /// How long a [switchTo] waits for its destination to be pushed. The
  /// Hadith tab looks up where the reader left off before it pushes, which
  /// takes a moment; anything slower than this is not that push.
  static const Duration _claimWindow = Duration(seconds: 1);

  /// Completes once what has just changed on screen has been drawn.
  ///
  /// Three frames, not one: a frame's raster runs behind the next frame's
  /// build, and the engine will not start a third while the first is still
  /// being drawn. So however long the first paint of a screen takes — the
  /// Mushaf's page bitmap is the slow one — this waits it out.
  static Future<void> afterPaint() async {
    for (var i = 0; i < 3; i++) {
      await SchedulerBinding.instance.endOfFrame;
    }
  }

  List<Route<dynamic>>? _above(Route<dynamic> anchor) {
    final index = _stack.indexOf(anchor);
    if (index < 0 || anchor.navigator == null) return null;
    return _stack.sublist(index + 1);
  }

  static bool _reduceMotion(NavigatorState navigator) =>
      MediaQuery.maybeDisableAnimationsOf(navigator.context) ?? false;

  /// Switches from whatever stands on top of [anchor] to the destination
  /// [open] pushes. See the class doc.
  void switchTo(Route<dynamic> anchor, VoidCallback open) {
    final outgoing = _above(anchor);
    if (outgoing == null) {
      anchor.navigator?.popUntil((route) => route == anchor);
      open();
      return;
    }
    _pending = outgoing.isEmpty
        ? null
        : (outgoing: outgoing, at: DateTime.now());
    open();
  }

  /// Fades back to [anchor] from whatever stands on top of it. See the
  /// class doc.
  Future<void> returnTo(Route<dynamic> anchor) async {
    _pending = null;
    final navigator = anchor.navigator;
    final above = _above(anchor);
    if (navigator == null || above == null || _reduceMotion(navigator)) {
      navigator?.popUntil((route) => route == anchor);
      return;
    }
    if (above.isEmpty || _returning) return;
    _returning = true;
    try {
      // 1. Let the Mushaf paint underneath, every screen above it still in
      //    place and covering it.
      for (final route in above) {
        if (route.overlayEntries.isNotEmpty) {
          route.overlayEntries.first.opaque = false;
        }
      }
      AppTransitions._heldStill[anchor] = true;
      if (anchor is ModalRoute) anchor.changedInternalState();
      await afterPaint();
      if (!anchor.isActive || anchor.navigator == null) return;

      // 2. Drop the screens in between — covered by the top one, so unseen.
      final top = _stack.last;
      for (final route in List.of(_stack)) {
        if (route == anchor || route == top) continue;
        if (above.contains(route) && route.isActive) {
          navigator.removeRoute(route);
        }
      }
      if (top == anchor) return;

      // 3. Fade the top one away. A tab route already does; anything else
      //    is told to for this one exit.
      if (top is PageRoute && top is! FadeThroughPageRoute) {
        AppTransitions._tabMotion[top] = _TabMotion.leaving;
        top.changedInternalState();
      }
      final leaving = top is ModalRoute ? top.animation : null;
      navigator.popUntil((route) => route == anchor);
      if (leaving != null && leaving.isAnimating) {
        final done = Completer<void>();
        void listener(AnimationStatus status) {
          if (status.isAnimating) return;
          leaving.removeStatusListener(listener);
          done.complete();
        }

        leaving.addStatusListener(listener);
        await done.future;
      }
    } finally {
      _returning = false;
      AppTransitions._heldStill[anchor] = null;
      if (anchor is ModalRoute && anchor.isActive) {
        anchor.changedInternalState();
      }
    }
  }

  /// Once [arrived] is fully on screen, removes every route in [outgoing]
  /// still beneath it.
  void _dropWhenArrived(Route<dynamic> arrived, List<Route<dynamic>> outgoing) {
    void drop() {
      final navigator = arrived.navigator;
      if (navigator == null || !arrived.isActive) return;
      // Something pushed in the same beat (see
      // [FadeThroughPageRoute.didChangeNext]) is still arriving over
      // [arrived], which stays hidden until it has — keep what it replaces
      // on screen until then.
      final top = _stack.last;
      if (top != arrived &&
          top is ModalRoute &&
          top.animation?.status == AnimationStatus.forward) {
        _dropWhenArrived(top, outgoing);
        return;
      }
      final arrivedAt = _stack.indexOf(arrived);
      for (final route in outgoing) {
        final at = _stack.indexOf(route);
        if (at >= 0 && at < arrivedAt && route.isActive) {
          navigator.removeRoute(route);
        }
      }
    }

    final animation = arrived is ModalRoute ? arrived.animation : null;
    if (animation == null || !animation.isAnimating) {
      // Never from inside the push that told us about [arrived]: the
      // navigator is still mid-update.
      scheduleMicrotask(drop);
      return;
    }
    void listener(AnimationStatus status) {
      if (status.isAnimating) return;
      animation.removeStatusListener(listener);
      if (status.isCompleted) scheduleMicrotask(drop);
    }

    animation.addStatusListener(listener);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute == null) _stack.clear();
    _stack.add(route);

    final pending = _pending;
    if (pending == null || pending.outgoing.contains(route)) return;
    _pending = null;
    if (DateTime.now().difference(pending.at) > _claimWindow) return;
    _dropWhenArrived(route, pending.outgoing);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _stack.remove(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _stack.remove(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = oldRoute == null ? -1 : _stack.indexOf(oldRoute);
    if (newRoute == null) {
      if (index >= 0) _stack.removeAt(index);
    } else if (index >= 0) {
      _stack[index] = newRoute;
    } else {
      _stack.add(newRoute);
    }
  }
}
