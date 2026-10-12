import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../data/flutter_compass_heading_source.dart';
import '../data/geolocator_qibla_location_source.dart';
import '../domain/qibla_calculator.dart';
import '../domain/world_cities.dart';
import 'qibla_provider.dart';
import 'widgets/qibla_compass_dial.dart';

/// The Qibla tool: an animated compass pointing at the Kaaba, derived from
/// the device's own GPS fix and magnetometer — entirely offline, the same
/// as every other tool under Tools.
///
/// Owns its [QiblaProvider] locally rather than through [AppDependencies]:
/// unlike Tasbih or Adkar there is nothing here to persist, and the
/// magnetometer subscription this provider opens should only run while this
/// screen is actually on screen.
class QiblaScreen extends StatelessWidget {
  const QiblaScreen({super.key});

  static Future<void> show(BuildContext context) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const QiblaScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => QiblaProvider(
        locationSource: const GeolocatorQiblaLocationSource(),
        compassSource: FlutterCompassHeadingSource(),
      ),
      child: const _QiblaView(),
    );
  }
}

class _QiblaView extends StatefulWidget {
  const _QiblaView();

  @override
  State<_QiblaView> createState() => _QiblaViewState();
}

class _QiblaViewState extends State<_QiblaView> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from the location/app settings screen: carry on automatically.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<QiblaProvider>().resumeAfterSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<QiblaProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.qiblaTitle),
        actions: [
          IconButton(
            icon: const Icon(FlutterRemix.close_line),
            tooltip: context.l10n.commonClose,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: SheetBody(
        child: SafeArea(
          child: switch (provider.status) {
            QiblaStatus.loading => const _LoadingView(),
            QiblaStatus.serviceDisabled => _StatusView(
              icon: FlutterRemix.map_pin_line,
              title: context.l10n.qiblaServiceOffTitle,
              subtitle: context.l10n.qiblaServiceOffBody,
              primaryLabel: context.l10n.qiblaOpenLocationSettings,
              onPrimary: provider.openLocationSettings,
            ),
            QiblaStatus.permissionDenied => _StatusView(
              icon: FlutterRemix.shield_cross_line,
              title: context.l10n.qiblaPermissionNeededTitle,
              subtitle: context.l10n.qiblaPermissionNeededBody,
              primaryLabel: context.l10n.qiblaAllowLocation,
              onPrimary: provider.retry,
            ),
            QiblaStatus.permissionDeniedForever => _StatusView(
              icon: FlutterRemix.shield_cross_line,
              title: context.l10n.qiblaPermissionDeniedTitle,
              subtitle: context.l10n.qiblaPermissionDeniedBody,
              primaryLabel: context.l10n.qiblaOpenAppSettings,
              onPrimary: provider.openAppSettings,
              secondaryLabel: context.l10n.commonTryAgain,
              onSecondary: provider.retry,
            ),
            QiblaStatus.positionUnavailable => _StatusView(
              icon: FlutterRemix.wifi_off_line,
              title: context.l10n.qiblaNoPositionTitle,
              subtitle: context.l10n.qiblaNoPositionBody,
              primaryLabel: context.l10n.commonTryAgain,
              onPrimary: provider.retry,
            ),
            QiblaStatus.ready => _ReadyView(provider: provider),
          },
        ),
      ),
    );
  }
}

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: scheme.primary),
          const SizedBox(height: AppSpacing.lg),
          Text(
            context.l10n.qiblaFindingLocation,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// One shared shape for every non-happy-path state (service off, permission
/// denied once, denied forever, no fix) — an icon, an explanation, and one
/// or two recovery actions, so which button to press is never a guess.
class _StatusView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const _StatusView({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.onSurface.withValues(alpha: 0.05),
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Icon(
                    icon,
                    size: AppSpacing.xxxl,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: scheme.onSurface,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xxl),
              FilledButton(onPressed: onPrimary, child: Text(primaryLabel)),
              if (secondaryLabel != null) ...[
                const SizedBox(height: AppSpacing.sm),
                TextButton(
                  onPressed: onSecondary,
                  child: Text(secondaryLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The compass itself, plus the stat row (bearing / heading / distance) and
/// calibration guidance once a fix is in hand.
class _ReadyView extends StatelessWidget {
  final QiblaProvider provider;

  const _ReadyView({required this.provider});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isPortrait =
        MediaQuery.orientationOf(context) == Orientation.portrait;

    final dial = Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340, maxHeight: 340),
            child: QiblaCompassDial(
              heading: provider.heading,
              qiblaBearing: provider.qiblaBearing,
              isAligned: provider.isAligned,
            ),
          ),
          if (provider.latitude != null && provider.longitude != null) ...[
            const SizedBox(height: AppSpacing.md),
            _UserLocationLabel(
              latitude: provider.latitude!,
              longitude: provider.longitude!,
            ),
          ],
        ],
      ),
    );

    final info = Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (provider.compassSupported && provider.heading != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: _DirectionBanner(
                heading: provider.heading!,
                qiblaBearing: provider.qiblaBearing,
                isAligned: provider.isAligned,
              ),
            ),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: context.l10n.qiblaLabel,
                  value: '${provider.qiblaBearing.round()}°',
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _StatTile(
                  label: context.l10n.qiblaHeading,
                  value: provider.heading == null
                      ? '—'
                      : '${provider.heading!.round()}°',
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _StatTile(
                  label: context.l10n.qiblaDistance,
                  value: _formatDistance(context.l10n, provider.distanceKm),
                ),
              ),
            ],
          ),
          if (!provider.compassSupported) ...[
            const SizedBox(height: AppSpacing.lg),
            _InlineNotice(
              icon: FlutterRemix.compass_3_line,
              color: scheme.onSurfaceVariant,
              text: context.l10n.qiblaNoCompass(provider.qiblaBearing.round()),
            ),
          ] else if (provider.needsCalibration) ...[
            const SizedBox(height: AppSpacing.lg),
            _InlineNotice(
              icon: FlutterRemix.refresh_line,
              color: scheme.secondary,
              text: context.l10n.qiblaCalibrate,
            ),
          ],
        ],
      ),
    );

    if (isPortrait) {
      return ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        children: [
          dial,
          const SizedBox(height: AppSpacing.lg),
          info,
        ],
      );
    }

    // Landscape: side by side, since the dial's natural square shape leaves
    // a lot of unused width below it in a portrait-only layout. Both
    // sides scroll rather than merely centre — a short landscape window
    // (a phone on its side) can be shorter than the dial's own column
    // (dial + location caption) plus padding, which centring alone would
    // only overflow rather than make room for.
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: Center(child: dial),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: info,
          ),
        ),
      ],
    );
  }

  static String _formatDistance(AppLocalizations l10n, double km) {
    if (km >= 100) return l10n.qiblaDistanceKm('${km.round()}');
    return l10n.qiblaDistanceKm(km.toStringAsFixed(1));
  }
}

