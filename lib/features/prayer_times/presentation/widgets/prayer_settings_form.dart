import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/prayer_alerts.dart';
import '../../domain/prayer_times_calculator.dart';
import '../prayer_times_labels.dart';
import 'adhan_preview.dart';
import 'prayer_form_controls.dart';

/// What the form hands back on save.
typedef PrayerSettingsResult = ({
  CalculationMethod method,
  AsrMadhab madhab,
  bool notify,
  bool autoLocation,
  AdhanVoice voice,
  Map<Prayer, PrayerAlertSetting> alerts,
});

/// Prayer settings as one page of three cards — how times are calculated,
/// the Aadhan, and location. Every choice is a labelled Select that opens
/// the same sheet; every on/off is a labelled Switch. Save is pinned under
/// the list.
///
/// Shown inline on first launch (with a short intro) and behind the app
/// bar's gear afterwards — the same form both times.
class PrayerSettingsForm extends StatefulWidget {
  final CalculationMethod initialMethod;
  final AsrMadhab initialMadhab;
  final bool initialNotify;
  final bool initialAutoLocation;
  final AdhanVoice initialVoice;
  final Map<Prayer, PrayerAlertSetting> initialAlerts;
  final CalculationMethod suggested;
  final String confirmLabel;
  final bool showIntro;
  final ValueChanged<PrayerSettingsResult> onConfirm;

  /// Opens the exact-time permission; null once it is allowed (or in the
  /// first setup, which asks by itself afterwards) and the row goes.
  final VoidCallback? onAllowExact;

  const PrayerSettingsForm({
    super.key,
    required this.initialMethod,
    required this.initialMadhab,
    required this.initialNotify,
    required this.initialAutoLocation,
    required this.initialVoice,
    required this.initialAlerts,
    required this.suggested,
    required this.confirmLabel,
    required this.onConfirm,
    this.showIntro = false,
    this.onAllowExact,
  });

  @override
  State<PrayerSettingsForm> createState() => _PrayerSettingsFormState();
}

class _PrayerSettingsFormState extends State<PrayerSettingsForm> {
  late CalculationMethod _method = widget.initialMethod;
  late AsrMadhab _madhab = widget.initialMadhab;
  late bool _notify = widget.initialNotify;
  late bool _autoLocation = widget.initialAutoLocation;
  late AdhanVoice _voice = widget.initialVoice;
  late final Map<Prayer, PrayerAlertSetting> _alerts = {
    for (final p in Prayer.values)
      if (p.isPrayer) p: widget.initialAlerts[p] ?? const PrayerAlertSetting(),
  };

  /// The voice whose sample is sounding, for the play buttons in the
  /// voice sheet.
  final _playing = ValueNotifier<AdhanVoice?>(null);
  late final _preview = AdhanPreview(onFinished: () => _playing.value = null);

  @override
  void dispose() {
    _preview.dispose();
    _playing.dispose();
    super.dispose();
  }

  /// Some prayer other than Fajr (whose voice is fixed) plays the Aadhan —
  /// only then is there a voice to choose.
  bool get _showVoice =>
      _notify &&
      _alerts.entries.any((e) => e.key != Prayer.fajr && e.value.playsAdhan);

  Future<void> _pickMethod() async {
    final l10n = context.l10n;
    PrayerSelectOption<CalculationMethod> option(CalculationMethod m) => (
      value: m,
      title: l10n.prayerMethodName(m),
      description: _region(l10n, m),
    );
    final picked = await showPrayerSelect<CalculationMethod>(
      context: context,
      title: l10n.prayerTimesMethod,
      selected: _method,
      groups: [
        (label: l10n.prayerSetupSuggested, options: [option(widget.suggested)]),
        (
          label: l10n.prayerMethodAll,
          options: [
            for (final m in CalculationMethod.values)
              if (m != widget.suggested) option(m),
          ],
        ),
      ],
    );
    if (picked != null && mounted) setState(() => _method = picked);
  }

  Future<void> _pickMadhab() async {
    final l10n = context.l10n;
    final picked = await showPrayerSelect<AsrMadhab>(
      context: context,
      title: l10n.prayerSettingsMadhab,
      selected: _madhab,
      groups: [
        (
          label: null,
          options: [
            for (final m in AsrMadhab.values)
              (
                value: m,
                title: l10n.asrMadhabName(m),
                description: m == AsrMadhab.hanafi
                    ? l10n.prayerAsrHanafiHint
                    : null,
              ),
          ],
        ),
      ],
    );
    if (picked != null && mounted) setState(() => _madhab = picked);
  }

  static IconData _choiceIcon(PrayerAlertChoice c) => switch (c) {
    PrayerAlertChoice.adhan => FlutterRemix.volume_up_line,
    PrayerAlertChoice.shortSound => FlutterRemix.notification_3_line,
    PrayerAlertChoice.vibrate => FlutterRemix.volume_vibrate_line,
    PrayerAlertChoice.silent => FlutterRemix.volume_mute_line,
    PrayerAlertChoice.off => FlutterRemix.notification_off_line,
  };

  Future<void> _pickVoice() async {
    final l10n = context.l10n;
    final picked = await showPrayerSelect<AdhanVoice>(
      context: context,
      title: l10n.prayerVoiceTitle,
      selected: _voice,
      groups: [
        (
          label: null,
          options: [
            for (final v in AdhanVoice.regular)
              (
                value: v,
                title: l10n.adhanVoiceLabel(v),
                description: v.credit.isEmpty ? null : v.credit,
              ),
          ],
        ),
      ],
      trailing: (v) => _PreviewButton(
        voice: v,
        playing: _playing,
        progress: () => _preview.progress,
        playLabel: l10n.prayerVoicePreview,
        stopLabel: l10n.prayerVoiceStop,
        onPressed: () => _togglePreview(v),
      ),
    );
    // Closing the sheet, by a choice or not, silences the sample.
    await _stopPreview();
    if (picked != null && mounted) setState(() => _voice = picked);
  }

