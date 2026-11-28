import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/pill_tab_bar.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../quran/presentation/widgets/reader_bottom_nav.dart';
import '../data/hadith_search_history.dart';
import '../domain/hadith.dart';
import '../domain/hadith_baab.dart';
import '../domain/hadith_book.dart';
import 'hadith_baab_list_screen.dart';
import 'hadith_page.dart';
import 'hadith_provider.dart';
import 'hadith_reader_colors.dart';
import 'widgets/hadith_bottom_nav.dart';
import 'widgets/hadith_index_card.dart';
import 'widgets/hadith_list_tile.dart';

/// What the search screen searches — one tab each.
enum _SearchKind { hadith, narrators, baabs }

/// Searching the Nine Books: البحث, with one tab per thing to search —
/// الحديث (the hadith text, or its number), الرواة (the narrator line and
/// the Arabic chain) and الأبواب (Baab titles) — over one field with its own
/// ابحث button. Each tab introduces itself until something is typed.
///
/// Only what `assets/hadith.db` actually carries gets a tab: there is no
/// topic index and no Mishkat al-Masabih in it, so neither is offered.
class HadithSearchScreen extends StatefulWidget {
  /// Threaded through to `HadithPage`, which is what actually shows the
  /// Mushaf reader's own bottom nav and needs it — see `HadithScreen`.
  final ValueChanged<ReaderDestination> onSwitchDestination;

  /// The reader's own `HadithBottomNav`, floated over the foot of the
  /// screen when opened from inside `HadithPage` — see
  /// `HadithTocScreen.bottomNav`. Null from the Nine Books, which shows no
  /// bar here.
  final Widget? bottomNav;

  const HadithSearchScreen({
    super.key,
    required this.onSwitchDestination,
    this.bottomNav,
  });

  static Future<void> show(
    BuildContext context, {
    required ValueChanged<ReaderDestination> onSwitchDestination,
    Widget? bottomNav,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HadithSearchScreen(
          onSwitchDestination: onSwitchDestination,
          bottomNav: bottomNav,
        ),
      ),
    );
  }

  @override
  State<HadithSearchScreen> createState() => _HadithSearchScreenState();
}

