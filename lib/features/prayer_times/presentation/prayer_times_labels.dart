import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../../quran/presentation/quran_labels.dart';
import '../data/prayer_notification_service.dart';
import '../domain/prayer_alerts.dart';
import '../domain/prayer_times_calculator.dart';

/// Prayer, method and Asr-rule names in the interface language. The domain
/// keeps only enum values; what goes on screen comes from here.
extension PrayerTimesNames on AppLocalizations {
  String prayerName(Prayer prayer) => switch (prayer) {
    Prayer.fajr => prayerFajr,
    Prayer.sunrise => prayerSunrise,
    Prayer.dhuhr => prayerDhuhr,
    Prayer.asr => prayerAsr,
    Prayer.maghrib => prayerMaghrib,
    Prayer.isha => prayerIsha,
  };

  String prayerMethodName(CalculationMethod method) => switch (method) {
    CalculationMethod.muslimWorldLeague => prayerMethodMwl,
    CalculationMethod.egyptian => prayerMethodEgyptian,
    CalculationMethod.ummAlQura => prayerMethodUmmAlQura,
    CalculationMethod.karachi => prayerMethodKarachi,
    CalculationMethod.northAmerica => prayerMethodIsna,
    CalculationMethod.gulf => prayerMethodGulf,
    CalculationMethod.kuwait => prayerMethodKuwait,
    CalculationMethod.qatar => prayerMethodQatar,
    CalculationMethod.singapore => prayerMethodSingapore,
    CalculationMethod.turkey => prayerMethodTurkey,
  };

  /// Where [method] is the usual timetable — the setup list's second line.
  String prayerMethodRegion(CalculationMethod method) => switch (method) {
    CalculationMethod.muslimWorldLeague => prayerRegionMwl,
    CalculationMethod.egyptian => prayerRegionEgyptian,
    CalculationMethod.ummAlQura => prayerRegionUmmAlQura,
    CalculationMethod.karachi => prayerRegionKarachi,
    CalculationMethod.northAmerica => prayerRegionIsna,
    CalculationMethod.gulf => prayerRegionGulf,
    CalculationMethod.kuwait => prayerRegionKuwait,
    CalculationMethod.qatar => prayerRegionQatar,
    CalculationMethod.singapore => prayerRegionSingapore,
    CalculationMethod.turkey => prayerRegionTurkey,
  };

  String asrMadhabName(AsrMadhab madhab) => switch (madhab) {
    AsrMadhab.standard => prayerAsrStandard,
    AsrMadhab.hanafi => prayerAsrHanafi,
  };

  /// What a voice is called on screen: its maqam, numbered when the maqam
  /// has more than one voice ("Madani 1", "Madani 2"). Fajr's own voice is
  /// simply "Fajr".
  String adhanVoiceLabel(AdhanVoice voice) {
    if (voice.fajrOnly) return prayerFajr;
    final siblings = [
      for (final v in AdhanVoice.regular)
        if (v.style == voice.style) v,
    ];
    final name = adhanStyleName(voice.style);
    if (siblings.length < 2) return name;
    return localizeDigits('$name ${siblings.indexOf(voice) + 1}', this);
  }

  String adhanStyleName(AdhanStyle style) => switch (style) {
    AdhanStyle.hijazi => prayerStyleHijazi,
    AdhanStyle.madani => prayerStyleMadani,
    AdhanStyle.gulf => prayerStyleGulf,
    AdhanStyle.levantine => prayerStyleLevantine,
  };

  String prayerAlertModeName(PrayerAlertMode mode) => switch (mode) {
    PrayerAlertMode.silent => prayerModeSilent,
    PrayerAlertMode.vibrate => prayerModeVibrate,
    PrayerAlertMode.sound => prayerModeSound,
    PrayerAlertMode.soundVibrate => prayerModeSoundVibrate,
  };

  /// A sound button's short name, under its icon.
  String prayerAlertChoiceName(PrayerAlertChoice c) => switch (c) {
    PrayerAlertChoice.adhan => prayerSegAdhan,
    PrayerAlertChoice.shortSound => prayerSegSound,
    PrayerAlertChoice.vibrate => prayerSegVibrate,
    PrayerAlertChoice.silent => prayerSegSilent,
    PrayerAlertChoice.off => prayerAlertOff,
  };
}

/// A prayer time in the device's 12/24-hour preference, in Arabic-Indic
/// digits when the interface is Arabic.
String formatPrayerTime(BuildContext context, DateTime time) {
  final text = MaterialLocalizations.of(context).formatTimeOfDay(
    TimeOfDay.fromDateTime(time),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  return localizeDigits(text, context.l10n);
}

/// A time with no AM/PM — "4:25" / "16:25" — for the week and month
/// tables, where five columns leave no room for the period. The day's order
/// makes it plain.
String formatPrayerTimeCompact(BuildContext context, DateTime time) {
  final use24 = MediaQuery.alwaysUse24HourFormatOf(context);
  final hour = use24 ? time.hour : (time.hour % 12 == 0 ? 12 : time.hour % 12);
  final minute = time.minute.toString().padLeft(2, '0');
  final text = use24
      ? '${hour.toString().padLeft(2, '0')}:$minute'
      : '$hour:$minute';
  return localizeDigits(text, context.l10n);
}

/// "2 h 5 min" / "12 min" — rounded up, so "0 min" never shows while a
/// prayer is still ahead. Numbers go in as strings: `intl` has no Somali
/// number format.
String formatRemaining(AppLocalizations l10n, Duration remaining) {
  final totalMinutes = (remaining.inSeconds / 60).ceil().clamp(0, 24 * 60);
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  final text = hours == 0
      ? l10n.prayerTimesMinutes('$minutes')
      : l10n.prayerTimesHoursMinutes('$hours', '$minutes');
  return localizeDigits(text, l10n);
}

/// The wording of every prayer notification, in the interface language.
PrayerNotificationText prayerNotificationText(AppLocalizations l10n) =>
    PrayerNotificationText(
      title: l10n.prayerName,
      body: (p) => l10n.prayerNotificationBody(l10n.prayerName(p)),
      channelName: l10n.prayerTimesTitle,
      channelDescription: l10n.prayerNotifyBody,
      // The two names used before per-prayer settings stay as they were.
      channelNameFor: (mode, voice) => switch ((mode, voice)) {
        (PrayerAlertMode.soundVibrate, final v?) => l10n.prayerChannelAdhan(
          l10n.adhanVoiceLabel(v),
        ),
        (_, final v?) =>
          '${l10n.prayerChannelAdhan(l10n.adhanVoiceLabel(v))}'
              ' · ${l10n.prayerAlertModeName(mode)}',
        (PrayerAlertMode.vibrate, null) => l10n.prayerChannelVibrate,
        (_, null) =>
          '${l10n.prayerTimesTitle} · ${l10n.prayerAlertModeName(mode)}',
      },
      stopAdhanLabel: l10n.prayerStopAdhan,
    );
