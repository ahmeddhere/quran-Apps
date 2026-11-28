import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/features/prayer_times/data/prayer_notification_service.dart';
import 'package:quran_app/features/prayer_times/domain/prayer_alerts.dart';
import 'package:quran_app/features/prayer_times/domain/prayer_times_calculator.dart';
import 'package:quran_app/features/prayer_times/presentation/prayer_times_screen.dart';
import 'package:quran_app/features/qibla/domain/qibla_location_result.dart';
import 'package:quran_app/features/qibla/domain/qibla_location_source.dart';
import 'package:quran_app/l10n/l10n.dart';
import 'package:quran_app/l10n/somali_fallback_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLocation implements QiblaLocationSource {
  final QiblaLocationResult result;
  int calls = 0;

  _FakeLocation(this.result);

  @override
  Future<QiblaLocationResult> currentLocation() async {
    calls++;
    return result;
  }

  @override
  Future<void> openAppSettings() async {}

  @override
  Future<void> openLocationSettings() async {}
}

class _FakeNotifier implements PrayerNotifier {
  bool? lastEnabled;
  List<(Prayer, DateTime)> lastUpcoming = const [];
  Map<Prayer, PrayerAlertSetting> lastAlerts = const {};
  AdhanVoice? lastVoice;
  AdhanVoice? lastFajrVoice;

  @override
  Future<void> sync({
    required bool enabled,
    required List<(Prayer, DateTime)> upcoming,
    required PrayerNotificationText text,
    required Map<Prayer, PrayerAlertSetting> alerts,
    required AdhanVoice voice,
    required AdhanVoice fajrVoice,
  }) async {
    lastEnabled = enabled;
    lastFajrVoice = fajrVoice;
    lastUpcoming = upcoming;
    lastAlerts = alerts;
    lastVoice = voice;
  }
}

const _mogadishu = QiblaLocationSuccess(latitude: 2.0469, longitude: 45.3182);

/// A method already chosen, so the screen skips first-time setup.
const _chosen = {'prayer_times.method': 'muslimWorldLeague'};