class _HadithSearchScreenState extends State<HadithSearchScreen>
    with SingleTickerProviderStateMixin {
  static const Duration _searchDelay = Duration(milliseconds: 300);

  late final TabController _tabs = TabController(
    length: _SearchKind.values.length,
    vsync: this,
  )..addListener(_onTabChanged);

  final TextEditingController _field = TextEditingController();
  final FocusNode _focus = FocusNode();

  Timer? _debounce;

  /// Guards against a slow query for an old string (or an old tab) landing
  /// after a fast one for what the reader has since typed or picked.
  int _token = 0;

  List<Hadith> _hadiths = const [];
  List<HadithBaabMatch> _baabs = const [];
  bool _isSearching = false;

  _SearchKind get _kind => _SearchKind.values[_tabs.index];

  @override
  void dispose() {
    _debounce?.cancel();
    _tabs.dispose();
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (_tabs.indexIsChanging) return;
    // Same words, new kind of search.
    _onChanged(_field.text);
  }

  /// The hadith text search is too heavy (and too vague) to run on one to
  /// three letters, so it waits for [_minHadithLetters]. A bare hadith number
  /// is a direct lookup, not a text search, so it is exempt.
  static const int _minHadithLetters = 4;

  bool _tooShort(String query) =>
      _kind == _SearchKind.hadith &&
      hadithNumberQuery(query) == null &&
      query.replaceAll(RegExp(r'\s+'), '').length < _minHadithLetters;

  void _onChanged(String query) {
    _debounce?.cancel();
    if (query.trim().isEmpty || _tooShort(query)) {
      _token++;
      setState(() {
        _hadiths = const [];
        _baabs = const [];
        _isSearching = false;
      });
      return;
    }
    setState(() => _isSearching = true);
    _debounce = Timer(_searchDelay, () => _run(query));
  }

  /// The ابحث button and the keyboard's own search key: run now rather
  /// than after the typing pause, and put the keyboard away to show the
  /// results.
  void _submit() {
    _debounce?.cancel();
    _focus.unfocus();
    if (_field.text.trim().isEmpty || _tooShort(_field.text)) return;
    _remember();
    setState(() => _isSearching = true);
    unawaited(_run(_field.text));
  }

  /// Saves what is in the field to the recent searches — on a search run on
  /// purpose, or a result opened; see [HadithSearchHistory].
  void _remember() =>
      HadithSearchHistory.maybeOf(context, listen: false)?.add(_field.text);

  /// A recent search tapped: searched again, as typed then.
  void _searchAgain(String query) {
    _field.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
    );
    _submit();
  }

  Future<void> _run(String query) async {
    final token = ++_token;
    final provider = context.read<HadithProvider>();
    final kind = _kind;
    switch (kind) {
      case _SearchKind.hadith || _SearchKind.narrators:
        final results = kind == _SearchKind.hadith
            ? await provider.search(query)
            : await provider.searchNarrators(query);
        if (!mounted || token != _token) return;
        setState(() {
          _hadiths = results;
          _baabs = const [];
          _isSearching = false;
        });
      case _SearchKind.baabs:
        final results = await provider.searchBaabs(query);
        if (!mounted || token != _token) return;
        setState(() {
          _baabs = results;
          _hadiths = const [];
          _isSearching = false;
        });
    }
  }

  /// [bookId]'s collection, or null if the catalog somehow doesn't carry
  /// it — the result still shows, it just goes unlabelled rather than
  /// claiming to belong to whichever book happened to be first.
  HadithBook? _book(int bookId) {
    for (final book in context.read<HadithProvider>().books) {
      if (book.id == bookId) return book;
    }
    return null;
  }

  void _openHadith(Hadith hadith) {
    final book = _book(hadith.bookId);
    if (book == null) return;
    _remember();
    HadithPage.show(
      context,
      book: book,
      initialHadithId: hadith.id,
      onSwitchDestination: widget.onSwitchDestination,
    );
  }

  void _openBaab(HadithBaabMatch match) {
    final book = _book(match.chapter.bookId);
    if (book == null) return;
    _remember();
    HadithBaabListScreen.openSection(
      context,
      book: book,
      chapter: match.chapter,
      baab: match.baab,
      onSwitchDestination: widget.onSwitchDestination,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      // Right-to-left in every language, as every Hadith screen is: the
      // tabs read الحديث first from the right, over Arabic results.
      textDirection: TextDirection.rtl,
      child: Scaffold(
        // With the reader's bar along, the keyboard slides up *over* it
        // rather than shoving it up to ride on top of the keys — see the
        // results' own inset below.
        resizeToAvoidBottomInset: widget.bottomNav == null,
        appBar: AppBar(
          title: Text(context.l10n.hadithSearchTitle),
          // Tabs set in the navy frame, as on the Adkar screen.
          bottom: PillTabBar(
            controller: _tabs,
            labels: [
              context.l10n.hadithSearchTabHadith,
              context.l10n.hadithSearchTabNarrators,
              context.l10n.hadithSearchTabBaabs,
            ],
          ),
        ),
        body: SheetBody(
          child: Stack(
            children: [
              Padding(
                padding: EdgeInsets.only(
                  bottom: widget.bottomNav == null
                      ? 0
                      : MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.xl,
                        AppSpacing.lg,
                        AppSpacing.xl,
                        AppSpacing.md,
                      ),
                      child: _SearchBox(
                        controller: _field,
                        focusNode: _focus,
                        onChanged: _onChanged,
                        onSubmit: _submit,
                      ),
                    ),
                    Expanded(child: _body(context)),
                  ],
                ),
              ),
              if (widget.bottomNav case final bar?)
                Align(alignment: Alignment.bottomCenter, child: bar),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final l10n = context.l10n;
    // Nothing typed yet: the recent searches, if there are any.
    final history = HadithSearchHistory.maybeOf(context);
    if (_field.text.trim().isEmpty &&
        history != null &&
        history.entries.isNotEmpty) {
      return _RecentSearches(
        history: history,
        onSelected: _searchAgain,
        bottomPadding: widget.bottomNav == null
            ? AppSpacing.sm
            : HadithBottomNav.heightOf(context),
      );
    }
    if (_field.text.trim().isEmpty || _tooShort(_field.text)) {
      return switch (_kind) {
        _SearchKind.hadith => EmptyState(
          icon: FlutterRemix.book_open_line,
          title: l10n.hadithSearchIntroHadithTitle,
          subtitle: l10n.hadithSearchIntroHadithBody,
        ),
        _SearchKind.narrators => EmptyState(
          icon: FlutterRemix.user_voice_line,
          title: l10n.hadithSearchIntroNarratorsTitle,
          subtitle: l10n.hadithSearchIntroNarratorsBody,
        ),
        _SearchKind.baabs => EmptyState(
          icon: FlutterRemix.list_unordered,
          title: l10n.hadithSearchIntroBaabsTitle,
          subtitle: l10n.hadithSearchIntroBaabsBody,
        ),
      };
    }
    if (_isSearching) return const LoadingView();

    // Clear of the reader's bar, when one floats over the foot.
    final bottomPad = widget.bottomNav == null
        ? AppSpacing.sm
        : HadithBottomNav.heightOf(context);

    if (_kind == _SearchKind.baabs) {
      if (_baabs.isEmpty) {
        return EmptyState(
          icon: FlutterRemix.search_line,
          title: l10n.hadithSearchNoBaabs,
          subtitle: l10n.hadithNotFoundWords,
        );
      }
      return ListView.separated(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          bottomPad,
        ),
        itemCount: _baabs.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (context, index) {
          final match = _baabs[index];
          return HadithIndexCard(
            title: match.baab.displayTitle,
            // Where it is: the collection, then the Kitab.
            subtitle: [
              ?_book(match.chapter.bookId)?.nameAr,
              match.chapter.displayTitle,
            ].join(' · '),
            onTap: () => _openBaab(match),
          );
        },
      );
    }

    if (_hadiths.isEmpty) {
      return EmptyState(
        icon: FlutterRemix.search_line,
        title: l10n.hadithNotFound,
        subtitle:
            _kind == _SearchKind.hadith &&
                hadithNumberQuery(_field.text) != null
            ? l10n.hadithNotFoundNumber
            : l10n.hadithNotFoundWords,
      );
    }
    return ListView.separated(
      padding: EdgeInsets.only(bottom: bottomPad),
      itemCount: _hadiths.length,
      separatorBuilder: (_, _) => const Divider(height: 1, indent: 20),
      itemBuilder: (context, index) {
        final hadith = _hadiths[index];
        return HadithListTile(
          hadith: hadith,
          bookName: _book(hadith.bookId)?.nameAr,
          onTap: () => _openHadith(hadith),
        );
      },
    );
  }
}

