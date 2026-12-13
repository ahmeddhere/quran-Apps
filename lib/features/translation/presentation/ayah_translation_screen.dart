import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../quran/domain/quran_metadata_repository.dart';
import '../../quran/presentation/quran_labels.dart';
import '../../quran/presentation/widgets/glass_app_bar.dart';
import '../../settings/presentation/widgets/app_bar_theme_toggle.dart';
import 'translation_language_screen.dart';
import 'translation_provider.dart';
import 'translation_view.dart';

/// Opened from the reader's ayah long-press menu (Tarjuma) once a language
/// has been picked.
///
/// Hosts the very same continuous, scrollable Arabic + translation list
/// ([TranslationView]) the reader's own Translation Mode uses — started at
/// the tapped ayah rather than at the current page. Scrolling down from here
/// reaches the next ayah, the next surah, and on to the end of the Mushaf,
/// exactly as it does there; nothing about the list itself is reimplemented.
class AyahTranslationScreen extends StatefulWidget {
  final int surah;
  final int ayahNumber;

  const AyahTranslationScreen({
    super.key,
    required this.surah,
    required this.ayahNumber,
  });

  static Future<void> show(
    BuildContext context, {
    required int surah,
    required int ayahNumber,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            AyahTranslationScreen(surah: surah, ayahNumber: ayahNumber),
      ),
    );
  }

  @override
  State<AyahTranslationScreen> createState() => _AyahTranslationScreenState();
}

class _AyahTranslationScreenState extends State<AyahTranslationScreen> {
  /// The surah currently at the top of the list — starts at the tapped
  /// ayah's surah and follows [TranslationView] as it scrolls, so the app
  /// bar title tracks whatever surah the reader has scrolled to.
  late int _topSurah = widget.surah;

  void _onVisibleAyahChanged(int surah, int ayah) {
    if (surah == _topSurah) return;
    setState(() => _topSurah = surah);
  }

  Future<void> _changeLanguage() async {
    await TranslationLanguageScreen.show(context);
    if (!mounted) return;
    // selectEdition() (inside that screen) clears the provider's loaded
    // surahs but doesn't fetch the new one on its own — without this, the
    // surah on screen would sit on an empty translation once the new
    // edition lands.
    unawaited(context.read<TranslationProvider>().ensureSuraLoaded(_topSurah));
  }

  @override
  Widget build(BuildContext context) {
    final surahMeta = context
        .read<QuranMetadataRepository>()
        .getSurahs()
        .firstWhere((s) => s.number == _topSurah);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        title: Text(surahMeta.displayTitle(context.l10n)),
        actions: [
          IconButton(
            icon: const Icon(FlutterRemix.translate),
            tooltip: context.l10n.translationChangeLanguage,
            onPressed: _changeLanguage,
          ),
          const AppBarThemeToggle(),
        ],
      ),
      body: SheetBody(
        child: TranslationView(
          initialSurah: widget.surah,
          initialAyah: widget.ayahNumber,
          onVisibleAyahChanged: _onVisibleAyahChanged,
          showHeaderForFirstItem: false,
        ),
      ),
    );
  }
}
