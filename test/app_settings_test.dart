// AppSettings wraps SharedPreferences for the audio download/playback
// preferences (streaming, download amount, last reciter). Every setter
// writes straight through, so these tests exercise that against real
// SharedPreferences instances backed by `setMockInitialValues` rather than a
// hand-rolled fake — the same approach the rest of the suite uses for
// preference-backed repositories (see startup_destination_test.dart).

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/settings/data/app_settings.dart';
import 'package:quran_app/features/settings/domain/download_amount.dart';
import 'package:quran_app/features/settings/domain/preference_keys.dart';
import 'package:quran_app/features/subac/domain/subac_setup.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('defaults on a device with nothing stored', () {
    late AppSettings settings;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      settings = AppSettings(await SharedPreferences.getInstance());
    });

    test('does not stream by default', () {
      expect(settings.shouldStream(), isFalse);
    });

    test('download amount defaults to page', () {
      expect(settings.getDownloadAmount(), DownloadAmount.page);
    });

    test('last reciter key defaults to empty', () {
      expect(settings.getLastReciterKey(), '');
    });

    test('Subac default range is just the current page', () {
      expect(settings.getSubacRangeMode(), SubacRangeMode.page);
    });

    test('Subac start position defaults to the current page', () {
      expect(settings.getSubacStartFrom(), SubacStartFrom.currentPage);
    });

    test('Subac first reader defaults to the reciter', () {
      expect(settings.getSubacReciterStarts(), isTrue);
    });

    test('Subac review after the user\'s turn defaults to skip', () {
      expect(settings.getSubacReviewMode(), SubacReviewMode.skip);
    });
  });

  group('Subac defaults', () {
    test('setSubacRangeMode persists the choice immediately', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettings(prefs);

      await settings.setSubacRangeMode(SubacRangeMode.juz);

      expect(prefs.getString(PreferenceKeys.subacRangeMode), 'juz');
      expect(settings.getSubacRangeMode(), SubacRangeMode.juz);
    });

    test('setSubacStartFrom persists the choice immediately', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettings(prefs);

      await settings.setSubacStartFrom(SubacStartFrom.selectedRange);

      expect(prefs.getString(PreferenceKeys.subacStartFrom), 'selectedRange');
      expect(settings.getSubacStartFrom(), SubacStartFrom.selectedRange);
    });

    test('setSubacReciterStarts persists immediately', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettings(prefs);

      await settings.setSubacReciterStarts(value: false);

      expect(prefs.getBool(PreferenceKeys.subacReciterStarts), isFalse);
      expect(settings.getSubacReciterStarts(), isFalse);
    });

    test('setSubacReviewMode persists immediately', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettings(prefs);

      await settings.setSubacReviewMode(SubacReviewMode.reviewFiveSeconds);

      expect(
        prefs.getString(PreferenceKeys.subacReviewMode),
        'reviewFiveSeconds',
      );
      expect(settings.getSubacReviewMode(), SubacReviewMode.reviewFiveSeconds);
    });

    test('the Subac defaults survive the app restarting', () async {
      SharedPreferences.setMockInitialValues({});
      final firstRun = await SharedPreferences.getInstance();
      await AppSettings(firstRun).setSubacRangeMode(SubacRangeMode.surah);
      await AppSettings(
        firstRun,
      ).setSubacStartFrom(SubacStartFrom.selectedRange);
      await AppSettings(firstRun).setSubacReciterStarts(value: false);
      await AppSettings(
        firstRun,
      ).setSubacReviewMode(SubacReviewMode.reviewFiveSeconds);

      final restarted = await SharedPreferences.getInstance();
      final settings = AppSettings(restarted);

      expect(settings.getSubacRangeMode(), SubacRangeMode.surah);
      expect(settings.getSubacStartFrom(), SubacStartFrom.selectedRange);
      expect(settings.getSubacReciterStarts(), isFalse);
      expect(settings.getSubacReviewMode(), SubacReviewMode.reviewFiveSeconds);
    });
  });

  group('saving', () {
    test('setShouldStream persists immediately', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettings(prefs);

      await settings.setShouldStream(value: true);

      expect(prefs.getBool(PreferenceKeys.streamingEnabled), isTrue);
      expect(settings.shouldStream(), isTrue);
    });

    test('setDownloadAmount persists immediately', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettings(prefs);

      await settings.setDownloadAmount(DownloadAmount.juz);

      expect(prefs.getString(PreferenceKeys.downloadAmount), 'juz');
      expect(settings.getDownloadAmount(), DownloadAmount.juz);
    });

    test('setLastReciterKey persists immediately', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettings(prefs);

      await settings.setLastReciterKey('Alafasy_128kbps');

      expect(prefs.getString(PreferenceKeys.lastReciterKey), 'Alafasy_128kbps');
      expect(settings.getLastReciterKey(), 'Alafasy_128kbps');
    });
  });

  group('reading back what a previous instance saved', () {
    test('a new AppSettings over the same prefs sees prior writes', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await AppSettings(prefs).setShouldStream(value: true);
      await AppSettings(prefs).setDownloadAmount(DownloadAmount.surahs);
      await AppSettings(prefs).setLastReciterKey('Husary_128kbps');

      final reloaded = AppSettings(prefs);
      expect(reloaded.shouldStream(), isTrue);
      expect(reloaded.getDownloadAmount(), DownloadAmount.surahs);
      expect(reloaded.getLastReciterKey(), 'Husary_128kbps');
    });
  });

  group('persistence across restart', () {
    test('values survive SharedPreferences being re-fetched', () async {
      SharedPreferences.setMockInitialValues({});
      final firstRun = await SharedPreferences.getInstance();
      await AppSettings(firstRun).setLastReciterKey('Ghamadi_40kbps');

      // Simulates the app restarting: a fresh call to getInstance(), the way
      // AppDependencies.bootstrap() does on every launch.
      final restarted = await SharedPreferences.getInstance();
      final settings = AppSettings(restarted);

      expect(settings.getLastReciterKey(), 'Ghamadi_40kbps');
    });
  });

  group('last-reciter behavior', () {
    test('switching reciters overwrites rather than accumulates', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = AppSettings(await SharedPreferences.getInstance());

      await settings.setLastReciterKey('Alafasy_128kbps');
      await settings.setLastReciterKey('Husary_128kbps');

      expect(settings.getLastReciterKey(), 'Husary_128kbps');
    });

    test(
      'an empty stored value round-trips as empty, not the default',
      () async {
        SharedPreferences.setMockInitialValues({
          PreferenceKeys.lastReciterKey: '',
        });
        final settings = AppSettings(await SharedPreferences.getInstance());

        expect(settings.getLastReciterKey(), '');
      },
    );
  });
}
