import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../domain/ayah.dart';
import '../domain/quran_metadata_repository.dart';
import 'widgets/quran_search_results.dart';

/// Searching the Mushaf, on a screen of its own.
///
/// It used to be a field in the reader's top bar, which cost the bar most of
/// its width for a control that is used for a few seconds at a time and then
/// not again for an hour — and gave the results nowhere to go but a capped
/// panel hanging over the page the reader was trying to read. A route instead:
/// the field gets the full width, the results get the full height, and the
/// reading screen goes back to being a reading screen.
///
/// Pops with the page number of the chosen verse, or null if the reader backs
/// out — the same contract `BookmarksScreen` uses, so the reader turns to the
/// result in place rather than stacking a second reader on top of itself.
class QuranSearchScreen extends StatefulWidget {
  const QuranSearchScreen({super.key});

  static Future<int?> show(BuildContext context) {
    return Navigator.of(
      context,
    ).push<int>(MaterialPageRoute(builder: (_) => const QuranSearchScreen()));
  }

  @override
  State<QuranSearchScreen> createState() => _QuranSearchScreenState();
}

class _QuranSearchScreenState extends State<QuranSearchScreen> {
  /// Long enough that typing a word does not fire a query per keystroke,
  /// short enough that the results feel like they are following the typing.
  static const Duration _searchDelay = Duration(milliseconds: 300);

  final TextEditingController _field = TextEditingController();
  final FocusNode _focus = FocusNode();

  Timer? _debounce;

  /// Guards against a slow query for an old string landing after a fast one
  /// for the string the reader has since typed.
  int _token = 0;

  List<Ayah> _results = const [];
  bool _isSearching = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged(String query) {
    _debounce?.cancel();
    if (query.trim().isEmpty) {
      setState(() {
        _results = const [];
        _isSearching = false;
      });
      return;
    }
    setState(() => _isSearching = true);
    _debounce = Timer(_searchDelay, () => _run(query));
  }

  Future<void> _run(String query) async {
    final token = ++_token;
    final results = await context.read<QuranMetadataRepository>().searchAyahs(
      query,
    );
    if (!mounted || token != _token) return;
    setState(() {
      _results = results;
      _isSearching = false;
    });
  }

  void _clear() {
    _field.clear();
    _onChanged('');
    _focus.requestFocus();
  }

  void _select(Ayah ayah) {
    final page = context.read<QuranMetadataRepository>().pageForAyah(
      ayah.surahId,
      ayah.ayahNumber,
    );
    Navigator.of(context).pop(page);
  }

  @override
  Widget build(BuildContext context) {
    final repository = context.read<QuranMetadataRepository>();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        leading: IconButton(
          icon: const BackButtonIcon(),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: TextField(
          controller: _field,
          focusNode: _focus,
          autofocus: true,
          textInputAction: TextInputAction.search,
          style: theme.textTheme.bodyLarge,
          decoration: const InputDecoration(
            hintText: 'Search the Quran',
            border: InputBorder.none,
            // The bar already frames the field; the theme's outlined default
            // would draw a box inside a box.
            isCollapsed: true,
          ),
          onChanged: _onChanged,
          onSubmitted: _run,
        ),
        actions: [
          // A fixed-width slot whether or not the button is in it. Adding and
          // removing it as text comes and goes would shift the field's right
          // edge on the first keystroke.
          SizedBox(
            width: AppSizes.minTapTarget,
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _field,
              builder: (context, value, _) => value.text.isEmpty
                  ? const SizedBox.shrink()
                  : IconButton(
                      icon: const Icon(FlutterRemix.close_line),
                      tooltip: 'Clear',
                      onPressed: _clear,
                    ),
            ),
          ),
        ],
      ),
      // An empty query shows nothing rather than an empty-state illustration:
      // the field has just been focused and the keyboard is on its way up:
      // there is nothing to report yet.
      body: _field.text.trim().isEmpty
          ? const SizedBox.shrink()
          : QuranSearchResults(
              results: _results,
              isSearching: _isSearching,
              surahs: repository.getSurahs(),
              onSelect: _select,
            ),
    );
  }
}
