import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/hadith.dart';
import '../../domain/hadith_book.dart';
import '../../domain/hadith_chapter.dart';
import '../hadith_provider.dart';
import 'hadith_list_tile.dart';

/// Searches [book] alone — a query that's all digits is looked up as a hadith
/// number within it rather than as text (nobody typing "12" wants hadiths
/// whose text happens to contain that numeral); anything else searches the
/// whole corpus (`HadithProvider.search` has no per-book query of its own)
/// and keeps only [book]'s own results, rather than adding a book-scoped
/// repository method for what is otherwise the same search the global Hadith
/// search screen already runs.
Future<({List<Hadith> results, bool byNumber})> searchInHadithBook(
  HadithProvider provider,
  HadithBook book,
  String query,
) async {
  // The same number parsing the global search uses, so ٧١٥ typed on an
  // Arabic keyboard is a number lookup here too rather than a text search.
  final number = hadithNumberQuery(query);
  final results = number != null
      ? (await provider.hadithsForBook(
          book,
        )).where((h) => h.hasNumber(number)).toList()
      : (await provider.search(
          query,
        )).where((h) => h.bookId == book.id).toList();
  return (results: results, byNumber: number != null);
}

/// "البحث في الكتاب" — [searchInHadithBook] in a sheet of its own.
///
/// [initialQuery] starts the sheet already searching — what "go to hadith
/// N" opens when N sits in several chapters (see `resolveHadithNumber`).
/// [chaptersById] labels each *number* hit with its chapter: one number can
/// recur across chapters (Muwatta Malik restarts at 1 in each), and rows
/// that all read "حديث رقم N" can't otherwise be told apart.
Future<void> showHadithBookSearchSheet(
  BuildContext context, {
  required HadithBook book,
  required ValueChanged<Hadith> onSelected,
  String? initialQuery,
  Map<int, HadithChapter> chaptersById = const {},
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _HadithBookSearchSheet(
      book: book,
      onSelected: onSelected,
      initialQuery: initialQuery,
      chaptersById: chaptersById,
    ),
  );
}

class _HadithBookSearchSheet extends StatefulWidget {
  final HadithBook book;
  final ValueChanged<Hadith> onSelected;
  final String? initialQuery;
  final Map<int, HadithChapter> chaptersById;

  const _HadithBookSearchSheet({
    required this.book,
    required this.onSelected,
    required this.initialQuery,
    required this.chaptersById,
  });

  @override
  State<_HadithBookSearchSheet> createState() => _HadithBookSearchSheetState();
}

class _HadithBookSearchSheetState extends State<_HadithBookSearchSheet> {
  static const _searchDelay = Duration(milliseconds: 300);

  final _field = TextEditingController();
  Timer? _debounce;
  int _token = 0;
  List<Hadith> _results = const [];
  bool _isSearching = false;

  /// Whether [_results] came from a number lookup — see `chaptersById`.
  bool _byNumber = false;

  @override
  void initState() {
    super.initState();
    final query = widget.initialQuery;
    if (query != null && query.trim().isNotEmpty) {
      _field.text = query;
      _isSearching = true;
      _run(query);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _field.dispose();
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
    final (:results, :byNumber) = await searchInHadithBook(
      context.read<HadithProvider>(),
      widget.book,
      query,
    );

    if (!mounted || token != _token) return;
    setState(() {
      _results = results;
      _byNumber = byNumber;
      _isSearching = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: DraggableScrollableSheet(
          initialChildSize: 0.75,
          minChildSize: 0.4,
          maxChildSize: 0.92,
          expand: false,
          builder: (context, scrollController) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                // The field is localized chrome (its hint, its icon) and
                // reads in the interface language's direction, like the
                // Hadith search screen's; the results below stay
                // right-to-left.
                child: InterfaceDirectionality(
                  child: TextField(
                    controller: _field,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: context.l10n.hadithSearchInBookHint(
                        widget.book.nameAr,
                      ),
                      prefixIcon: const Icon(FlutterRemix.search_line),
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: _onChanged,
                    onSubmitted: _run,
                  ),
                ),
              ),
              Expanded(
                child: _field.text.trim().isEmpty
                    ? const SizedBox.shrink()
                    : _isSearching
                    ? const LoadingView()
                    : _results.isEmpty
                    ? InterfaceDirectionality(
                        child: EmptyState(
                          icon: FlutterRemix.search_line,
                          title: context.l10n.commonNoResults,
                          subtitle: context.l10n.hadithNoResultsHint,
                        ),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        itemCount: _results.length,
                        separatorBuilder: (_, _) =>
                            const Divider(height: 1, indent: 20),
                        itemBuilder: (context, index) {
                          final hadith = _results[index];
                          return HadithListTile(
                            hadith: hadith,
                            bookName: _byNumber
                                ? widget
                                      .chaptersById[hadith.chapterId]
                                      ?.displayTitle
                                : null,
                            onTap: () {
                              Navigator.of(context).pop();
                              widget.onSelected(hadith);
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
