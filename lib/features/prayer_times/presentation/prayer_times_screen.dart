import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../hijri_calendar/domain/hijri_date.dart';
import '../../hijri_calendar/presentation/hijri_labels.dart';
import '../../qibla/data/geolocator_qibla_location_source.dart';
import '../../qibla/domain/qibla_location_source.dart';
import '../../qibla/domain/world_cities.dart';
import '../../quran/presentation/quran_labels.dart';
import '../data/prayer_notification_service.dart';
import '../domain/prayer_alerts.dart';
import '../domain/prayer_times_calculator.dart';
import 'prayer_times_labels.dart';
import 'prayer_times_provider.dart';
import 'widgets/prayer_schedule_table.dart';
import 'widgets/prayer_settings_form.dart';
import 'widgets/sun_path_arc.dart';

/// Awqaat as-Salaat — today's prayer table for where the reader is, worked
/// out on the device from one GPS fix (the Qibla tool's own source).
///
/// The first visit asks how times should be calculated (see
/// [CalculationPicker]) before showing anything; after that the screen opens
/// on the day drawn as the sun's path ([SunPathArc]) with the date and place,
/// over the day's timeline, whose lifted row is the next prayer.
///
/// Owns its [PrayerTimesProvider] locally, like [QiblaScreen]: the countdown
/// ticker should only run while this screen is on screen.
class PrayerTimesScreen extends StatelessWidget {
  /// Defaults to the device GPS; tests pass a fake.
  final QiblaLocationSource? locationSource;

  /// Defaults to real local notifications; tests pass a fake.
  final PrayerNotifier? notifier;

  const PrayerTimesScreen({super.key, this.locationSource, this.notifier});

  static Future<void> show(BuildContext context) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const PrayerTimesScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => PrayerTimesProvider(
        locationSource: locationSource ?? const GeolocatorQiblaLocationSource(),
        notifier: notifier,
        notificationText: () => prayerNotificationText(context.l10n),
      ),
      child: const _PrayerTimesView(),
    );
  }
}

class _PrayerTimesView extends StatefulWidget {
  const _PrayerTimesView();

  @override
  State<_PrayerTimesView> createState() => _PrayerTimesViewState();
}

