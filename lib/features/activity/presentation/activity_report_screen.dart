import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/mushaf.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_transitions.dart';
import '../../../core/widgets/progress_gauge.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../adkar/domain/adhkar_routine.dart';
import '../../adkar/domain/adkar.dart';
import '../../adkar/presentation/adkar_provider.dart';
import '../../hadith/presentation/hadith_provider.dart';
import '../../quran/domain/quran_metadata_repository.dart';
import '../../quran/domain/surah.dart';
import '../../quran/presentation/quran_labels.dart';
import '../../reading_progress/presentation/reading_progress_provider.dart';
import '../../tasbih/presentation/tasbih_provider.dart';
import '../../tasbih/presentation/widgets/tasbih_labels.dart';
import '../domain/activity_report.dart';
import 'activity_provider.dart';
import 'widgets/report_widgets.dart';

/// The Library's Activity Report: what the reader has actually done across
/// the app — Quran, Khatma, the Morning and Evening adkar, Hadith, Adkar and
/// Tasbih — by day, week or month, drawn from [ActivityProvider]'s log and
/// Tasbih's own daily log. Nothing here is estimated: a figure is a count of
/// recorded events, and a day before recording began simply shows nothing.
class ActivityReportScreen extends StatefulWidget {
  const ActivityReportScreen({super.key});

  static Future<void> show(BuildContext context) => Navigator.of(
    context,
  ).push(FadeThroughPageRoute(builder: (_) => const ActivityReportScreen()));

  @override
  State<ActivityReportScreen> createState() => _ActivityReportScreenState();
}

class _ActivityReportScreenState extends State<ActivityReportScreen> {
  ReportPeriod _period = ReportPeriod.week;
  DateTime? _anchor;
  QuranPageFacts? _quran;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_quran == null) {
      try {
        final meta = context.read<QuranMetadataRepository>();
        _quran = QuranPageFacts.from(meta.getPages(), meta.getSurahs());
      } on Object {
        // Metadata not loaded (tests): Quran figures fall back to pages.
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = AppColors.of(context);
    final activity = context.watch<ActivityProvider>();
    final tasbih = context.watch<TasbihProvider>();
    final adkar = context.watch<AdkarProvider>();
    final report = ActivityReport(
      days: activity.days,
      tasbihLog: tasbih.dailyLog,
      khatma: activity.khatma,
      today: activity.now,
      quran: _quran,
      morning: adkar.routine(AdhkarRoutine.morning),
      evening: adkar.routine(AdhkarRoutine.evening),
    );
    final anchor = _anchor ?? report.today;
    final view = _ReportView(
      report: report,
      period: _period,
      anchor: anchor,
      onPeriod: (p) => setState(() => _period = p),
      onAnchor: (d) => setState(() => _anchor = d),
      onOpenDay: (d) => setState(() {
        _period = ReportPeriod.day;
        _anchor = d;
      }),
    );

    final tabs = <(String, Widget)>[
      (l10n.activityTabOverview, _OverviewTab(view)),
      (l10n.activityTabQuran, _QuranTab(view)),
      (l10n.activityTabKhatma, _KhatmaTab(view)),
      (l10n.activityTabRoutines, _RoutinesTab(view)),
      (l10n.activityTabHadith, _HadithTab(view)),
      (l10n.activityTabAdkar, _AdkarTab(view)),
      (l10n.activityTabTasbih, _TasbihTab(view)),
    ];

    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.activityTitle),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: colors.onFrame,
            unselectedLabelColor: colors.onFrameMuted,
            indicatorColor: colors.onFrame,
            dividerColor: Colors.transparent,
            tabs: [for (final t in tabs) Tab(text: t.$1)],
          ),
        ),
        body: SheetBody(
          child: TabBarView(children: [for (final t in tabs) t.$2]),
        ),
      ),
    );
  }
}

/// What every tab is built from: the report, and the period it is set to.
class _ReportView {
  final ActivityReport report;
  final ReportPeriod period;
  final DateTime anchor;
  final ValueChanged<ReportPeriod> onPeriod;
  final ValueChanged<DateTime> onAnchor;
  final ValueChanged<DateTime> onOpenDay;

  _ReportView({
    required this.report,
    required this.period,
    required this.anchor,
    required this.onPeriod,
    required this.onAnchor,
    required this.onOpenDay,
  });