Future<AppLocalizations> _pump(
  WidgetTester tester,
  QiblaLocationSource source, {
  Locale locale = const Locale('en'),
  PrayerNotifier? notifier,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        ...AppLocalizations.localizationsDelegates,
        ...somaliFallbackDelegates,
      ],
      home: PrayerTimesScreen(
        locationSource: source,
        notifier: notifier ?? _FakeNotifier(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return AppLocalizations.delegate.load(locale);
}

void _smallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(_chosen));

  for (final locale in const [Locale('en'), Locale('so'), Locale('ar')]) {
    testWidgets('shows the table and next prayer in ${locale.languageCode}', (
      tester,
    ) async {
      _smallPhone(tester);
      final l10n = await _pump(
        tester,
        _FakeLocation(_mogadishu),
        locale: locale,
      );
      expect(find.text(l10n.prayerTimesNext), findsOneWidget);
      expect(find.text(l10n.prayerSunrise), findsOneWidget);
      expect(find.text('Mogadishu'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('settings form fits in ${locale.languageCode}', (tester) async {
      SharedPreferences.setMockInitialValues({});
      _smallPhone(tester);
      final l10n = await _pump(
        tester,
        _FakeLocation(_mogadishu),
        locale: locale,
      );
      expect(find.text(l10n.prayerSetupTitle), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('first launch saves method, madhab and notifications', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final notifier = _FakeNotifier();
    final l10n = await _pump(
      tester,
      _FakeLocation(_mogadishu),
      notifier: notifier,
    );

    expect(find.text(l10n.prayerSetupTitle), findsOneWidget);
    expect(find.text(l10n.prayerTimesNext), findsNothing);

    // Somalia's usual timetable, preselected; its page badges it.
    await _tapVisible(tester, find.text(l10n.prayerMethodEgyptian));
    expect(find.text(l10n.prayerSetupSuggested), findsOneWidget);
    await tester.tap(find.text(l10n.prayerMethodEgyptian).last);
    await tester.pumpAndSettle();

    // The madhab opens a sheet; a choice closes it.
    await _tapVisible(tester, find.text(l10n.prayerAsrStandardShort));
    await tester.tap(find.text(l10n.prayerAsrHanafi));
    await tester.pumpAndSettle();
    expect(find.text(l10n.prayerAsrHanafi), findsOneWidget);

    await _tapVisible(tester, find.text(l10n.prayerNotifyTitle));
    // Notifications on shows each prayer, then the voice field.
    expect(find.text(l10n.prayerSegAdhan), findsWidgets);
    await tester.scrollUntilVisible(
      find.text(l10n.prayerVoiceTitle),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(l10n.prayerVoiceTitle), findsOneWidget);
    // Fajr is fixed: no row to choose its voice.
    expect(find.text(l10n.prayerFajrVoiceTitle), findsNothing);
    await _tapVisible(tester, find.text(l10n.prayerSetupConfirm));

    expect(find.text(l10n.prayerTimesNext), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('prayer_times.method'), 'egyptian');
    expect(prefs.getString('prayer_times.madhab'), 'hanafi');
    expect(prefs.getBool('prayer_times.notify'), isTrue);
    expect(notifier.lastEnabled, isTrue);
    expect(notifier.lastUpcoming, isNotEmpty);
    expect(notifier.lastVoice, AdhanVoice.makkah);
    expect(notifier.lastFajrVoice, AdhanVoice.chebaeFajr);
    expect(notifier.lastAlerts, hasLength(5));
    expect(notifier.lastAlerts.values.every((a) => a.playsAdhan), isTrue);
    expect(prefs.getString('prayer_times.voice'), 'makkah');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('each prayer keeps its own alert settings', (tester) async {
    final notifier = _FakeNotifier();
    final l10n = await _pump(
      tester,
      _FakeLocation(_mogadishu),
      notifier: notifier,
    );
    await tester.tap(find.byTooltip(l10n.prayerSettingsTitle));
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text(l10n.prayerNotifyTitle));

    // Each prayer has its own row of sound buttons; one tap chooses.
    Future<void> choose(Prayer prayer, String button) async {
      final b = find.descendant(
        of: find.byKey(ValueKey('prayer-alert-${prayer.name}')),
        matching: find.text(button),
      );
      await _tapVisible(tester, b);
    }

    await choose(Prayer.dhuhr, l10n.prayerSegVibrate);
    await choose(Prayer.asr, l10n.prayerSegSound);
    await choose(Prayer.isha, l10n.prayerAlertOff);
    await _tapVisible(tester, find.text(l10n.prayerSettingsSave));

    final a = notifier.lastAlerts;
    expect(a[Prayer.fajr]!.playsAdhan, isTrue);
    expect(a[Prayer.maghrib]!.playsAdhan, isTrue);
    expect(a[Prayer.asr], const PrayerAlertSetting(fullAdhan: false));
    expect(a[Prayer.dhuhr]!.playsAdhan, isFalse);
    expect(a[Prayer.dhuhr]!.mode, PrayerAlertMode.vibrate);
    expect(a[Prayer.isha]!.enabled, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('prayer_times.alert.dhuhr'), '1,0,vibrate');
    expect(prefs.getString('prayer_times.alert.isha'), '0,1,soundVibrate');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the old all-prayers vibrate choice carries over', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      ..._chosen,
      'prayer_times.notify': true,
      'prayer_times.alert': 'vibrate',
      'prayer_times.alert.fajr': '1,1,sound',
    });
    final notifier = _FakeNotifier();
    await _pump(tester, _FakeLocation(_mogadishu), notifier: notifier);
    final a = notifier.lastAlerts;
    expect(
      a[Prayer.fajr],
      const PrayerAlertSetting(mode: PrayerAlertMode.sound),
    );
    expect(a[Prayer.maghrib]!.mode, PrayerAlertMode.vibrate);
    expect(a[Prayer.maghrib]!.playsAdhan, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  test('channels: one per sound and vibration choice', () {
    String id(PrayerAlertSetting s) => LocalPrayerNotifier.channelId(
      s.mode,
      s.playsAdhan ? AdhanVoice.makkah : null,
    );
    expect(id(const PrayerAlertSetting()), 'prayer_adhan_makkah');
    expect(
      id(const PrayerAlertSetting(mode: PrayerAlertMode.sound)),
      'prayer_adhan_makkah_novib',
    );
    expect(id(const PrayerAlertSetting(fullAdhan: false)), 'prayer_sound');
    expect(
      id(const PrayerAlertSetting(mode: PrayerAlertMode.vibrate)),
      'prayer_vibrate',
    );
    expect(
      id(const PrayerAlertSetting(mode: PrayerAlertMode.silent)),
      'prayer_silent',
    );
    expect(PrayerAlertSetting.decode('junk'), isNull);
    const s = PrayerAlertSetting(enabled: false, mode: PrayerAlertMode.sound);
    expect(PrayerAlertSetting.decode(s.encode()), s);
  });

  test('Iqamah is +20 after each Aadhan, Maghrib +10', () {
    final adhan = DateTime(2026, 11, 24, 17, 46);
    expect(
      IqamahConfig.iqamahFor(Prayer.maghrib, adhan),
      DateTime(2026, 11, 24, 17, 56),
    );
    expect(IqamahConfig.iqamahFor(Prayer.sunrise, adhan), isNull);
    for (final p in Prayer.values.where((p) => p.isPrayer)) {
      expect(IqamahConfig.minutesAfterAdhan[p], p == Prayer.maghrib ? 10 : 20);
    }
  });

  testWidgets('the range filter switches today to a week table', (
    tester,
  ) async {
    final l10n = await _pump(tester, _FakeLocation(_mogadishu));
    expect(find.text(l10n.prayerScheduleDay), findsNothing);

    await _tapVisible(tester, find.text(l10n.prayerTimesToday).last);
    await tester.tap(find.text(l10n.prayerTimesWeek).last);
    await tester.pumpAndSettle();

    expect(find.text(l10n.prayerScheduleDay), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('permission denied shows the allow button', (tester) async {
    final l10n = await _pump(
      tester,
      _FakeLocation(
        const QiblaLocationFailure(QiblaLocationFailureReason.permissionDenied),
      ),
    );
    expect(find.text(l10n.qiblaAllowLocation), findsOneWidget);
  });

  testWidgets('a saved location shows the table even when GPS fails', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      ..._chosen,
      'prayer_times.latitude': 2.0469,
      'prayer_times.longitude': 45.3182,
    });
    final l10n = await _pump(
      tester,
      _FakeLocation(
        const QiblaLocationFailure(QiblaLocationFailureReason.serviceDisabled),
      ),
    );
    expect(find.text(l10n.prayerTimesNext), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('auto-detect off keeps the saved location and skips GPS', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      ..._chosen,
      'prayer_times.latitude': 2.0469,
      'prayer_times.longitude': 45.3182,
      'prayer_times.auto_location': false,
    });
    final location = _FakeLocation(_mogadishu);
    final l10n = await _pump(tester, location);
    expect(find.text(l10n.prayerTimesNext), findsOneWidget);
    expect(location.calls, 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the settings gear opens the form and saves the new method', (
    tester,
  ) async {
    final l10n = await _pump(tester, _FakeLocation(_mogadishu));
    await tester.tap(find.byTooltip(l10n.prayerSettingsTitle));
    await tester.pumpAndSettle();

    expect(find.text(l10n.prayerSectionCalculation), findsOneWidget);
    await _tapVisible(tester, find.text(l10n.prayerMethodMwl));
    await tester.scrollUntilVisible(
      find.text(l10n.prayerMethodKarachi),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text(l10n.prayerMethodKarachi));
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text(l10n.prayerSettingsSave));

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('prayer_times.method'), 'karachi');
    expect(find.text(l10n.prayerTimesNext), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
