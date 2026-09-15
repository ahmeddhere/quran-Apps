import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../quran/domain/quran_metadata_repository.dart';
import '../../quran/domain/surah.dart';
import '../../quran/presentation/quran_reader_screen.dart';
import '../../quran/presentation/widgets/go_to_page_dialog.dart';
import '../../quran/presentation/widgets/surah_search_results.dart';
import '../../reading_progress/presentation/reading_progress_provider.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../settings/presentation/theme_provider.dart';
import 'widgets/bookmarks_tab.dart';
import 'widgets/index_menu_button.dart';
import 'widgets/juz_tab.dart';
import 'widgets/surahs_tab.dart';

/// The Mushaf index — Surahs, Juz' and Bookmarks — and the entry point into the
/// reader.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// Cap on the results panel, as a fraction of screen height, so the index's
  /// own tabs stay visible behind it.
  static const double _resultsHeightFraction = 0.6;

  // Inline search state — the same expand-the-bar pattern the reader uses,
  // rather than pushing a separate full-screen search route.
  final TextEditingController _searchField = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  bool _isSearchOpen = false;

  @override
  void dispose() {
    _searchField.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _openReader(int page) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => QuranReaderScreen(initialPage: page)),
    );
  }

  void _openSurah(Surah surah) => _openReader(surah.startPage);

  void _openSearch() {
    setState(() => _isSearchOpen = true);
    // Focus after the field exists so the soft keyboard opens immediately.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  void _closeSearch() {
    _searchFocus.unfocus();
    setState(() {
      _isSearchOpen = false;
      _searchField.clear();
    });
  }

  void _clearSearch() {
    setState(_searchField.clear);
    _searchFocus.requestFocus();
  }

  void _onSelectPage(int page) {
    _closeSearch();
    _openReader(page);
  }

  void _onSelectSurah(Surah surah) {
    _closeSearch();
    _openSurah(surah);
  }

  void _continueReading(BuildContext context) {
    _openReader(context.read<ReadingProgressProvider>().lastReadPage);
  }

  Future<void> _goToPage(BuildContext context) async {
    final current = context.read<ReadingProgressProvider>().lastReadPage;
    final page = await GoToPageDialog.show(context, currentPage: current);
    if (page != null && context.mounted) _openReader(page);
  }

  // ---- menu ---------------------------------------------------------------

  /// The menu's rows do nothing themselves; each one lands here, where what it
  /// means is already known — search is the index's own inline search bar,
  /// not a second one, and the theme is the app-wide setting the reader's own
  /// menu flips.
  Future<void> _onMenuSelected(IndexMenuAction action) async {
    switch (action) {
      case IndexMenuAction.search:
        _openSearch();
      case IndexMenuAction.goToPage:
        await _goToPage(context);
      case IndexMenuAction.darkMode:
        await context.read<ThemeProvider>().toggleDarkMode(context);
      case IndexMenuAction.settings:
        await SettingsScreen.show(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    // While searching, back means "leave search", never "leave the index":
    // the bar's ← calls _closeSearch, and canPop blocks the system back
    // gesture from popping the screen out from under the search field.
    return PopScope(
      canPop: !_isSearchOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isSearchOpen) _closeSearch();
      },
      child: DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            titleSpacing: _isSearchOpen ? 0 : null,
            // Exits search only — the index itself stays put. Outside search
            // the slot falls back to the Scaffold's own (absent) back button.
            leading: _isSearchOpen
                ? IconButton(
                    icon: const Icon(FlutterRemix.arrow_left_line),
                    tooltip: 'Close search',
                    onPressed: _closeSearch,
                  )
                : null,
            title: _isSearchOpen ? _searchTitle(context) : const Text('Quran'),
            actions: [
              // The clear button occupies a fixed-width slot whether or not
              // it is visible. Adding and removing the button as text comes
              // and goes would shift every other action sideways on the
              // first keystroke.
              if (_isSearchOpen)
                SizedBox(
                  width: AppSizes.minTapTarget,
                  child: _searchField.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(FlutterRemix.close_line),
                          tooltip: 'Clear',
                          onPressed: _clearSearch,
                        ),
                ),
              if (!_isSearchOpen) ...[
                IconButton(
                  icon: const Icon(FlutterRemix.book_open_line),
                  tooltip: 'Continue reading',
                  onPressed: () => _continueReading(context),
                ),
                IconButton(
                  icon: const Icon(FlutterRemix.search_line),
                  tooltip: 'Search',
                  onPressed: _openSearch,
                ),
                // The same sheet the reader opens, so "the menu" is one
                // thing wherever it is reached from.
                IndexMenuButton(onSelected: _onMenuSelected),
              ],
            ],
            bottom: const TabBar(
              tabs: [
                Tab(text: 'SURAHS'),
                Tab(text: "JUZ'"),
                Tab(text: 'BOOKMARKS'),
              ],
            ),
          ),
          body: Column(
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: TabBarView(
                        children: [
                          SurahsTab(onOpenSurah: _openSurah),
                          JuzTab(
                            onOpenPage: _openReader,
                            onOpenJuz: (juz) => _openReader(juz.startPage),
                          ),
                          BookmarksTab(onOpenPage: _openReader),
                        ],
                      ),
                    ),
                    // Results drop down from the bar and are capped in
                    // height, so the tabs stay visible behind them. With an
                    // empty query nothing is shown at all — only the bar
                    // changes.
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: _resultsPanel(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _searchTitle(BuildContext context) {
    return TextField(
      controller: _searchField,
      focusNode: _searchFocus,
      autofocus: true,
      textInputAction: TextInputAction.search,
      style: Theme.of(context).textTheme.bodyLarge,
      decoration: const InputDecoration(
        hintText: 'Search surah or page',
        border: InputBorder.none,
        // The bar already frames the field; the theme's outlined default
        // would draw a box inside a box.
        isCollapsed: true,
      ),
      onChanged: (_) => setState(() {}),
    );
  }

  /// The results panel, faded and slid in from under the bar rather than
  /// snapped into place: a full-width sheet that simply exists on the next
  /// frame reads as a glitch, and the slide says where it came from.
  Widget _resultsPanel(BuildContext context) {
    final showResults = _isSearchOpen && _searchField.text.trim().isNotEmpty;

    return AnimatedSwitcher(
      duration: AppMotion.duration(context, AppMotion.standard),
      reverseDuration: AppMotion.duration(context, AppMotion.fast),
      switchInCurve: AppMotion.enter,
      switchOutCurve: AppMotion.exit,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, -0.04),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: !showResults
          ? const SizedBox.shrink()
          : ConstrainedBox(
              key: const ValueKey('results'),
              constraints: BoxConstraints(
                maxHeight:
                    MediaQuery.sizeOf(context).height * _resultsHeightFraction,
              ),
              child: SurahSearchResults(
                query: _searchField.text,
                surahs: context.read<QuranMetadataRepository>().getSurahs(),
                onSelectPage: _onSelectPage,
                onSelectSurah: _onSelectSurah,
              ),
            ),
    );
  }
}
