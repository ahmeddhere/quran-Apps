import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../quran/presentation/widgets/reader_bottom_nav.dart';
import '../domain/fiqh_book.dart';
import 'fiqh_section_reader_screen.dart';
import 'widgets/fiqh_bottom_nav.dart';
import 'widgets/fiqh_row.dart';

/// The screen of one "كتاب": every باب and فصل under it, in one list. The
/// "كتاب" itself is the screen's title, not repeated as a row. Tapping one
/// opens that part in [FiqhSectionReaderScreen], which carries on through the
/// rest of the book by swiping.
class FiqhGroupScreen extends StatelessWidget {
  final String bookTitle;
  final FiqhBook book;
  final FiqhGroup group;

  /// See [FiqhScreen.onSwitchDestination].
  final ValueChanged<ReaderDestination> onSwitchDestination;

  const FiqhGroupScreen({
    super.key,
    required this.bookTitle,
    required this.book,
    required this.group,
    required this.onSwitchDestination,
  });

  static Future<void> show(
    BuildContext context, {
    required String bookTitle,
    required FiqhBook book,
    required FiqhGroup group,
    required ValueChanged<ReaderDestination> onSwitchDestination,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => FiqhGroupScreen(
          bookTitle: bookTitle,
          book: book,
          group: group,
          onSwitchDestination: onSwitchDestination,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final head = book.entries[group.start];
    // The list starts at the first part under the "كتاب", never at the
    // "كتاب" itself.
    final first = group.partsStart(book.entries);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          head.title,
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
              ListView.separated(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.xl,
                  AppSpacing.xl,
                  AppSpacing.xl + ReaderBottomNav.heightOf(context),
                ),
                itemCount: group.end - first,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, index) {
                  final entry = book.entries[first + index];
                  return FiqhRow(
                    number: index + 1,
                    title: entry.labelled ? 'فصل: ${entry.title}' : entry.title,
                    onTap: () => FiqhSectionReaderScreen.show(
                      context,
                      title: bookTitle,
                      book: book,
                      initialPage: first + index,
                      onSwitchDestination: onSwitchDestination,
                    ),
                  );
                },
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: FiqhBottomNav(onSwitchDestination: onSwitchDestination),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
