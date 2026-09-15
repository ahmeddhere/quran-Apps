import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../audio/presentation/audio_manager_screen.dart';
import '../../subac/domain/subac_setup.dart';
import '../data/app_settings.dart';
import '../domain/download_amount.dart';
import '../domain/mushaf_page_type.dart';
import '../domain/scrolling_mode.dart';
import 'reading_preferences_provider.dart';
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
  }

  Future<void> _pickSubacRangeMode() async {
    final selected = await showDialog<SubacRangeMode>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Range'),
        content: RadioGroup<SubacRangeMode>(
          groupValue: _subacRangeMode,
          onChanged: (value) => Navigator.of(context).pop(value),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final mode in SubacRangeMode.values)
                RadioListTile<SubacRangeMode>(
                  title: Text(mode.label),
                  value: mode,
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('CANCEL'),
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
        title: const Text('Start from'),
        content: RadioGroup<SubacStartFrom>(
          groupValue: _subacStartFrom,
          onChanged: (value) => Navigator.of(context).pop(value),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final value in SubacStartFrom.values)
                RadioListTile<SubacStartFrom>(
                  title: Text(value.label),
                  value: value,
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('CANCEL'),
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
        title: const Text('Subac first reciter'),
        content: RadioGroup<bool>(
          groupValue: _subacReciterStarts,
          onChanged: (value) => Navigator.of(context).pop(value),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              RadioListTile<bool>(title: Text('Reciter'), value: true),
              RadioListTile<bool>(title: Text('You'), value: false),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('CANCEL'),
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
        title: const Text('Review after your turn'),
        content: RadioGroup<SubacReviewMode>(
          groupValue: _subacReviewMode,
          onChanged: (value) => Navigator.of(context).pop(value),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final mode in SubacReviewMode.values)
                RadioListTile<SubacReviewMode>(
                  title: Text(mode.label),
                  value: mode,
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('CANCEL'),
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
        title: const Text('Download amount'),
        content: RadioGroup<DownloadAmount>(
          groupValue: _downloadAmount,
          onChanged: (value) => Navigator.of(context).pop(value),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final amount in DownloadAmount.values)
                RadioListTile<DownloadAmount>(
                  title: Text(amount.label),
                  value: amount,
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('CANCEL'),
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
        title: const Text('Page Type'),
        content: RadioGroup<MushafPageType>(
          groupValue: preferences.pageType,
          onChanged: (value) => Navigator.of(context).pop(value),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final type in MushafPageType.values)
                RadioListTile<MushafPageType>(
                  title: Text(type.label),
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
            child: const Text('CANCEL'),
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
        title: const Text('Scrolling mode'),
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
                    title: Text(mode.label),
                    subtitle: Text(mode.description),
                    value: mode,
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('CANCEL'),
          ),
        ],
      ),
    );
    if (selected == null || selected == preferences.scrollingMode) return;
    await preferences.setScrollingMode(selected);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<ThemeProvider>().isDark(context);
    final readingPreferences = context.watch<ReadingPreferencesProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const _SectionHeader(title: 'Display'),
          SwitchListTile(
            secondary: Icon(
              isDark ? FlutterRemix.moon_line : FlutterRemix.sun_line,
            ),
            title: const Text('Dark Mode'),
            subtitle: const Text('Invert the page for low light'),
            value: isDark,
            onChanged: (_) =>
                context.read<ThemeProvider>().toggleDarkMode(context),
          ),
          const _SectionHeader(title: 'Download Options'),
          SwitchListTile(
            secondary: const Icon(FlutterRemix.wifi_line),
            title: const Text('Streaming'),
            subtitle: const Text('Stream audio instead of downloading'),
            value: _shouldStream,
            onChanged: _setShouldStream,
          ),
          ListTile(
            leading: const Icon(FlutterRemix.download_line),
            title: const Text('Download amount'),
            subtitle: const Text(
              'Preferred download amount for non-gapless audio',
            ),
            trailing: Text(_downloadAmount.label),
            onTap: _pickDownloadAmount,
          ),
          ListTile(
            leading: const Icon(FlutterRemix.album_line),
            title: const Text('Audio Manager'),
            subtitle: const Text('Download or delete recitations per surah'),
            onTap: () => AudioManagerScreen.show(context),
          ),
          const _SectionHeader(title: 'Reading Preferences'),
          ListTile(
            leading: const Icon(FlutterRemix.book_open_line),
            title: const Text('Page Type (experimental)'),
            subtitle: const Text('Select the type of reading pages'),
            trailing: Text(readingPreferences.pageType.label),
            onTap: () => _pickPageType(readingPreferences),
          ),
          ListTile(
            leading: const Icon(FlutterRemix.arrow_up_down_line),
            title: const Text('Scrolling mode'),
            subtitle: const Text('The unit the reader moves through'),
            trailing: Text(readingPreferences.scrollingMode.label),
            onTap: () => _pickScrollingMode(readingPreferences),
          ),
          SwitchListTile(
            secondary: const Icon(FlutterRemix.information_line),
            title: const Text('Show page info'),
            subtitle: const Text(
              "Overlay page number, Surah name, and Juz' number while reading",
            ),
            value: readingPreferences.showPageInfo,
            onChanged: (value) =>
                readingPreferences.setShowPageInfo(value: value),
          ),
          SwitchListTile(
            secondary: const Icon(FlutterRemix.notification_line),
            title: const Text('Display marker popups'),
            subtitle: const Text("Display popup on reaching juz', hizb, etc."),
            value: readingPreferences.displayMarkerPopups,
            onChanged: (value) =>
                readingPreferences.setDisplayMarkerPopups(value: value),
          ),
          SwitchListTile(
            secondary: const Icon(FlutterRemix.bookmark_line),
            title: const Text('Highlight bookmarks'),
            subtitle: const Text('Highlight bookmarked ayahs while reading'),
            value: readingPreferences.highlightBookmarks,
            onChanged: (value) =>
                readingPreferences.setHighlightBookmarks(value: value),
          ),
          SwitchListTile(
            secondary: const Icon(FlutterRemix.volume_up_line),
            title: const Text('Volume key navigation'),
            subtitle: const Text('Navigate between pages using volume keys'),
            value: readingPreferences.volumeKeyNavigation,
            onChanged: (value) =>
                readingPreferences.setVolumeKeyNavigation(value: value),
          ),
          const _SectionHeader(title: 'Subac Options'),
          ListTile(
            leading: const Icon(FlutterRemix.arrow_left_right_line),
            title: const Text('Range'),
            subtitle: const Text('Preselected when Subac opens'),
            trailing: Text(_subacRangeMode.label),
            onTap: _pickSubacRangeMode,
          ),
          ListTile(
            leading: const Icon(FlutterRemix.flag_line),
            title: const Text('Start from'),
            subtitle: const Text('Where a session begins'),
            trailing: Text(_subacStartFrom.label),
            onTap: _pickSubacStartFrom,
          ),
          ListTile(
            leading: const Icon(FlutterRemix.mic_line),
            title: const Text('First reciter'),
            subtitle: const Text('Who takes the first verse'),
            trailing: Text(_subacReciterStarts ? 'Reciter' : 'You'),
            onTap: _pickSubacFirstReader,
          ),
          ListTile(
            leading: const Icon(FlutterRemix.eye_line),
            title: const Text('Review after your turn'),
            subtitle: const Text('Reveal the verse you read for 5s'),
            trailing: Text(_subacReviewMode.shortLabel),
            onTap: _pickSubacReviewMode,
          ),
        ],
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