class _PrayerTimesViewState extends State<_PrayerTimesView>
    with WidgetsBindingObserver {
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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<PrayerTimesProvider>().resumeAfterSettings();
    }
  }

  bool _explaining = false;

  /// Says once why the Aadhan may come late, and offers the system page.
  Future<void> _explainExact(PrayerTimesProvider provider) async {
    if (!mounted || !provider.shouldAskExact) return;
    final l10n = context.l10n;
    final allow = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.prayerExactTitle),
        content: Text(l10n.prayerExactBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.onboardingNotNow),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.onboardingAllow),
          ),
        ],
      ),
    );
    await provider.exactAsked();
    if (allow == true && mounted) await provider.allowExact();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PrayerTimesProvider>();
    final l10n = context.l10n;

    if (provider.shouldAskExact &&
        !_explaining &&
        (ModalRoute.of(context)?.isCurrent ?? true)) {
      _explaining = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _explainExact(provider).whenComplete(() => _explaining = false),
      );
    }

    final Widget body = switch (provider.status) {
      PrayerTimesStatus.loading => const _LoadingView(),
      PrayerTimesStatus.serviceDisabled => _StatusView(
        icon: FlutterRemix.map_pin_line,
        title: l10n.qiblaServiceOffTitle,
        subtitle: l10n.prayerTimesServiceOffBody,
        primaryLabel: l10n.qiblaOpenLocationSettings,
        onPrimary: provider.openLocationSettings,
      ),
      PrayerTimesStatus.permissionDenied => _StatusView(
        icon: FlutterRemix.shield_cross_line,
        title: l10n.qiblaPermissionNeededTitle,
        subtitle: l10n.prayerTimesPermissionBody,
        primaryLabel: l10n.qiblaAllowLocation,
        onPrimary: provider.retry,
      ),
      PrayerTimesStatus.permissionDeniedForever => _StatusView(
        icon: FlutterRemix.shield_cross_line,
        title: l10n.qiblaPermissionDeniedTitle,
        subtitle: l10n.prayerTimesPermissionDeniedBody,
        primaryLabel: l10n.qiblaOpenAppSettings,
        onPrimary: provider.openAppSettings,
        secondaryLabel: l10n.commonTryAgain,
        onSecondary: provider.retry,
      ),
      PrayerTimesStatus.positionUnavailable => _StatusView(
        icon: FlutterRemix.wifi_off_line,
        title: l10n.qiblaNoPositionTitle,
        subtitle: l10n.qiblaNoPositionBody,
        primaryLabel: l10n.commonTryAgain,
        onPrimary: provider.retry,
      ),
      PrayerTimesStatus.ready when provider.needsSetup => PrayerSettingsForm(
        key: const ValueKey('setup'),
        initialMethod: provider.suggestedMethod,
        initialMadhab: provider.madhab,
        initialNotify: provider.notify,
        initialAutoLocation: provider.autoLocation,
        initialVoice: provider.voice,
        initialAlerts: provider.alerts,
        suggested: provider.suggestedMethod,
        confirmLabel: l10n.prayerSetupConfirm,
        showIntro: true,
        onConfirm: (r) => _apply(provider, r),
      ),
      PrayerTimesStatus.ready => _ReadyView(
        key: const ValueKey('table'),
        provider: provider,
      ),
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.prayerTimesTitle),
        actions: [
          if (provider.status == PrayerTimesStatus.ready &&
              !provider.needsSetup)
            IconButton(
              icon: const Icon(FlutterRemix.settings_3_line),
              tooltip: l10n.prayerSettingsTitle,
              onPressed: () => _openPrayerSettings(context, provider),
            ),
        ],
      ),
      body: SheetBody(
        child: SafeArea(
          // Setup → table is a one-time change of place, so it crossfades;
          // everything else swaps instantly.
          child: AnimatedSwitcher(
            duration: AppMotion.duration(context, AppMotion.standard),
            switchInCurve: AppMotion.enter,
            switchOutCurve: AppMotion.exit,
            child: KeyedSubtree(
              key: ValueKey(
                provider.status == PrayerTimesStatus.ready
                    ? (provider.needsSetup ? 'setup' : 'table')
                    : provider.status.name,
              ),
              child: body,
            ),
          ),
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

/// Same shape as the Qibla screen's recovery states: an icon, why, and the
/// one button that fixes it.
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
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.of(context).tint,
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

/// What the list under the hero card covers.
enum _ScheduleRange { today, week, month }

class _ReadyView extends StatefulWidget {
  final PrayerTimesProvider provider;

  const _ReadyView({super.key, required this.provider});

  @override
  State<_ReadyView> createState() => _ReadyViewState();
}

class _ReadyViewState extends State<_ReadyView> {
  _ScheduleRange _range = _ScheduleRange.today;

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;
    final l10n = context.l10n;
    final day = provider.today!;
    final next = provider.nextPrayer!;
    final now = provider.now;
    final nextIsToday = _sameDay(next.$2, day.date);

    final card = _DayCard(
      day: day,
      prayer: next.$1,
      time: next.$2,
      now: now,
      nextIsToday: nextIsToday,
      latitude: provider.latitude!,
      longitude: provider.longitude!,
    );

    String rangeName(_ScheduleRange r) => switch (r) {
      _ScheduleRange.today => l10n.prayerTimesToday,
      _ScheduleRange.week => l10n.prayerTimesWeek,
      _ScheduleRange.month => l10n.prayerTimesMonth,
    };

    // The pill names the range; the title names the period it covers, so
    // the two never say the same thing twice.
    String dayMonth(DateTime d) =>
        '${d.day} ${l10n.gregorianMonthName(d.month)}';
    final weekEnd = DateTime(day.date.year, day.date.month, day.date.day + 6);
    final period = localizeDigits(switch (_range) {
      _ScheduleRange.today => l10n.weekdayName(day.date.weekday - 1),
      _ScheduleRange.week => '${dayMonth(day.date)} – ${dayMonth(weekEnd)}',
      _ScheduleRange.month =>
        '${l10n.gregorianMonthName(day.date.month)} ${day.date.year}',
    }, l10n);

    final header = Padding(
      padding: const EdgeInsetsDirectional.only(
        start: AppSpacing.xs,
        top: AppSpacing.md,
        bottom: AppSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(child: SectionHeader(period, padding: EdgeInsets.zero)),
          _RangeChip(
            value: _range,
            label: rangeName,
            tooltip: l10n.prayerScheduleFilter,
            onChanged: (r) => setState(() => _range = r),
          ),
        ],
      ),
    );
    const padding = EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.sm,
      AppSpacing.lg,
      AppSpacing.md,
    );
    final nextToday = nextIsToday ? next.$1 : null;

    final Widget schedule = switch (_range) {
      _ScheduleRange.today => _Timeline(
        day: day,
        now: now,
        next: nextToday,
        iqamah: provider.pendingIqamah,
      ),
      _ScheduleRange.week => PrayerScheduleTable(
        days: provider.scheduleFrom(day.date, 7),
        today: day.date,
      ),
      _ScheduleRange.month => PrayerScheduleTable(
        days: provider.scheduleFrom(
          DateTime(day.date.year, day.date.month),
          DateUtils.getDaysInMonth(day.date.year, day.date.month),
        ),
        today: day.date,
      ),
    };

    // Rows keep one fixed size on every phone; a short screen scrolls
    // rather than squeezing them.
    return ListView(
      padding: padding,
      children: [
        if (provider.alertsProblem case final problem?) ...[
          _AlertsProblemCard(problem: problem, onTurnOn: provider.turnOnAlerts),
          const SizedBox(height: AppSpacing.sm),
        ],
        card,
        header,
        // Switching range cross-fades with a slight rise, top-anchored so
        // the shorter list doesn't jump while the longer one leaves.
        AnimatedSwitcher(
          duration: AppMotion.duration(context, AppMotion.standard),
          switchInCurve: AppMotion.enter,
          switchOutCurve: AppMotion.exit,
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topCenter,
            children: [...previous, ?current],
          ),
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, 0.015),
                end: Offset.zero,
              ).animate(a),
              child: child,
            ),
          ),
          child: KeyedSubtree(key: ValueKey(_range), child: schedule),
        ),
      ],
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

