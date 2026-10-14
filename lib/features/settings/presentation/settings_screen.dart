import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../audio/presentation/audio_manager_screen.dart';
import '../../subac/domain/subac_setup.dart';
import '../../subac/presentation/subac_labels.dart';
import '../../subac/presentation/subac_rules_sheet.dart';
import '../data/app_settings.dart';
import '../domain/app_language.dart';
import '../domain/download_amount.dart';
import '../domain/mushaf_page_type.dart';
import '../domain/scrolling_mode.dart';
import 'locale_provider.dart';
import 'reading_preferences_provider.dart';
import 'settings_labels.dart';
import 'theme_provider.dart';

/// The app's settings, as a screen of its own rather than a sheet — unlike
/// the overflow menu's rows, which act on the screen behind them, this is a
/// destination in its own right that the reader and the index both link to.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  static Future<void> show(BuildContext context) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
  }

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final AppSettings _appSettings;
  late bool _shouldStream;
  late DownloadAmount _downloadAmount;
  late SubacRangeMode _subacRangeMode;
  late SubacStartFrom _subacStartFrom;
  late bool _subacReciterStarts;
  late SubacReviewMode _subacReviewMode;
  late bool _subacAiListening;

  @override
  void initState() {
    super.initState();
    _appSettings = context.read<AppSettings>();
    _shouldStream = _appSettings.shouldStream();
    _downloadAmount = _appSettings.getDownloadAmount();
    _subacRangeMode = _appSettings.getSubacRangeMode();
    _subacStartFrom = _appSettings.getSubacStartFrom();
    _subacReciterStarts = _appSettings.getSubacReciterStarts();
    _subacReviewMode = _appSettings.getSubacReviewMode();
    _subacAiListening = _appSettings.getSubacAiListening();
  }

  Future<void> _pickSubacRangeMode() async {
    final selected = await showDialog<SubacRangeMode>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.settingsSubacRange),
        content: RadioGroup<SubacRangeMode>(
          groupValue: _subacRangeMode,
          onChanged: (value) => Navigator.of(context).pop(value),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final mode in SubacRangeMode.values)
                RadioListTile<SubacRangeMode>(
                  title: Text(mode.label(context.l10n)),
                  value: mode,
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.l10n.commonCancelUpper),
          ),
        ],
      ),
    );
    if (selected == null || selected == _subacRangeMode) return;
    setState(() => _subacRangeMode = selected);
    await _appSettings.setSubacRangeMode(selected);
  }

  Future<void> _pickSubacStartFrom() async {
    final selected = await showDialog<SubacStartFrom>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.settingsSubacStartFrom),
        content: RadioGroup<SubacStartFrom>(
          groupValue: _subacStartFrom,
          onChanged: (value) => Navigator.of(context).pop(value),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final value in SubacStartFrom.values)
                RadioListTile<SubacStartFrom>(
                  title: Text(value.label(context.l10n)),
                  value: value,
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.l10n.commonCancelUpper),
          ),
        ],
      ),
    );
    if (selected == null || selected == _subacStartFrom) return;
    setState(() => _subacStartFrom = selected);
    await _appSettings.setSubacStartFrom(selected);
  }

  Future<void> _pickSubacFirstReader() async {
    final selected = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.settingsSubacFirstReciterDialog),
        content: RadioGroup<bool>(
          groupValue: _subacReciterStarts,
          onChanged: (value) => Navigator.of(context).pop(value),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<bool>(
                title: Text(context.l10n.subacWhoReciter),
                value: true,
              ),
              RadioListTile<bool>(
                title: Text(context.l10n.subacWhoYou),
                value: false,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.l10n.commonCancelUpper),
          ),
        ],
      ),
    );
    if (selected == null || selected == _subacReciterStarts) return;
    setState(() => _subacReciterStarts = selected);
    await _appSettings.setSubacReciterStarts(value: selected);
  }

  Future<void> _pickSubacReviewMode() async {
    final selected = await showDialog<SubacReviewMode>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.settingsSubacReview),
        content: RadioGroup<SubacReviewMode>(
          groupValue: _subacReviewMode,
          onChanged: (value) => Navigator.of(context).pop(value),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final mode in SubacReviewMode.values)
                RadioListTile<SubacReviewMode>(
                  title: Text(mode.label(context.l10n)),
                  value: mode,
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.l10n.commonCancelUpper),
          ),
        ],
      ),
    );
    if (selected == null || selected == _subacReviewMode) return;
    setState(() => _subacReviewMode = selected);
    await _appSettings.setSubacReviewMode(selected);
  }

  Future<void> _setShouldStream(bool value) async {
    setState(() => _shouldStream = value);
    await _appSettings.setShouldStream(value: value);
  }

  Future<void> _pickDownloadAmount() async {
    final selected = await showDialog<DownloadAmount>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.settingsDownloadAmount),
        content: RadioGroup<DownloadAmount>(
          groupValue: _downloadAmount,
          onChanged: (value) => Navigator.of(context).pop(value),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final amount in DownloadAmount.values)
                RadioListTile<DownloadAmount>(
                  title: Text(amount.label(context.l10n)),
                  value: amount,
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.l10n.commonCancelUpper),
          ),
        ],
      ),
    );
    if (selected == null || selected == _downloadAmount) return;
    setState(() => _downloadAmount = selected);
    await _appSettings.setDownloadAmount(selected);
  }

  Future<void> _pickPageType(ReadingPreferencesProvider preferences) async {
    final selected = await showDialog<MushafPageType>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.settingsPageType),
        content: RadioGroup<MushafPageType>(
          groupValue: preferences.pageType,
          onChanged: (value) => Navigator.of(context).pop(value),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final type in MushafPageType.values)
                RadioListTile<MushafPageType>(
                  title: Text(type.label(context.l10n)),
                  value: type,
                  // With a single page type today, the row shown is always
                  // already selected, and a plain (non-toggleable) radio
                  // does not call onChanged for a tap that does not change
                  // the value — so without this, tapping the only row in
                  // the list would do nothing at all rather than close the
                  // dialog.
                  toggleable: true,
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.l10n.commonCancelUpper),
          ),
        ],
      ),
    );
    if (selected == null || selected == preferences.pageType) return;
    await preferences.setPageType(selected);
  }

  Future<void> _pickScrollingMode(
    ReadingPreferencesProvider preferences,
  ) async {
    final selected = await showDialog<ScrollingMode>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.settingsKhatmaScrolling),
        // Scrollable: six options, each carrying a line of description, is
        // more than a short dialog fits on a phone.
        content: SingleChildScrollView(
          child: RadioGroup<ScrollingMode>(
            groupValue: preferences.scrollingMode,
            onChanged: (value) => Navigator.of(context).pop(value),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final mode in ScrollingMode.values)
                  RadioListTile<ScrollingMode>(
                    title: Text(mode.label(context.l10n)),
                    subtitle: Text(mode.description(context.l10n)),
                    value: mode,
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.l10n.commonCancelUpper),
          ),
        ],
      ),
    );
    if (selected == null || selected == preferences.scrollingMode) return;
    await preferences.setScrollingMode(selected);
  }

  Future<void> _pickLanguage(LocaleProvider localeProvider) async {
    // With no choice stored the app follows the device, so the row ticked is
    // whichever language is actually on screen.
    final current =
        localeProvider.language ??
        AppLanguage.fromCode(Localizations.localeOf(context).languageCode);
    final selected = await showDialog<AppLanguage>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.settingsLanguage),
        content: RadioGroup<AppLanguage>(
          groupValue: current,
          onChanged: (value) => Navigator.of(context).pop(value),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final language in AppLanguage.values)
                RadioListTile<AppLanguage>(
                  title: Text(language.nativeName),
                  value: language,
                  // Tapping the language already on screen still closes the
                  // dialog — and, for a device-default language, makes the
                  // choice explicit so a later device change can't move it.
                  toggleable: true,
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.l10n.commonCancelUpper),
          ),
        ],
      ),
    );
    if (selected == null) return;
    await localeProvider.setLanguage(selected);
  }

  Future<void> _pickKhatmaNotifyTime(
    ReadingPreferencesProvider preferences,
  ) async {
    final current = TimeOfDay(
      hour: preferences.khatmaNotifyMinutes ~/ 60,
      minute: preferences.khatmaNotifyMinutes % 60,
    );
    final selected = await showTimePicker(
      context: context,
      initialTime: current,
    );
    if (selected == null || selected == current) return;
    await preferences.setKhatmaNotifyMinutes(
      selected.hour * 60 + selected.minute,
    );
  }

  /// "8:00 PM" from minutes-since-midnight — [TimeOfDay.format] needs a
  /// [BuildContext] just to read the locale's hour format, which the trailing
  /// label here already has.
  String _formatTimeOfDay(int minutes) {
    final time = TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
    return time.format(context);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<ThemeProvider>().isDark(context);
    final readingPreferences = context.watch<ReadingPreferencesProvider>();
    final localeProvider = context.watch<LocaleProvider>();
    final l10n = context.l10n;
    final languageName =
        (localeProvider.language ??
                AppLanguage.fromCode(
                  Localizations.localeOf(context).languageCode,
                ))
            ?.nativeName;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.commonSettings)),
      body: SheetBody(
        child: ListView(
          children: [
            _SectionHeader(title: l10n.settingsSectionDisplay),
            ListTile(
              leading: const Icon(
                FlutterRemix.translate_2,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.settingsLanguage),
              subtitle: Text(l10n.settingsLanguageSubtitle),
              trailing: languageName == null ? null : Text(languageName),
              onTap: () => _pickLanguage(localeProvider),
            ),
            SwitchListTile(
              secondary: Icon(
                isDark ? FlutterRemix.moon_line : FlutterRemix.sun_line,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.settingsDarkMode),
              subtitle: Text(l10n.settingsDarkModeSubtitle),
              value: isDark,
              onChanged: (_) =>
                  context.read<ThemeProvider>().toggleDarkMode(context),
            ),
            _SectionHeader(title: l10n.settingsSectionDownloadOptions),
            SwitchListTile(
              secondary: const Icon(
                FlutterRemix.wifi_line,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.settingsStreaming),
              subtitle: Text(l10n.settingsStreamingSubtitle),
              value: _shouldStream,
              onChanged: _setShouldStream,
            ),
            ListTile(
              leading: const Icon(
                FlutterRemix.download_line,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.settingsDownloadAmount),
              subtitle: Text(l10n.settingsDownloadAmountSubtitle),
              trailing: Text(_downloadAmount.label(l10n)),
              onTap: _pickDownloadAmount,
            ),
            ListTile(
              leading: const Icon(
                FlutterRemix.album_line,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.audioManagerTitle),
              subtitle: Text(l10n.settingsAudioManagerSubtitle),
              onTap: () => AudioManagerScreen.show(context),
            ),
            _SectionHeader(title: l10n.settingsSectionReadingPreferences),
            ListTile(
              leading: const Icon(
                FlutterRemix.book_open_line,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.settingsPageTypeExperimental),
              subtitle: Text(l10n.settingsPageTypeSubtitle),
              trailing: Text(readingPreferences.pageType.label(l10n)),
              onTap: () => _pickPageType(readingPreferences),
            ),
            ListTile(
              leading: const Icon(
                FlutterRemix.arrow_up_down_line,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.settingsKhatmaScrolling),
              subtitle: Text(l10n.settingsKhatmaScrollingSubtitle),
              trailing: Text(readingPreferences.scrollingMode.label(l10n)),
              onTap: () => _pickScrollingMode(readingPreferences),
            ),
            SwitchListTile(
              secondary: const Icon(
                FlutterRemix.notification_2_line,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.settingsNotify),
              subtitle: Text(l10n.settingsNotifySubtitle),
              value: readingPreferences.khatmaNotify,
              onChanged: (value) =>
                  readingPreferences.setKhatmaNotify(value: value),
            ),
            if (readingPreferences.khatmaNotify)
              ListTile(
                leading: const Icon(
                  FlutterRemix.time_line,
                  size: AppIconSize.listInline,
                ),
                title: Text(l10n.settingsReminderTime),
                subtitle: Text(l10n.settingsReminderTimeSubtitle),
                trailing: Text(
                  _formatTimeOfDay(readingPreferences.khatmaNotifyMinutes),
                ),
                onTap: () => _pickKhatmaNotifyTime(readingPreferences),
              ),
            SwitchListTile(
              secondary: const Icon(
                FlutterRemix.information_line,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.settingsShowPageInfo),
              subtitle: Text(l10n.settingsShowPageInfoSubtitle),
              value: readingPreferences.showPageInfo,
              onChanged: (value) =>
                  readingPreferences.setShowPageInfo(value: value),
            ),
            SwitchListTile(
              secondary: const Icon(
                FlutterRemix.notification_line,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.settingsDisplayMarkerPopups),
              subtitle: Text(l10n.settingsDisplayMarkerPopupsSubtitle),
              value: readingPreferences.displayMarkerPopups,
              onChanged: (value) =>
                  readingPreferences.setDisplayMarkerPopups(value: value),
            ),
            SwitchListTile(
              secondary: const Icon(
                FlutterRemix.bookmark_line,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.settingsHighlightBookmarks),
              subtitle: Text(l10n.settingsHighlightBookmarksSubtitle),
              value: readingPreferences.highlightBookmarks,
              onChanged: (value) =>
                  readingPreferences.setHighlightBookmarks(value: value),
            ),
            SwitchListTile(
              secondary: const Icon(
                FlutterRemix.volume_up_line,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.settingsVolumeKeyNavigation),
              subtitle: Text(l10n.settingsVolumeKeyNavigationSubtitle),
              value: readingPreferences.volumeKeyNavigation,
              onChanged: (value) =>
                  readingPreferences.setVolumeKeyNavigation(value: value),
            ),
            _SectionHeader(title: l10n.settingsSectionSubacOptions),
            ListTile(
              leading: const Icon(
                FlutterRemix.arrow_left_right_line,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.settingsSubacRange),
              subtitle: Text(l10n.settingsSubacRangeSubtitle),
              trailing: Text(_subacRangeMode.label(l10n)),
              onTap: _pickSubacRangeMode,
            ),
            ListTile(
              leading: const Icon(
                FlutterRemix.flag_line,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.settingsSubacStartFrom),
              subtitle: Text(l10n.settingsSubacStartFromSubtitle),
              trailing: Text(_subacStartFrom.label(l10n)),
              onTap: _pickSubacStartFrom,
            ),
            ListTile(
              leading: const Icon(
                FlutterRemix.mic_line,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.settingsSubacFirstReciter),
              subtitle: Text(l10n.settingsSubacFirstReciterSubtitle),
              trailing: Text(
                _subacReciterStarts ? l10n.subacWhoReciter : l10n.subacWhoYou,
              ),
              onTap: _pickSubacFirstReader,
            ),
            ListTile(
              leading: const Icon(
                FlutterRemix.eye_line,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.settingsSubacReview),
              subtitle: Text(l10n.settingsSubacReviewSubtitle),
              trailing: Text(_subacReviewMode.shortLabel(l10n)),
              onTap: _pickSubacReviewMode,
            ),
            SwitchListTile(
              secondary: const Icon(
                FlutterRemix.mic_2_line,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.settingsSubacAi),
              subtitle: Text(l10n.settingsSubacAiSubtitle),
              value: _subacAiListening,
              onChanged: (value) {
                setState(() => _subacAiListening = value);
                unawaited(_appSettings.setSubacAiListening(value: value));
              },
            ),
            ListTile(
              leading: const Icon(
                FlutterRemix.question_line,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.settingsSubacRules),
              subtitle: Text(l10n.settingsSubacRulesSubtitle),
              onTap: () => unawaited(showSubacRules(context)),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}
