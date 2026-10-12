import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../quran/presentation/widgets/reader_bottom_nav.dart';
import '../data/fiqh_book_texts.dart';
import '../domain/fiqh_level.dart';
import 'fiqh_book_toc_screen.dart';
import 'fiqh_labels.dart';
import 'widgets/fiqh_bottom_nav.dart';
import 'widgets/fiqh_row.dart';

/// One level's books, and only that level's — the second step of
/// Fiqh Levels → Books.
///
/// The books' titles are Arabic in every interface language; each row
/// shapes its title right-to-left but lays out in the interface language's
/// own direction, the way the Adkar catalog does — see [FiqhRow].
class FiqhLevelScreen extends StatelessWidget {
  final FiqhLevel level;

  /// See [FiqhScreen.onSwitchDestination].
  final ValueChanged<ReaderDestination> onSwitchDestination;

  const FiqhLevelScreen({
    super.key,
    required this.level,
    required this.onSwitchDestination,
  });

  static Future<void> show(
    BuildContext context, {
    required FiqhLevel level,
    required ValueChanged<ReaderDestination> onSwitchDestination,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => FiqhLevelScreen(
          level: level,
          onSwitchDestination: onSwitchDestination,
        ),
      ),
    );
  }

  void _openBook(BuildContext context, String title) {
    if (FiqhBookTexts.hasText(title)) {
      FiqhBookTocScreen.show(
        context,
        title: title,
        onSwitchDestination: onSwitchDestination,
      );
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.l10n.fiqhBookComingSoon)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(title: Text(level.numberLabel(l10n))),
      body: SheetBody(
        child: SafeArea(
          top: false,
          bottom: false,
          child: Stack(
            children: [
              CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.xl,
                      AppSpacing.lg,
                      AppSpacing.xl,
                      0,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: SectionHeader(
                        level.name(l10n),
                        padding: const EdgeInsetsDirectional.only(
                          bottom: AppSpacing.md,
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.xl,
                      0,
                      AppSpacing.xl,
                      AppSpacing.lg + ReaderBottomNav.heightOf(context),
                    ),
                    sliver: SliverList.separated(
                      itemCount: level.books.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) => FiqhRow(
                        number: index + 1,
                        title: level.books[index],
                        onTap: () => _openBook(context, level.books[index]),
                      ),
                    ),
                  ),
                ],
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