/// Over the day card while no Aadhan will play: why, and the one button
/// that fixes it. Coloured as a warning only when the phone is what blocks
/// it — "off" may well be the reader's own choice.
class _AlertsProblemCard extends StatelessWidget {
  final PrayerAlertsProblem problem;
  final VoidCallback onTurnOn;

  const _AlertsProblemCard({required this.problem, required this.onTurnOn});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final l10n = context.l10n;
    final blocked = problem == PrayerAlertsProblem.blocked;
    final ink = blocked ? colors.onWarningContainer : scheme.onSurface;

    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: blocked ? colors.warningContainer : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(
            FlutterRemix.notification_off_line,
            color: ink,
            size: AppIconSize.listInline,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  blocked ? l10n.prayerBlockedTitle : l10n.prayerOffTitle,
                  style: theme.textTheme.titleSmall?.copyWith(color: ink),
                ),
                Text(
                  blocked ? l10n.prayerBlockedBody : l10n.prayerOffBody,
                  style: theme.textTheme.bodySmall?.copyWith(color: ink),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onTurnOn,
            style: TextButton.styleFrom(foregroundColor: ink),
            child: Text(l10n.prayerAlertsTurnOn),
          ),
        ],
      ),
    );
  }
}

/// The range picker beside the list's title: a small pill (calendar icon,
/// current range, chevron) whose menu opens right under it.
class _RangeChip extends StatelessWidget {
  final _ScheduleRange value;
  final String Function(_ScheduleRange) label;
  final String tooltip;
  final ValueChanged<_ScheduleRange> onChanged;

