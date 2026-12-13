import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/mushaf_colors.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../quran/presentation/widgets/glass_app_bar.dart';
import '../../quran/presentation/widgets/reader_bottom_nav.dart';
import '../../sessions/presentation/reading_session_provider.dart';
import '../../settings/presentation/widgets/app_bar_theme_toggle.dart';
import '../domain/fiqh_book.dart';
import '../domain/fiqh_reading_position.dart';
import '../domain/fiqh_text.dart';
import 'fiqh_text_pages.dart';
import 'widgets/fiqh_bottom_nav.dart';

/// A book read one part at a time: each entry on its own page. Swipe to move
/// to the neighbouring part; back returns to the book's contents.
///
/// Every part opened is saved into the active Fiqh session (see
/// [ReadingSessionProvider.updateFiqhPosition]), the way the Hadith reader
/// keeps its own — so the bottom nav's Sessions slot, which here lists the
/// Fiqh sessions (see [FiqhBottomNav]), always has this place to resume.
class FiqhSectionReaderScreen extends StatefulWidget {
  final String title;
  final FiqhBook book;

  /// Index of the section to open on.
  final int initialPage;

  /// See [FiqhScreen.onSwitchDestination].
  final ValueChanged<ReaderDestination> onSwitchDestination;

  const FiqhSectionReaderScreen({
    super.key,
    required this.title,
    required this.book,
    required this.initialPage,
    required this.onSwitchDestination,
  });

  static Route<void> route({
    required String title,
    required FiqhBook book,
    required int initialPage,
    required ValueChanged<ReaderDestination> onSwitchDestination,
  }) {
    return MaterialPageRoute(
      builder: (_) => FiqhSectionReaderScreen(
        title: title,
        book: book,
        initialPage: initialPage,
        onSwitchDestination: onSwitchDestination,
      ),
    );
  }

  static Future<void> show(
    BuildContext context, {
    required String title,
    required FiqhBook book,
    required int initialPage,
    required ValueChanged<ReaderDestination> onSwitchDestination,
  }) {
    return Navigator.of(context).push<void>(
      route(
        title: title,
        book: book,
        initialPage: initialPage,
        onSwitchDestination: onSwitchDestination,
      ),
    );
  }

  @override
  State<FiqhSectionReaderScreen> createState() =>
      _FiqhSectionReaderScreenState();
}

class _FiqhSectionReaderScreenState extends State<FiqhSectionReaderScreen> {
  late final PageController _controller;

  /// Null only where no provider is above the reader (a bare widget test).
  ReadingSessionProvider? _sessions;

  @override
  void initState() {
    super.initState();
    _controller = PageController(initialPage: widget.initialPage);
    _sessions = Provider.of<ReadingSessionProvider?>(context, listen: false);
    _track(widget.initialPage);
  }

  @override
  void dispose() {
    _controller.dispose();
    unawaited(_sessions?.commitFiqhPosition());
    super.dispose();
  }

  void _track(int page) {
    final entries = widget.book.entries;
    if (page < 0 || page >= entries.length) return;
    _sessions?.updateFiqhPosition(
      FiqhReadingPosition(
        bookTitle: widget.title,
        entryIndex: page,
        entryTitle: entries[page].title,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final navHeight = ReaderBottomNav.heightOf(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      // No title — the card at the head of the page already names the book.
      appBar: const GlassAppBar(actions: [AppBarThemeToggle()]),
      body: SheetBody(
        behindAppBar: true,
        color: MushafColors.of(context).pageBackground,
        child: SafeArea(
          top: false,
          bottom: false,
          child: Stack(
            children: [
              // Right-to-left: the next part comes in from the left.
              Directionality(
                textDirection: TextDirection.rtl,
                child: PageView.builder(
                  controller: _controller,
                  itemCount: widget.book.entries.length,
                  onPageChanged: _track,
                  itemBuilder: (context, page) => _EntryPage(
                    bookTitle: widget.title,
                    book: widget.book,
                    index: page,
                    bottomInset: navHeight,
                  ),
                ),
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

/// One entry's page: loads its text when first built, then shows it.
class _EntryPage extends StatefulWidget {
  final String bookTitle;
  final FiqhBook book;
  final int index;
  final double bottomInset;

  const _EntryPage({
    required this.bookTitle,
    required this.book,
    required this.index,
    required this.bottomInset,
  });

  /// The "كتاب" entry [index] sits under: the nearest head at or before it.
  String? get kitab {
    for (var i = index; i >= 0; i--) {
      if (book.entries[i].isHead) return book.entries[i].title;
    }
    return null;
  }

  @override
  State<_EntryPage> createState() => _EntryPageState();
}

class _EntryPageState extends State<_EntryPage> {
  late Future<List<FiqhBlock>> _blocks;

  @override
  void initState() {
    super.initState();
    _blocks = widget.book.blocks(widget.index);
  }

  void _retry() => setState(() => _blocks = widget.book.blocks(widget.index));

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<FiqhBlock>>(
      future: _blocks,
      builder: (context, snapshot) {
        final blocks = snapshot.data;
        if (snapshot.hasError) {
          return ErrorView(title: context.l10n.commonTryAgain, onRetry: _retry);
        }
        if (blocks == null) return const LoadingView();
        return FiqhTextPage(
          bookTitle: widget.bookTitle,
          kitab: widget.kitab,
          entry: widget.book.entries[widget.index],
          blocks: blocks,
          bottomInset: widget.bottomInset,
        );
      },
    );
  }
}
