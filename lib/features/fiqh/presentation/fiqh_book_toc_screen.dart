import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../quran/presentation/widgets/reader_bottom_nav.dart';
import '../data/fiqh_book_texts.dart';
import '../domain/fiqh_book.dart';
import 'fiqh_group_screen.dart';
import 'fiqh_section_reader_screen.dart';
import 'widgets/fiqh_bottom_nav.dart';
import 'widgets/fiqh_row.dart';

/// What opens when a Fiqh book is tapped: one row per "كتاب" (see
/// [FiqhGroup]). Tapping a "كتاب" opens its own screen, [FiqhGroupScreen],
/// listing its باب and فصل together; a "كتاب" with nothing under it opens
/// straight onto its text in [FiqhSectionReaderScreen].
///
/// Headings are Arabic in every interface language; the screen's title is
/// the book's own Arabic title.
class FiqhBookTocScreen extends StatefulWidget {
  /// The book's Arabic title, as `FiqhLevel.books` lists it.
  final String title;

  /// See [FiqhScreen.onSwitchDestination].
  final ValueChanged<ReaderDestination> onSwitchDestination;

  const FiqhBookTocScreen({
    super.key,
    required this.title,
    required this.onSwitchDestination,
  });

  static Future<void> show(
    BuildContext context, {
    required String title,
    required ValueChanged<ReaderDestination> onSwitchDestination,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => FiqhBookTocScreen(
          title: title,
          onSwitchDestination: onSwitchDestination,
        ),
      ),
    );
  }

  @override
  State<FiqhBookTocScreen> createState() => _FiqhBookTocScreenState();
}

class _FiqhBookTocScreenState extends State<FiqhBookTocScreen> {
  late Future<FiqhBook> _book;

  @override
  void initState() {
    super.initState();
    _book = FiqhBookTexts.load(widget.title);
  }

  void _retry() => setState(() => _book = FiqhBookTexts.load(widget.title));

  void _open(FiqhBook book, FiqhGroup group) {
    if (group.partsStart(book.entries) == group.end) {
      FiqhSectionReaderScreen.show(
        context,
        title: widget.title,
        book: book,
        initialPage: group.start,
        onSwitchDestination: widget.onSwitchDestination,
      );
      return;
    }
    FiqhGroupScreen.show(
      context,
      bookTitle: widget.title,
      book: book,
      group: group,
      onSwitchDestination: widget.onSwitchDestination,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.title,
          textDirection: TextDirection.rtl,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SheetBody(
        child: SafeArea(
          top: false,
          bottom: false,
          child: Stack(
            children: [
              FutureBuilder<FiqhBook>(
                future: _book,
                builder: (context, snapshot) {
                  final book = snapshot.data;
                  if (snapshot.hasError) {
                    return ErrorView(
                      title: context.l10n.commonTryAgain,
                      onRetry: _retry,
                    );
                  }
                  if (book == null) return const LoadingView();

                  final entries = book.entries;
                  final groups = FiqhGroup.of(entries);
                  return ListView.separated(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.xl,
                      AppSpacing.xl,
                      AppSpacing.xl,
                      AppSpacing.xl + ReaderBottomNav.heightOf(context),
                    ),
                    itemCount: groups.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final group = groups[index];
                      final entry = entries[group.start];
                      return FiqhRow(
                        number: index + 1,
                        title: entry.labelled
                            ? 'فصل: ${entry.title}'
                            : entry.title,
                        onTap: () => _open(book, group),
                      );
                    },
                  );
                },
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: FiqhBottomNav(
                  onSwitchDestination: widget.onSwitchDestination,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