  const _RangeChip({
    required this.value,
    required this.label,
    required this.tooltip,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);

    return MenuAnchor(
      alignmentOffset: const Offset(0, AppSpacing.xs),
      style: const MenuStyle(
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: AppRadius.medium),
        ),
      ),
      menuChildren: [
        for (final r in _ScheduleRange.values)
          MenuItemButton(
            onPressed: () => onChanged(r),
            leadingIcon: SizedBox.square(
              dimension: 18,
              child: r == value
                  ? Icon(
                      FlutterRemix.check_line,
                      size: 18,
                      color: colors.accent,
                    )
                  : null,
            ),
            child: Text(
              label(r),
              style: TextStyle(
                fontWeight: r == value ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
      ],
      builder: (context, controller, _) => Tooltip(
        message: tooltip,
        child: Material(
          color: colors.tint,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.pill,
            side: BorderSide(color: scheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () =>
                controller.isOpen ? controller.close() : controller.open(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 36),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  AppSpacing.xs,
                  AppSpacing.sm,
                  AppSpacing.xs,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      FlutterRemix.calendar_2_line,
                      size: 16,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      label(value),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      FlutterRemix.arrow_down_s_line,
                      size: 18,
                      color: scheme.onSurfaceVariant,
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

/// The page's anchor: a short panel in the app bar's own navy showing where
/// the sun is in the day, with the date (Hijri first) and the place along its
/// foot. It stays low so the whole day's prayers fit under it: the next
/// prayer and its countdown live in the timeline's lifted row. Only after
/// Isha, when no row can be lifted, does the card name the next prayer.
class _DayCard extends StatelessWidget {
  final PrayerDay day;
  final Prayer prayer;
  final DateTime time;
  final DateTime now;

  /// False after Isha, when the next prayer is tomorrow's Fajr.
  final bool nextIsToday;
  final double latitude;
  final double longitude;

  const _DayCard({
    required this.day,
    required this.prayer,
    required this.time,
    required this.now,
    required this.nextIsToday,
    required this.latitude,
    required this.longitude,
  });

  static const double _maxNamedDistanceKm = 300;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final l10n = context.l10n;
    final ink = colors.onFrame;
    final muted = colors.onFrameMuted;

    final (city, distanceKm) = WorldCities.nearest(latitude, longitude);
    final place = distanceKm <= _maxNamedDistanceKm
        ? city.name
        : localizeDigits(
            '${latitude.abs().toStringAsFixed(1)}°${latitude >= 0 ? 'N' : 'S'} '
            '${longitude.abs().toStringAsFixed(1)}°${longitude >= 0 ? 'E' : 'W'}',
            l10n,
          );

    final small = theme.textTheme.bodySmall?.copyWith(color: muted);

    return Container(
      decoration: BoxDecoration(
        color: colors.frame,
        borderRadius: AppRadius.large,
        border: Border.all(color: ink.withValues(alpha: 0.08)),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.md,
        AppSpacing.xl,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!nextIsToday) ...[
            Text(
              '${l10n.prayerTimesNext} · ${l10n.prayerName(prayer)} '
              '${formatPrayerTime(context, time)} · '
              '${l10n.prayerTimesIn(formatRemaining(l10n, time.difference(now)))}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: ink,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          SunPathArc(
            day: day,
            now: now,
            next: prayer,
            height: 64,
            curveColor: muted,
            horizonColor: ink.withValues(alpha: 0.18),
            dotColor: ink,
            haloColor: ink.withValues(alpha: 0.16),
            ringFillColor: colors.frame,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            localizeDigits(l10n.hijriDate(HijriDate.fromGregorian(now)), l10n),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: ink,
              fontWeight: FontWeight.w700,
            ),
          ),
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    localizeDigits(
                      '${l10n.weekdayName(now.weekday - 1)}${l10n.localeName == 'ar' ? '،' : ','} '
                      '${l10n.gregorianDate(now)}',
                      l10n,
                    ),
                    style: small,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Icon(FlutterRemix.map_pin_2_line, size: 14, color: muted),
              const SizedBox(width: AppSpacing.xs),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(
                  place,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: small,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The day as a stack of rows, one per time: an icon disc, the name and the
/// time. Prayers already past step back (dimmed); the next one is lifted —
/// tinted, ringed in the accent, its disc filled, with the countdown under
/// its name. Sunrise is muted: it ends Fajr but is not a prayer.
class _Timeline extends StatelessWidget {
  final PrayerDay day;
  final DateTime now;
  final Prayer? next;

  /// A prayer whose Aadhan has gone and whose Iqamah is still to come.
  final (Prayer, DateTime)? iqamah;

  const _Timeline({
    required this.day,
    required this.now,
    required this.next,
    required this.iqamah,
  });

  /// Width of the Aadhan and the Iqamah column, in the rows and the heading.
  static const double columnWidth = 76;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final headStyle = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontWeight: FontWeight.w700,
    );
    Widget heading(String text) => SizedBox(
      width: columnWidth,
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: headStyle,
      ),
    );

    return Column(
      children: [
        // Column headings, inset to line up with the rows' time columns.
        Padding(
          padding: const EdgeInsetsDirectional.only(
            end: AppSpacing.lg + 1,
            bottom: AppSpacing.sm,
          ),
          child: Row(
            children: [
              const Spacer(),
              heading(l10n.prayerColumnAdhan),
              heading(l10n.prayerColumnIqamah),
            ],
          ),
        ),
        for (var i = 0; i < Prayer.values.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          _PrayerRow(
            prayer: Prayer.values[i],
            time: day[Prayer.values[i]],
            now: now,
            isNext: Prayer.values[i] == next,
            isPast: !day[Prayer.values[i]].isAfter(now),
            pendingIqamah: switch (iqamah) {
              (final p, final at) when p == Prayer.values[i] => at,
              _ => null,
            },
          ),
        ],
      ],
    );
  }
}

class _PrayerRow extends StatelessWidget {
  final Prayer prayer;
  final DateTime time;
  final DateTime now;
  final bool isNext;
  final bool isPast;

  /// Set while this prayer's Iqamah is still to come; the row then counts
  /// down to it and is not dimmed.
  final DateTime? pendingIqamah;

  const _PrayerRow({
    required this.prayer,
    required this.time,
    required this.now,
    required this.isNext,
    required this.isPast,
    required this.pendingIqamah,
  });

  static const double _rowHeight = 64;

  static IconData _iconFor(Prayer prayer) => switch (prayer) {
    Prayer.fajr => FlutterRemix.moon_clear_line,
    Prayer.sunrise => FlutterRemix.sun_foggy_line,
    Prayer.dhuhr => FlutterRemix.sun_line,
    Prayer.asr => FlutterRemix.sun_cloudy_line,
    Prayer.maghrib => FlutterRemix.haze_line,
    Prayer.isha => FlutterRemix.moon_line,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final l10n = context.l10n;
    final slim = !prayer.isPrayer;
    const disc = 34.0;

    final nameStyle = theme.textTheme.titleMedium?.copyWith(
      color: slim ? scheme.onSurfaceVariant : scheme.onSurface,
      fontWeight: isNext ? FontWeight.w800 : FontWeight.w600,
    );
    final timeStyle = nameStyle?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Semantics(
      selected: isNext,
      child: AnimatedOpacity(
        opacity: isPast && !isNext && pendingIqamah == null ? 0.55 : 1,
        duration: AppMotion.duration(context, AppMotion.standard),
        child: AnimatedContainer(
          duration: AppMotion.duration(context, AppMotion.standard),
          curve: AppMotion.enter,
          // One height for every row, the next one included: its countdown
          // fits inside. Only a very large text size makes a row grow.
          constraints: const BoxConstraints(minHeight: _rowHeight),
          alignment: AlignmentDirectional.centerStart,
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: isNext ? colors.tint : theme.cardTheme.color,
            borderRadius: AppRadius.large,
            border: Border.all(
              color: isNext ? colors.accent : scheme.outlineVariant,
              width: isNext ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: disc,
                height: disc,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isNext ? colors.accent : colors.tint,
                ),
                child: Icon(
                  _iconFor(prayer),
                  size: AppIconSize.listInline,
                  color: isNext ? colors.onAccent : scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.prayerName(prayer), style: nameStyle),
                    if (isNext)
                      Text(
                        l10n.prayerTimesIn(
                          formatRemaining(l10n, time.difference(now)),
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    else if (pendingIqamah case final at?)
                      Text(
                        l10n.prayerIqamahIn(
                          formatRemaining(l10n, at.difference(now)),
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
              // Aadhan and Iqamah are two columns of their own, under the
              // headings _Timeline draws above the rows.
              SizedBox(
                width: _Timeline.columnWidth,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatPrayerTime(context, time),
                    style: timeStyle,
                  ),
                ),
              ),
              SizedBox(
                width: _Timeline.columnWidth,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    switch (IqamahConfig.iqamahFor(prayer, time)) {
                      final iq? => formatPrayerTime(context, iq),
                      null => '—',
                    },
                    style: timeStyle?.copyWith(
                      color: isNext
                          ? colors.accent
                          : (slim
                                ? scheme.onSurfaceVariant
                                : scheme.onSurface.withValues(alpha: 0.75)),
                      fontWeight: FontWeight.w600,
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

/// Prayer settings — method, madhab, notifications and GPS — on their own
/// page behind the app bar's gear.
void _openPrayerSettings(BuildContext context, PrayerTimesProvider provider) {
  final l10n = context.l10n;
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (pageContext) => Scaffold(
        appBar: AppBar(title: Text(l10n.prayerSettingsTitle)),
        body: SheetBody(
          child: SafeArea(
            child: ListenableBuilder(
              listenable: provider,
              builder: (_, _) => PrayerSettingsForm(
                initialMethod: provider.method,
                initialMadhab: provider.madhab,
                initialNotify: provider.notify,
                initialAutoLocation: provider.autoLocation,
                initialVoice: provider.voice,
                initialAlerts: provider.alerts,
                suggested: provider.suggestedMethod,
                confirmLabel: l10n.prayerSettingsSave,
                onAllowExact: provider.needsExactPermission
                    ? provider.allowExact
                    : null,
                onConfirm: (r) {
                  _apply(provider, r);
                  Navigator.of(pageContext).pop();
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void _apply(PrayerTimesProvider provider, PrayerSettingsResult r) {
  provider.applySettings(
    method: r.method,
    madhab: r.madhab,
    notify: r.notify,
    autoLocation: r.autoLocation,
    voice: r.voice,
    alerts: r.alerts,
  );
}
