import 'package:shared_preferences/shared_preferences.dart';

import '../../subac/domain/subac_setup.dart';
import '../domain/download_amount.dart';
import '../domain/preference_keys.dart';

/// Audio download/playback preferences, backed by [SharedPreferences].
///
/// Every setter writes through immediately — there is no separate save step,
/// and no in-memory cache to fall out of sync with what is on disk. This is
/// the only place that is allowed to touch [SharedPreferences] for these
/// preferences; everything else — including a future EveryAyah download
/// manager or playback controller — goes through here so a key and its
/// default are only ever defined once.
///
/// [SharedPreferences] is injected rather than fetched internally so tests
/// can hand this a `setMockInitialValues`-backed instance instead of the
/// real platform channel.
class AppSettings {
  /// What a device with nothing stored gets — the smallest unit, until the
  /// reader picks something bigger.
  static const DownloadAmount _defaultDownloadAmount = DownloadAmount.page;

  final SharedPreferences _prefs;

  const AppSettings(this._prefs);

  /// Whether audio should stream rather than download first. Defaults to
  /// false: download-first is the safer default on a metered connection.
  bool shouldStream() =>
      _prefs.getBool(PreferenceKeys.streamingEnabled) ?? false;

  Future<void> setShouldStream({required bool value}) =>
      _prefs.setBool(PreferenceKeys.streamingEnabled, value);

  /// How much non-gapless audio to keep downloaded ahead of playback.
  DownloadAmount getDownloadAmount() {
    final stored = _prefs.getString(PreferenceKeys.downloadAmount);
    return DownloadAmount.values.firstWhere(
      (amount) => amount.name == stored,
      orElse: () => _defaultDownloadAmount,
    );
  }

  Future<void> setDownloadAmount(DownloadAmount amount) =>
      _prefs.setString(PreferenceKeys.downloadAmount, amount.name);

  /// The last-selected reciter's own [Reciter.id], as a string, or `''` if
  /// none has been chosen yet — what `ReciterRepository.resolveActiveReciter`
  /// reads at startup to restore it.
  String getLastReciterKey() =>
      _prefs.getString(PreferenceKeys.lastReciterKey) ?? '';

  Future<void> setLastReciterKey(String reciterKey) =>
      _prefs.setString(PreferenceKeys.lastReciterKey, reciterKey);

  /// The tafsir Sheikh last chosen in the picker — kept until another is
  /// chosen — or null on a device that has never chosen one (Sheekh Abdiqani).
  int? getLastTafsirReciterId() =>
      _prefs.getInt(PreferenceKeys.lastTafsirReciterId);

  Future<void> setLastTafsirReciterId(int reciterId) =>
      _prefs.setInt(PreferenceKeys.lastTafsirReciterId, reciterId);

  /// The Tafsiir lineup last chosen — sheikh ids with how many times each
  /// explains an ayah, in playing order — or empty when none was saved. Stored
  /// as `id:repeats,id:repeats`; anything unreadable is dropped.
  List<(int, int)> getTafsirLineup() {
    final raw = _prefs.getString(PreferenceKeys.tafsirLineup);
    if (raw == null || raw.isEmpty) return const [];
    final lineup = <(int, int)>[];
    for (final part in raw.split(',')) {
      final pair = part.split(':');
      if (pair.length != 2) continue;
      final id = int.tryParse(pair[0]);
      final repeats = int.tryParse(pair[1]);
      if (id == null || repeats == null || repeats < 1) continue;
      lineup.add((id, repeats));
    }
    return lineup;
  }

  Future<void> setTafsirLineup(List<(int, int)> lineup) => _prefs.setString(
    PreferenceKeys.tafsirLineup,
    [for (final (id, repeats) in lineup) '$id:$repeats'].join(','),
  );

  // ---- Subac (alternating recitation) defaults ------------------------
  //
  // The range and first-reader choice are managed from the Settings screen
  // ("Subac Options"); the Subac icon reads them when a session starts.

  /// The default range the Subac icon starts a session over. Defaults to
  /// [SubacRangeMode.page] — just the current page, the shortest session.
  SubacRangeMode getSubacRangeMode() {
    final stored = _prefs.getString(PreferenceKeys.subacRangeMode);
    return SubacRangeMode.values.firstWhere(
      (mode) => mode.name == stored,
      orElse: () => SubacRangeMode.page,
    );
  }

  Future<void> setSubacRangeMode(SubacRangeMode mode) =>
      _prefs.setString(PreferenceKeys.subacRangeMode, mode.name);

  /// Where the Subac icon begins a session. Defaults to
  /// [SubacStartFrom.currentPage] — the current page's first ayah, whatever
  /// the range mode.
  SubacStartFrom getSubacStartFrom() {
    final stored = _prefs.getString(PreferenceKeys.subacStartFrom);
    return SubacStartFrom.values.firstWhere(
      (value) => value.name == stored,
      orElse: () => SubacStartFrom.currentPage,
    );
  }

  Future<void> setSubacStartFrom(SubacStartFrom value) =>
      _prefs.setString(PreferenceKeys.subacStartFrom, value.name);

  /// Whether the reciter takes the first ayah by default. Defaults to true —
  /// hearing the verse first is the usual way to practise it.
  bool getSubacReciterStarts() =>
      _prefs.getBool(PreferenceKeys.subacReciterStarts) ?? true;

  Future<void> setSubacReciterStarts({required bool value}) =>
      _prefs.setBool(PreferenceKeys.subacReciterStarts, value);

  /// Whether the first-launch permission step is finished. Defaults to false.
  bool getPermissionsOnboarded() =>
      _prefs.getBool(PreferenceKeys.permissionsOnboarded) ?? false;

  Future<void> setPermissionsOnboarded() =>
      _prefs.setBool(PreferenceKeys.permissionsOnboarded, true);
}