  Future<void> _togglePreview(AdhanVoice voice) async {
    final ok = await _preview.toggle(voice);
    _playing.value = _preview.playing;
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(context.l10n.prayerVoiceMissing)),
        );
    }
  }

  Future<void> _stopPreview() async {
    await _preview.stop();
    _playing.value = null;
  }

  /// The region line, dropped where it would only repeat the name (Kuwait,
  /// Qatar).
  static String? _region(AppLocalizations l10n, CalculationMethod m) {
    final region = l10n.prayerMethodRegion(m);
    return region == l10n.prayerMethodName(m) ? null : region;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final anyAdhan = _notify && _alerts.values.any((a) => a.playsAdhan);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            children: [
              if (widget.showIntro) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.prayerSetupTitle,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        l10n.prayerSetupBody,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],

              PrayerFormSection(
                title: l10n.prayerSectionCalculation,
                first: !widget.showIntro,
                children: [
                  PrayerNavRow(
                    label: l10n.prayerTimesMethod,
                    value: l10n.prayerMethodName(_method),
                    onTap: _pickMethod,
                  ),
                  PrayerNavRow(
                    label: l10n.prayerSettingsMadhab,
                    value: _madhab == AsrMadhab.standard
                        ? l10n.prayerAsrStandardShort
                        : l10n.asrMadhabName(_madhab),
                    onTap: _pickMadhab,
                  ),
                ],
              ),

              PrayerFormSection(
                title: l10n.prayerSectionAadhan,
                children: [
                  // The voice first: it is the Aadhan every prayer below
                  // plays.
                  if (_showVoice)
                    PrayerNavRow(
                      label: l10n.prayerVoiceTitle,
                      value: l10n.adhanVoiceLabel(_voice),
                      onTap: _pickVoice,
                    ),
                  PrayerSwitchField(
                    label: l10n.prayerNotifyTitle,
                    description: l10n.prayerNotifyBody,
                    value: _notify,
                    onChanged: (v) => setState(() => _notify = v),
                  ),
                  if (widget.onAllowExact case final allow? when _notify)
                    PrayerNavRow(
                      label: l10n.prayerExactTitle,
                      value: l10n.onboardingAllow,
                      onTap: allow,
                    ),
                  // What each prayer does only matters with notifications
                  // on — so the rows appear rather than sit greyed out.
                  if (_notify)
                    for (final MapEntry(key: p, value: a) in _alerts.entries)
                      PrayerSegmented<PrayerAlertChoice>(
                        key: ValueKey('prayer-alert-${p.name}'),
                        label: l10n.prayerName(p),
                        value: a.choice,
                        segments: [
                          for (final c in PrayerAlertChoice.values)
                            (
                              value: c,
                              icon: _choiceIcon(c),
                              label: l10n.prayerAlertChoiceName(c),
                            ),
                        ],
                        onChanged: (c) =>
                            setState(() => _alerts[p] = a.withChoice(c)),
                      ),
                  if (anyAdhan)
                    PrayerFormNote(
                      icon: FlutterRemix.stop_circle_line,
                      text: l10n.prayerStopAdhanHint,
                    ),
                ],
              ),

              PrayerFormSection(
                title: l10n.prayerSectionLocation,
                children: [
                  PrayerSwitchField(
                    label: l10n.prayerAutoLocationTitle,
                    description: l10n.prayerAutoLocationBody,
                    value: _autoLocation,
                    onChanged: (v) => setState(() => _autoLocation = v),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Text(
                  l10n.prayerTimesNote,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: () {
                _stopPreview();
                widget.onConfirm((
                  method: _method,
                  madhab: _madhab,
                  notify: _notify,
                  autoLocation: _autoLocation,
                  voice: _voice,
                  alerts: Map.unmodifiable(_alerts),
                ));
              },
              child: Text(widget.confirmLabel),
            ),
          ),
        ),
      ],
    );
  }
}

/// A voice's play/stop button in the voice sheet, ringed by how far its
/// sample has played. Listening never chooses — the row does that.
class _PreviewButton extends StatelessWidget {
  final AdhanVoice voice;
  final ValueNotifier<AdhanVoice?> playing;
  final Stream<double> Function() progress;
  final String playLabel;
  final String stopLabel;
  final VoidCallback onPressed;

  const _PreviewButton({
    required this.voice,
    required this.playing,
    required this.progress,
    required this.playLabel,
    required this.stopLabel,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return ValueListenableBuilder<AdhanVoice?>(
      valueListenable: playing,
      builder: (context, now, _) {
        final on = now == voice;
        return SizedBox.square(
          dimension: AppSizes.minTapTarget,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (on)
                StreamBuilder<double>(
                  stream: progress(),
                  builder: (context, snap) => SizedBox.square(
                    dimension: 36,
                    child: CircularProgressIndicator(
                      value: snap.data ?? 0,
                      strokeWidth: AppSizes.inlineSpinnerStroke,
                      color: colors.accent,
                      backgroundColor: scheme.outlineVariant,
                    ),
                  ),
                ),
              IconButton(
                tooltip: on ? stopLabel : playLabel,
                onPressed: onPressed,
                icon: Icon(
                  on ? FlutterRemix.stop_fill : FlutterRemix.play_fill,
                  size: AppIconSize.listInline,
                  color: colors.accent,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