  late final List<DateTime> span = daysOf(period, anchor);
  late final List<DateTime> elapsed = report.elapsed(span);
  late final List<DateTime> chartDays = chartDaysOf(period, anchor);
  DateTime get today => report.today;

  Widget periodBar() => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: PeriodBar(
      period: period,
      anchor: anchor,
      today: today,
      onPeriod: onPeriod,
      onAnchor: onAnchor,
    ),
  );

  /// "3 of 7 days".
  String daysLabel(BuildContext context, int active) => context.l10n
      .activityOfTotal(
        fmtCount(context, active),
        context.l10n.activityDays(elapsed.length),
      );

  double share(int active) =>
      elapsed.isEmpty ? 0 : active / elapsed.length;
}

/// A tab's scrolling column, padded clear of the system's bottom inset.
class _TabList extends StatelessWidget {
  final List<Widget> children;

  const _TabList(this.children);

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
      ),
      children: children,
    );
  }
}

/// Buckets a count into a heat level 0..4 — thresholds chosen per measure so
/// an ordinary day sits mid-scale rather than at the top.
int _bucket(int n, List<int> thresholds) {
  if (n <= 0) return 0;
  var level = 1;
  for (final t in thresholds) {
    if (n >= t) level++;
  }
  return level.clamp(0, 4);
}

Widget _calendar(
  BuildContext context,
  _ReportView v,
  int Function(DateTime) level, {
  int levels = 4,
}) => ReportCard(
  title: context.l10n.activityCalendar,
  child: HeatCalendar(
    month: v.anchor,
    today: v.today,
    level: level,
    levels: levels,
    onDay: v.onOpenDay,
  ),
);

// ── Overview ───────────────────────────────────────────────────────────