/// Where the bearing and distance were actually computed from — the
/// device's own GPS fix, read once (see [QiblaProvider.retry]) and shown so
/// the reader can tell the compass apart from a guess: this is *where it
/// thinks you are*, not just where it says to face.
///
/// Named after the nearest of [WorldCities.all] rather than left as raw
/// digits — "near Mogadishu" reads at a glance. Entirely offline, the same
/// as every other Qibla calculation: no reverse-geocoding service, just a
/// bundled list and the same great-circle distance the bearing itself uses.
/// Far from all of them (open ocean, the poles, a gap in the list), the
/// nearest match stops meaning anything useful, so past
/// [_maxNamedDistanceKm] this falls back to the coordinates themselves.
class _UserLocationLabel extends StatelessWidget {
  final double latitude;
  final double longitude;

  const _UserLocationLabel({required this.latitude, required this.longitude});

  static const double _maxNamedDistanceKm = 300;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    final (city, distanceKm) = WorldCities.nearest(latitude, longitude);
    final label = distanceKm <= _maxNamedDistanceKm
        ? '${city.name}, ${city.country}'
        : _formatCoordinate(latitude, longitude);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          FlutterRemix.user_location_fill,
          size: AppIconSize.small,
          color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
        ),
        const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  static String _formatCoordinate(double latitude, double longitude) {
    final ns = latitude >= 0 ? 'N' : 'S';
    final ew = longitude >= 0 ? 'E' : 'W';
    return '${latitude.abs().toStringAsFixed(2)}°$ns, '
        '${longitude.abs().toStringAsFixed(2)}°$ew';
  }
}

/// Turns the raw heading/bearing numbers into the one thing every reader
/// actually needs, in words rather than degrees: which way to turn, or that
/// they're already facing the Kaaba. A compass rose is a learned skill —
/// this is not. The vibrate/sound cue on the dial (see [QiblaCompassDial])
/// covers "found it" for someone not looking at the screen; this covers
/// "which way" for everyone else.
class _DirectionBanner extends StatelessWidget {
  final double heading;
  final double qiblaBearing;
  final bool isAligned;

  const _DirectionBanner({
    required this.heading,
    required this.qiblaBearing,
    required this.isAligned,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    final IconData icon;
    final String label;
    final Color color;

    if (isAligned) {
      icon = FlutterRemix.check_line;
      label = context.l10n.qiblaFacing;
      color = scheme.tertiary;
    } else {
      // Positive: the Kaaba is clockwise of where the phone is pointing —
      // turning right (clockwise) closes the gap.
      final delta = QiblaCalculator.shortestAngleDelta(heading, qiblaBearing);
      color = scheme.primary;
      if (delta.abs() > 150) {
        icon = FlutterRemix.arrow_go_back_line;
        label = context.l10n.qiblaTurnAround;
      } else if (delta > 0) {
        icon = FlutterRemix.arrow_right_line;
        label = context.l10n.qiblaTurnRight;
      } else {
        icon = FlutterRemix.arrow_left_line;
        label = context.l10n.qiblaTurnLeft;
      }
    }

    return AnimatedSwitcher(
      duration: AppMotion.duration(context, AppMotion.standard),
      switchInCurve: AppMotion.enter,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween(begin: 0.95, end: 1.0).animate(animation),
          child: child,
        ),
      ),
      child: Container(
        key: ValueKey(label),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg,
        ),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: AppRadius.medium,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: AppIconSize.appBar),
            const SizedBox(width: AppSpacing.sm),
            Text(
              label,
              style: theme.textTheme.titleMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;

  const _StatTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.md,
        horizontal: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: AppRadius.medium,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineNotice extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _InlineNotice({
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: AppRadius.medium,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: AppIconSize.listInline, color: color),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
