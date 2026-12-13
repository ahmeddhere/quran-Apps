import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/app/prayer_schedule_refresher.dart';
import 'package:quran_app/features/settings/data/settings_repository_impl.dart';
import 'package:quran_app/features/settings/presentation/locale_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('refreshes at start, then on return at most every 6 hours', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final locale = LocaleProvider(
      SettingsRepositoryImpl(await SharedPreferences.getInstance()),
      initialLanguage: null,
    );
    var now = DateTime(2026, 12, 3, 8);
    var calls = 0;
    var result = false;

    Future<void> comeBack() async {
      for (final s in const [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pump();
    }

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final refresher = PrayerScheduleRefresher(
      locale,
      clock: () => now,
      refresh: () async {
        calls++;
        return result;
      },
    );
    await tester.pump();
    expect(calls, 1);

    // Put off (an Aadhan had just begun): tried again on the next return.
    result = true;
    await comeBack();
    expect(calls, 2);

    await comeBack();
    expect(calls, 2);

    now = now.add(const Duration(hours: 7));
    await comeBack();
    expect(calls, 3);

    refresher.dispose();
    now = now.add(const Duration(hours: 7));
    await comeBack();
    expect(calls, 3);
  });
}