class _OverviewTab extends StatelessWidget {
  final _ReportView v;
  const _OverviewTab(this.v);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final r = v.report;
    final theme = Theme.of(context);
    final active = r.count(v.elapsed, r.activeOn);
    final features = <(String, bool Function(DateTime))>[
      (l10n.activityTabQuran, r.quranActiveOn),
      (l10n.activityTabRoutines, r.routinesActiveOn),
      (l10n.activityTabHadith, r.hadithActiveOn),
      (l10n.activityTabAdkar, r.adkarActiveOn),
      (l10n.activityTabTasbih, r.tasbihActiveOn),
    ];
    return _TabList([
      v.periodBar(),
      StreakBanner(
        current: r.currentStreak(r.activeOn),
        best: r.bestStreak(r.activeOn),
        footer:
            '${l10n.activityAllTime}: ${l10n.activityDays(r.activeDaysEver)}',
      ),
      ReportCard(
        title: l10n.activityAcrossApp,
        child: Column(
          children: [
            StatGrid(
              tiles: [
                StatTile(
                  label: l10n.activityPages,
                  value: fmtCount(context, r.sum(v.span, r.pagesOn)),
                ),
                StatTile(
                  label: l10n.activityHadithRead,
                  value: fmtCount(context, r.sum(v.span, r.hadithOn)),
                ),
                StatTile(
                  label: l10n.activityRepetitions,
                  value: fmtCount(context, r.sum(v.span, r.adkarTapsOn)),
                ),
                StatTile(
                  label: l10n.activityDhikrCounted,
                  value: fmtCount(context, r.sum(v.span, r.tasbihTapsOn)),
                ),
              ],
            ),
            if (active == 0 && r.firstRecordedDay == null) ...[
              const SizedBox(height: AppSpacing.md),
              EmptyNote(text: l10n.activityEmptyHint),
            ],
          ],
        ),
      ),
      ReportCard(
        title: l10n.activityConsistency,
        trailing: Text(
          fmtPercent(context, v.share(active)),
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        child: Column(
          children: [
            ProgressRow(
              label: l10n.activityActiveDays,
              value: v.daysLabel(context, active),
              fraction: v.share(active),
            ),
            const Divider(height: AppSpacing.xl),
            for (final f in features)
              ProgressRow(
                label: f.$1,
                value: fmtCount(context, r.count(v.elapsed, f.$2)),
                fraction: v.share(r.count(v.elapsed, f.$2)),
              ),
          ],
        ),
      ),
      _calendar(context, v, r.featuresOn),
      ReportCard(
        title: l10n.activityAchievements,
        child: _Achievements(r.achievements),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        child: Text(
          l10n.activityCountingNote,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    ]);
  }
}

class _Achievements extends StatelessWidget {
  final List<Achievement> items;
  const _Achievements(this.items);

  String _title(AppLocalizations l10n, AchievementKind kind) => switch (kind) {
    AchievementKind.firstPage => l10n.activityAchFirstPage,
    AchievementKind.pages100 => l10n.activityAchPages100,
    AchievementKind.firstKhatma => l10n.activityAchFirstKhatma,
    AchievementKind.streak7 => l10n.activityAchStreak7,
    AchievementKind.streak30 => l10n.activityAchStreak30,
    AchievementKind.routines7 => l10n.activityAchRoutines7,
    AchievementKind.hadith100 => l10n.activityAchHadith100,
    AchievementKind.tasbih1000 => l10n.activityAchTasbih1000,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    // Earned first, then the nearest to being earned.
    final sorted = [...items]
      ..sort((a, b) {
        if (a.earned != b.earned) return a.earned ? -1 : 1;
        return b.fraction.compareTo(a.fraction);
      });
    return Column(
      children: [
        for (final a in sorted)
          Semantics(
            container: true,
            label:
                '${_title(l10n, a.kind)}: '
                '${a.earned ? l10n.activityDone : '${a.value.clamp(0, a.goal)} / ${a.goal}'}',
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs + 2),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: a.earned ? colors.actionFill : colors.tint,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      a.earned
                          ? FlutterRemix.medal_fill
                          : FlutterRemix.medal_line,
                      size: 20,
                      color: a.earned ? colors.onActionFill : muted,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _title(l10n, a.kind),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: a.earned ? FontWeight.w600 : null,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        if (a.earned)
                          Text(
                            l10n.activityDone,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.success,
                            ),
                          )
                        else
                          Row(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: AppRadius.pill,
                                  child: LinearProgressIndicator(
                                    value: a.fraction,
                                    minHeight: 4,
                                    color: colors.actionFill,
                                    backgroundColor: theme
                                        .colorScheme
                                        .outlineVariant
                                        .withValues(alpha: 0.5),
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Text(
                                '${fmtCount(context, a.value.clamp(0, a.goal))} / ${fmtCount(context, a.goal)}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: muted,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ── Quran ──────────────────────────────────────────────────────────────

class _QuranTab extends StatelessWidget {
  final _ReportView v;
  const _QuranTab(this.v);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final r = v.report;
    final pages = r.sum(v.span, r.pagesOn);
    final active = r.count(v.elapsed, r.quranActiveOn);
    final top = r.topSurahs(v.span);
    final surahs = {for (final s in r.quran?.surahs ?? const <Surah>[]) s.number: s};
    final topMax = top.isEmpty ? 1 : top.first.value;
    return _TabList([
      v.periodBar(),
      ReportCard(
        child: StatGrid(
          tiles: [
            StatTile(label: l10n.activityPages, value: fmtCount(context, pages)),
            StatTile(
              label: l10n.activityAyahs,
              value: fmtCount(context, r.sum(v.span, r.ayahsOn)),
            ),
            StatTile(
              label: l10n.activitySurahs,
              value: fmtCount(context, r.surahsIn(v.span).length),
            ),
            StatTile(
              label: l10n.activityJuz,
              value: fmtCount(context, r.juzIn(v.span).length),
            ),
          ],
        ),
      ),
      ReportCard(
        child: ActivityBarChart(
          days: v.chartDays,
          value: r.pagesOn,
          today: v.today,
          unit: l10n.activityPages,
        ),
      ),
      ReportCard(
        child: StatGrid(
          tiles: [
            StatTile(
              label: l10n.activityDailyAverage,
              value: fmtDecimal(
                context,
                v.elapsed.isEmpty ? 0 : pages / v.elapsed.length,
              ),
              caption: l10n.activityPages,
            ),
            StatTile(
              label: l10n.activityActiveDays,
              value: fmtCount(context, active),
              caption: fmtPercent(context, v.share(active)),
            ),
            StatTile(
              label: l10n.activityCurrentStreak,
              value: fmtCount(context, r.currentStreak(r.quranActiveOn)),
              caption: l10n.activityDays(r.currentStreak(r.quranActiveOn)),
            ),
            StatTile(
              label: l10n.activityAllTime,
              value: fmtCount(context, r.lifetimePages),
              caption: l10n.activityPages,
            ),
          ],
        ),
      ),
      ReportCard(
        title: l10n.activityTopSurahs,
        child: top.isEmpty
            ? EmptyNote(text: l10n.activityEmptyPeriod)
            : Column(
                children: [
                  for (final e in top)
                    ProgressRow(
                      label:
                          surahs[e.key]?.localizedName(l10n) ??
                          fmtCount(context, e.key),
                      value: l10n.activityPagesCount(e.value),
                      fraction: e.value / topMax,
                    ),
                ],
              ),
      ),
      _calendar(context, v, (d) => _bucket(r.pagesOn(d), const [3, 6, 11])),
    ]);
  }
}

// ── Khatma ─────────────────────────────────────────────────────────────

class _KhatmaTab extends StatelessWidget {
  final _ReportView v;
  const _KhatmaTab(this.v);

  Future<void> _confirmRestart(BuildContext context) async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.activityKhatmaRestart),
        content: Text(l10n.activityKhatmaRestartConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.activityKhatmaRestart),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<ActivityProvider>().startNewKhatma();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final r = v.report;
    final k = r.khatma;
    final read = k.pages.length;
    final pace = r.khatmaPace;
    final forecast = r.khatmaForecast;
    final byJuz = r.khatmaByJuz();
    final lastPage = _lastReadPage(context);

    return _TabList([
      ReportCard(
        title: l10n.activityKhatmaCurrent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: ProgressGauge(
                value: r.khatmaFraction,
                size: 152,
                color: colors.actionFill,
                strokeWidth: 12,
                suffix: '%',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              l10n.activityOfTotal(
                fmtCount(context, read),
                l10n.activityPagesCount(Mushaf.pageCount),
              ),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (k.started == null) ...[
              const SizedBox(height: AppSpacing.sm),
              EmptyNote(text: l10n.activityKhatmaNotStarted),
            ],
            const SizedBox(height: AppSpacing.lg),
            StatGrid(
              tiles: [
                StatTile(
                  label: l10n.activityKhatmaStarted,
                  value: k.started == null
                      ? '–'
                      : fmtDate(context, k.started!),
                ),
                StatTile(
                  label: l10n.activityKhatmaPace,
                  value: pace == null
                      ? '–'
                      : l10n.activityPerDay(fmtDecimal(context, pace)),
                  caption: l10n.activityPages,
                ),
                StatTile(
                  label: l10n.activityKhatmaForecast,
                  value: forecast == null ? '–' : fmtDate(context, forecast),
                ),
                StatTile(
                  label: l10n.activityKhatmaSurahsDone,
                  value:
                      '${fmtCount(context, r.khatmaSurahsDone)} / ${fmtCount(context, 114)}',
                ),
                StatTile(
                  label: l10n.activityLastRead,
                  value: lastPage == null
                      ? '–'
                      : l10n.activityPageNumber(fmtCount(context, lastPage)),
                ),
                StatTile(
                  label: l10n.activityKhatmaCompleted,
                  value: fmtCount(context, k.completed.length),
                ),
              ],
            ),
          ],
        ),
      ),
      if (byJuz.isNotEmpty)
        ReportCard(
          title: l10n.activityKhatmaByJuz,
          child: _JuzGrid(byJuz),
        ),
      ReportCard(
        title: l10n.activityKhatmaCompleted,
        child: k.completed.isEmpty
            ? EmptyNote(text: l10n.activityKhatmaNone)
            : Column(
                children: [
                  for (final (i, done) in k.completed.reversed.indexed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: colors.tint,
                        foregroundColor: theme.colorScheme.primary,
                        child: Text(
                          fmtCount(context, k.completed.length - i),
                        ),
                      ),
                      title: Text(fmtDate(context, done.finished)),
                      subtitle: Text(
                        '${fmtDate(context, done.started)} – ${fmtDate(context, done.finished)}',
                      ),
                      trailing: Text(
                        l10n.activityDays(done.days),
                        style: theme.textTheme.labelLarge,
                      ),
                    ),
                ],
              ),
      ),
      if (read > 0)
        OutlinedButton.icon(
          onPressed: () => _confirmRestart(context),
          icon: const Icon(FlutterRemix.restart_line),
          label: Text(l10n.activityKhatmaRestart),
        ),
    ]);
  }

  int? _lastReadPage(BuildContext context) {
    try {
      return context.watch<ReadingProgressProvider>().lastReadPage;
    } on ProviderNotFoundException {
      return null;
    }
  }
}

/// The thirty juz' of the Mushaf, each filled by how much of it this Khatma
/// has read.
class _JuzGrid extends StatelessWidget {
  final Map<int, double> byJuz;
  const _JuzGrid(this.byJuz);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final numbers = byJuz.keys.toList()..sort();
    return GridView.count(
      crossAxisCount: 6,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: AppSpacing.xs + 2,
      crossAxisSpacing: AppSpacing.xs + 2,
      children: [
        for (final j in numbers)
          Semantics(
            label: '${context.l10n.activityJuz} $j: '
                '${fmtPercent(context, byJuz[j]!)}',
            excludeSemantics: true,
            child: ClipRRect(
              borderRadius: AppRadius.small,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: theme.colorScheme.outlineVariant.withValues(
                      alpha: 0.45,
                    ),
                  ),
                  // Fills bottom-up, like a glass.
                  FractionallySizedBox(
                    alignment: Alignment.bottomCenter,
                    heightFactor: byJuz[j]!.clamp(0, 1).toDouble(),
                    widthFactor: 1,
                    child: ColoredBox(
                      color: byJuz[j]! >= 1
                          ? colors.success
                          : colors.actionFill.withValues(alpha: 0.85),
                    ),
                  ),
                  Center(
                    child: Text(
                      fmtCount(context, j),
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: byJuz[j]! >= 0.55
                            ? colors.onActionFill
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ── Morning & evening ─────────────────────────────────────────────────

class _RoutinesTab extends StatelessWidget {
  final _ReportView v;
  const _RoutinesTab(this.v);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final r = v.report;
    final morning = r.count(v.elapsed, r.morningDoneOn);
    final evening = r.count(v.elapsed, r.eveningDoneOn);
    bool both(DateTime d) => r.morningDoneOn(d) && r.eveningDoneOn(d);
    final bothDays = r.count(v.elapsed, both);
    final possible = v.elapsed.length * 2;
    int routinesOn(DateTime d) =>
        (r.morningDoneOn(d) ? 1 : 0) + (r.eveningDoneOn(d) ? 1 : 0);

    return _TabList([
      v.periodBar(),
      ReportCard(
        title: l10n.activityTodayProgress,
        child: Column(
          children: [
            for (final (label, cat) in [
              (l10n.activityMorning, r.morning),
              (l10n.activityEvening, r.evening),
            ])
              if (cat != null)
                ProgressRow(
                  label: label,
                  value: r.categoryDoneOn(cat, v.today)
                      ? l10n.activityDone
                      : fmtPercent(context, r.categoryProgressOn(cat, v.today)),
                  fraction: r.categoryProgressOn(cat, v.today),
                  done: r.categoryDoneOn(cat, v.today),
                ),
          ],
        ),
      ),
      StreakBanner(current: r.currentStreak(both), best: r.bestStreak(both)),
      ReportCard(
        child: StatGrid(
          tiles: [
            StatTile(
              label: l10n.activityMorning,
              value: fmtCount(context, morning),
              caption: v.daysLabel(context, morning),
            ),
            StatTile(
              label: l10n.activityEvening,
              value: fmtCount(context, evening),
              caption: v.daysLabel(context, evening),
            ),
            StatTile(
              label: l10n.activityBothDone,
              value: fmtCount(context, bothDays),
              caption: v.daysLabel(context, bothDays),
            ),
            StatTile(
              label: l10n.activityCompletionRate,
              value: fmtPercent(
                context,
                possible == 0 ? 0 : (morning + evening) / possible,
              ),
            ),
          ],
        ),
      ),
      ReportCard(
        child: ActivityBarChart(
          days: v.chartDays,
          value: routinesOn,
          today: v.today,
          unit: l10n.activityDuasCompleted,
        ),
      ),
      _calendar(context, v, routinesOn, levels: 2),
    ]);
  }
}

// ── Hadith ─────────────────────────────────────────────────────────────

class _HadithTab extends StatelessWidget {
  final _ReportView v;
  const _HadithTab(this.v);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final r = v.report;
    final arabic = l10n.localeName == 'ar';
    final books = {
      for (final b in context.read<HadithProvider>().books) b.id: b,
    };
    final byBook = r.hadithByBook(v.span).entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topMax = byBook.isEmpty ? 1 : byBook.first.value;
    final active = r.count(v.elapsed, r.hadithActiveOn);
    return _TabList([
      v.periodBar(),
      ReportCard(
        child: StatGrid(
          tiles: [
            StatTile(
              label: l10n.activityHadithRead,
              value: fmtCount(context, r.sum(v.span, r.hadithOn)),
            ),
            StatTile(
              label: l10n.activityBooks,
              value: fmtCount(context, byBook.length),
            ),
            StatTile(
              label: l10n.activityActiveDays,
              value: fmtCount(context, active),
              caption: fmtPercent(context, v.share(active)),
            ),
            StatTile(
              label: l10n.activityCurrentStreak,
              value: fmtCount(context, r.currentStreak(r.hadithActiveOn)),
              caption: l10n.activityDays(r.currentStreak(r.hadithActiveOn)),
            ),
          ],
        ),
      ),
      ReportCard(
        child: ActivityBarChart(
          days: v.chartDays,
          value: r.hadithOn,
          today: v.today,
          unit: l10n.activityHadithRead,
        ),
      ),
      ReportCard(
        title: l10n.activityByBook,
        trailing: Text(
          '${l10n.activityAllTime}: ${fmtCount(context, r.lifetimeHadith)}',
          style: Theme.of(context).textTheme.labelMedium,
        ),
        child: byBook.isEmpty
            ? EmptyNote(text: l10n.activityEmptyPeriod)
            : Column(
                children: [
                  for (final e in byBook)
                    ProgressRow(
                      label: books[e.key] == null
                          ? fmtCount(context, e.key)
                          : (arabic
                                ? books[e.key]!.nameAr
                                : books[e.key]!.nameEn),
                      value: fmtCount(context, e.value),
                      fraction: e.value / topMax,
                    ),
                ],
              ),
      ),
      _calendar(context, v, (d) => _bucket(r.hadithOn(d), const [3, 6, 11])),
    ]);
  }
}

// ── Adkar ──────────────────────────────────────────────────────────────

class _AdkarTab extends StatelessWidget {
  final _ReportView v;
  const _AdkarTab(this.v);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final r = v.report;
    final provider = context.read<AdkarProvider>();
    final categories = <int, AdkarCategory>{
      for (final c in provider.categories) c.id: c,
      if (r.morning != null) r.morning!.id: r.morning!,
      if (r.evening != null) r.evening!.id: r.evening!,
    };
    String nameOf(int id) => switch (id) {
      _ when id == r.morning?.id => l10n.activityMorning,
      _ when id == r.evening?.id => l10n.activityEvening,
      _ => categories[id]?.name ?? fmtCount(context, id),
    };
    final byCategory = r.adkarByCategory(v.span).entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top = byCategory.take(6).toList();
    final topMax = top.isEmpty ? 1 : top.first.value;
    final today = r.dayOf(v.today);
    final todayIds = today?.adkarTaps.keys.toList() ?? const <int>[];
    final active = r.count(v.elapsed, r.adkarActiveOn);

    return _TabList([
      v.periodBar(),
      ReportCard(
        child: StatGrid(
          tiles: [
            StatTile(
              label: l10n.activityRepetitions,
              value: fmtCount(context, r.sum(v.span, r.adkarTapsOn)),
            ),
            StatTile(
              label: l10n.activityDuasCompleted,
              value: fmtCount(context, r.sum(v.span, r.adkarCompletionsOn)),
            ),
            StatTile(
              label: l10n.activityDuasPractised,
              value: fmtCount(context, byCategory.length),
            ),
            StatTile(
              label: l10n.activityActiveDays,
              value: fmtCount(context, active),
              caption: fmtPercent(context, v.share(active)),
            ),
          ],
        ),
      ),
      ReportCard(
        child: ActivityBarChart(
          days: v.chartDays,
          value: r.adkarTapsOn,
          today: v.today,
          unit: l10n.activityRepetitions,
        ),
      ),
      ReportCard(
        title: l10n.activityTodayProgress,
        child: todayIds.isEmpty
            ? EmptyNote(text: l10n.activityEmptyPeriod)
            : Column(
                children: [
                  for (final id in todayIds)
                    if (categories[id] != null)
                      ProgressRow(
                        label: nameOf(id),
                        value: fmtPercent(
                          context,
                          r.categoryProgressOn(categories[id]!, v.today),
                        ),
                        fraction: r.categoryProgressOn(
                          categories[id]!,
                          v.today,
                        ),
                        done: r.categoryDoneOn(categories[id]!, v.today),
                      ),
                ],
              ),
      ),
      ReportCard(
        title: l10n.activityMostRecited,
        child: top.isEmpty
            ? EmptyNote(text: l10n.activityEmptyPeriod)
            : Column(
                children: [
                  for (final e in top)
                    ProgressRow(
                      label: nameOf(e.key),
                      value: fmtCount(context, e.value),
                      fraction: e.value / topMax,
                    ),
                ],
              ),
      ),
      _calendar(
        context,
        v,
        (d) => _bucket(r.adkarTapsOn(d), const [30, 100, 250]),
      ),
    ]);
  }
}

// ── Tasbih ─────────────────────────────────────────────────────────────

class _TasbihTab extends StatelessWidget {
  final _ReportView v;
  const _TasbihTab(this.v);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final r = v.report;
    final tasbih = context.watch<TasbihProvider>();
    final names = {for (final d in tasbih.allDhikrs) d.id: d.nameIn(context)};
    final byDhikr = r.tasbihByDhikr(v.span).entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topMax = byDhikr.isEmpty ? 1 : byDhikr.first.value;
    final active = r.count(v.elapsed, r.tasbihActiveOn);
    final target = tasbih.target;

    return _TabList([
      v.periodBar(),
      ReportCard(
        title: l10n.activityCurrentTarget,
        child: ProgressRow(
          label: tasbih.activeDhikr.nameIn(context),
          value:
              '${fmtCount(context, tasbih.count)} / ${fmtCount(context, target)}',
          fraction: target <= 0 ? 0 : tasbih.count / target,
          done: tasbih.loops > 0,
        ),
      ),
      ReportCard(
        child: StatGrid(
          tiles: [
            StatTile(
              label: l10n.activityDhikrCounted,
              value: fmtCount(context, r.sum(v.span, r.tasbihTapsOn)),
            ),
            StatTile(
              label: l10n.activityTargetsReached,
              value: fmtCount(context, r.sum(v.span, r.tasbihCompletionsOn)),
            ),
            StatTile(
              label: l10n.activityActiveDays,
              value: fmtCount(context, active),
              caption: fmtPercent(context, v.share(active)),
            ),
            StatTile(
              label: l10n.activityCurrentStreak,
              value: fmtCount(context, r.currentStreak(r.tasbihActiveOn)),
              caption: l10n.activityDays(r.currentStreak(r.tasbihActiveOn)),
            ),
          ],
        ),
      ),
      ReportCard(
        child: ActivityBarChart(
          days: v.chartDays,
          value: r.tasbihTapsOn,
          today: v.today,
          unit: l10n.activityDhikrCounted,
        ),
      ),
      ReportCard(
        title: l10n.activityByDhikr,
        trailing: Text(
          '${l10n.activityAllTime}: ${fmtCount(context, tasbih.lifetimeTotal)}',
          style: Theme.of(context).textTheme.labelMedium,
        ),
        child: byDhikr.isEmpty
            ? EmptyNote(text: l10n.activityEmptyPeriod)
            : Column(
                children: [
                  for (final e in byDhikr)
                    ProgressRow(
                      label: names[e.key] ?? e.key,
                      value: fmtCount(context, e.value),
                      fraction: e.value / topMax,
                    ),
                ],
              ),
      ),
      _calendar(
        context,
        v,
        (d) => _bucket(r.tasbihTapsOn(d), const [33, 100, 300]),
      ),
    ]);
  }
}