/// The reader's recent searches, newest first: tap one to search it again,
/// ✕ to forget it, Clear all to forget them all.
class _RecentSearches extends StatelessWidget {
  final HadithSearchHistory history;
  final ValueChanged<String> onSelected;
  final double bottomPadding;

  const _RecentSearches({
    required this.history,
    required this.onSelected,
    required this.bottomPadding,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final l10n = context.l10n;
    final entries = history.entries;

    return ListView.builder(
      padding: EdgeInsets.only(bottom: bottomPadding),
      itemCount: entries.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.xl,
              0,
              AppSpacing.sm,
              0,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.hadithRecentSearches,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colors.onSurfaceMuted,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: history.clear,
                  child: Text(l10n.commonClearAll),
                ),
              ],
            ),
          );
        }
        final query = entries[index - 1];
        return ListTile(
          contentPadding: const EdgeInsetsDirectional.only(
            start: AppSpacing.xl,
            end: AppSpacing.sm,
          ),
          leading: Icon(
            FlutterRemix.history_line,
            color: colors.onSurfaceMuted,
          ),
          title: Text(query, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: IconButton(
            icon: Icon(FlutterRemix.close_line, color: colors.onSurfaceMuted),
            tooltip: l10n.commonRemove,
            onPressed: () => history.remove(query),
          ),
          onTap: () => onSelected(query),
        );
      },
    );
  }
}

/// The search field with its ابحث button joined to its far end — one
/// rounded bar, the button in the app's action fill.
class _SearchBox extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmit;

  const _SearchBox({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = HadithReaderColors.of(context);
    final appColors = AppColors.of(context);

    return ClipRRect(
      borderRadius: AppRadius.medium,
      child: Material(
        color: colors.chipFill,
        child: SizedBox(
          height: 52,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Center(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    onChanged: onChanged,
                    onSubmitted: (_) => onSubmit(),
                    textInputAction: TextInputAction.search,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: colors.onChipFill,
                    ),
                    decoration: InputDecoration(
                      hintText: context.l10n.hadithSearchFieldHint,
                      hintStyle: theme.textTheme.bodyLarge?.copyWith(
                        color: colors.onSurfaceMuted,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                      ),
                      suffixIcon: ValueListenableBuilder<TextEditingValue>(
                        valueListenable: controller,
                        builder: (context, value, _) => value.text.isEmpty
                            ? const SizedBox.shrink()
                            : IconButton(
                                icon: Icon(
                                  FlutterRemix.close_line,
                                  color: colors.onSurfaceMuted,
                                ),
                                tooltip: context.l10n.commonClear,
                                onPressed: () {
                                  controller.clear();
                                  onChanged('');
                                  focusNode.requestFocus();
                                },
                              ),
                      ),
                    ),
                  ),
                ),
              ),
              Material(
                color: appColors.actionFill,
                child: InkWell(
                  onTap: onSubmit,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xl,
                    ),
                    child: Center(
                      child: Text(
                        context.l10n.hadithSearchButton,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: appColors.onActionFill,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
